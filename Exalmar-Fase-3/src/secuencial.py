import json
import time

from ventas import cliente_s3, leer_csv, procesar_local

if __name__ == "__main__":
    cliente = cliente_s3()
    tiempos = []
    for _ in range(3):
        inicio = time.perf_counter()
        indicadores = procesar_local(lambda objeto: leer_csv(cliente, objeto))
        tiempos.append(time.perf_counter() - inicio)
    print(json.dumps({"segundos": tiempos, "indicadores": indicadores}, ensure_ascii=False))
