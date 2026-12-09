import argparse
import json
import socket
import time
from collections import Counter
from operator import add

from pyspark import SparkContext
from ventas import OBJETOS, cliente_s3, leer_csv, resumen, sumar_csv


def mapear(objetos):
    cliente = cliente_s3()
    totales = Counter()
    for objeto in objetos:
        sumar_csv(leer_csv(cliente, objeto), totales)
    yield from totales.items()
    yield ("worker", socket.gethostname()), 1


def esperar_ejecutores(sc, esperados):
    limite = time.monotonic() + 90
    while time.monotonic() < limite:
        # Spark incluye al driver en este contador.
        if sc._jsc.sc().getExecutorMemoryStatus().size() == esperados + 1:
            return
        time.sleep(1)
    raise RuntimeError(f"Spark no recibió los {esperados} ejecutores esperados.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--workers", type=int, choices=[1, 2], required=True)
    args = parser.parse_args()
    sc = SparkContext(appName=f"Exalmar ventas con {args.workers} worker(s)")
    sc.setLogLevel("WARN")
    try:
        esperar_ejecutores(sc, args.workers)
        tiempos = []
        hosts = set()
        for _ in range(3):
            inicio = time.perf_counter()
            totales = dict(
                sc.parallelize(OBJETOS, len(OBJETOS))
                .mapPartitions(mapear)
                .reduceByKey(add, numPartitions=4)
                .collect()
            )
            indicadores = resumen(totales)
            tiempos.append(time.perf_counter() - inicio)
            hosts.update(clave for grupo, clave in totales if grupo == "worker")
        if len(hosts) != args.workers:
            raise RuntimeError(f"Participaron {len(hosts)} de {args.workers} workers.")
        print(json.dumps({
            "segundos": tiempos,
            "indicadores": indicadores,
            "workers": sorted(hosts),
            "aplicacion_spark": sc.applicationId,
        }, ensure_ascii=False))
    finally:
        sc.stop()


if __name__ == "__main__":
    main()
