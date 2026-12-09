import csv
import io
import os
import random
import time
from datetime import date, timedelta
from urllib.error import URLError
from urllib.request import urlopen

from ventas import BUCKET, COLUMNAS, OBJETOS, PARTES, TOTAL_FILAS, cliente_s3

INICIO = date(2021, 1, 1)
DIAS = (date(2026, 1, 1) - INICIO).days
SEMILLA = 2026


def generar_partes():
    azar = random.Random(SEMILLA)
    for parte, objeto in enumerate(OBJETOS):
        bloque = io.StringIO(newline="")
        escritor = csv.writer(bloque, lineterminator="\n")
        escritor.writerow(COLUMNAS)
        primero = parte * TOTAL_FILAS // PARTES + 1
        ultimo = (parte + 1) * TOTAL_FILAS // PARTES
        for venta in range(primero, ultimo + 1):
            fecha = INICIO + timedelta(days=azar.randrange(DIAS))
            # En temporada alta se concentra una mayor proporción de las ventas ficticias.
            while fecha.month not in (4, 5, 6, 7, 11, 12, 1) and azar.random() < 0.55:
                fecha = INICIO + timedelta(days=azar.randrange(DIAS))
            sede = "Chimbote" if azar.random() < 0.65 else "Lima"
            harina = azar.random() < 0.75
            producto = "Harina de pescado" if harina else "Aceite de pescado"
            kg = azar.randint(50, 3000)
            precio = azar.randint(450, 650) if harina else azar.randint(720, 1050)
            escritor.writerow((venta, fecha.isoformat(), sede, producto, kg, kg * precio))
        yield objeto, bloque.getvalue()


def esperar_minio():
    url = f"http://{os.environ['S3_ENDPOINT']}/minio/health/ready"
    for _ in range(45):
        try:
            with urlopen(url, timeout=2):
                return
        except (URLError, TimeoutError):
            time.sleep(2)
    raise SystemExit("MinIO no responde. Revisa: docker compose logs minio")


def main():
    esperar_minio()
    cliente = cliente_s3()
    if not cliente.bucket_exists(BUCKET):
        cliente.make_bucket(BUCKET)
    for objeto, contenido in generar_partes():
        datos = contenido.encode("utf-8")
        cliente.put_object(BUCKET, objeto, io.BytesIO(datos), len(datos), content_type="text/csv")
        print(f"Guardado {objeto}", flush=True)
    print(f"{TOTAL_FILAS:,} ventas ficticias en {BUCKET}/historico.".replace(",", " "))


if __name__ == "__main__":
    main()
