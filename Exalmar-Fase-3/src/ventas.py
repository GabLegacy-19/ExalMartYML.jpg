import csv
import io
import os
from collections import Counter

BUCKET = "exalmar-ventas"
PARTES = 32
TOTAL_FILAS = 1_000_000
COLUMNAS = ("id_venta", "fecha", "sede", "producto", "kg", "importe_centimos")
OBJETOS = [f"historico/ventas-{i:02d}.csv" for i in range(PARTES)]


def cliente_s3():
    from minio import Minio

    return Minio(
        os.environ["S3_ENDPOINT"],
        access_key=os.environ["MINIO_ROOT_USER"],
        secret_key=os.environ["MINIO_ROOT_PASSWORD"],
        secure=False,
    )


def leer_csv(cliente, objeto):
    respuesta = cliente.get_object(BUCKET, objeto)
    try:
        return respuesta.read().decode("utf-8")
    finally:
        respuesta.close()
        respuesta.release_conn()


def sumar_csv(texto, totales):
    lector = csv.reader(io.StringIO(texto, newline=""))
    if tuple(next(lector)) != COLUMNAS:
        raise ValueError("El CSV no tiene las columnas esperadas.")
    for _, fecha, sede, producto, kg, importe in lector:
        importe = int(importe)
        totales["sede", sede] += importe
        totales["producto", producto] += int(kg)
        totales["mes", fecha[:7]] += importe
        totales["filas", "total"] += 1


def resumen(totales):
    grupos = {nombre: {} for nombre in ("sede", "producto", "mes")}
    for (grupo, clave), valor in sorted(totales.items()):
        if grupo in grupos:
            grupos[grupo][clave] = valor
    filas = totales["filas", "total"]
    if filas != TOTAL_FILAS:
        raise ValueError(f"Se esperaban {TOTAL_FILAS} filas y se procesaron {filas}.")
    ranking = sorted(grupos["producto"].items(), key=lambda item: (-item[1], item[0]))
    lider, kg = ranking[0]
    return {
        "registros": filas,
        "ventas_por_sede_centimos": grupos["sede"],
        "producto_lider": {"producto": lider, "kg": kg},
        "volumen_por_producto_kg": grupos["producto"],
        "tendencia_mensual_centimos": grupos["mes"],
    }


def procesar_local(lector):
    totales = Counter()
    for objeto in OBJETOS:
        sumar_csv(lector(objeto), totales)
    return resumen(totales)
