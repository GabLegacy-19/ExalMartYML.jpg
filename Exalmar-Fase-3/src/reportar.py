import json
import sys
from pathlib import Path
from statistics import median


def main():
    ruta = Path(sys.argv[1])
    modos = {
        "Python secuencial": "secuencial",
        "Spark con 1 worker": "spark-1",
        "Spark con 2 workers": "spark-2",
    }
    resultados = {
        etiqueta: json.loads((ruta / f"{archivo}.json").read_text(encoding="utf-8"))
        for etiqueta, archivo in modos.items()
    }
    base = resultados["Python secuencial"]
    for etiqueta, resultado in resultados.items():
        if resultado["indicadores"] != base["indicadores"]:
            raise SystemExit(f"Los indicadores de {etiqueta} son distintos. Revisa la ejecución.")
    secuencial = median(base["segundos"])
    print("# Resultados de la Fase 3\n")
    print(f"Los tres modos procesaron **{base['indicadores']['registros']:,}** registros".replace(",", " ")
          + " y produjeron los mismos indicadores.\n")
    print("| Modo | Corridas en segundos | Mediana (s) | Secuencial ÷ mediana |")
    print("|---|---:|---:|---:|")
    for etiqueta, resultado in resultados.items():
        tiempos = resultado["segundos"]
        mediana = median(tiempos)
        corridas = ", ".join(f"{t:.3f}" for t in tiempos)
        print(f"| {etiqueta} | {corridas} | {mediana:.3f} | {secuencial / mediana:.2f}× |")
    uno = median(resultados["Spark con 1 worker"]["segundos"])
    dos = median(resultados["Spark con 2 workers"]["segundos"])
    print(f"\nAceleración de Spark al pasar de 1 a 2 workers: **{uno / dos:.2f}×**.")
    print("Un valor inferior a 1 indica que la segunda configuración tardó más.")
    indicadores = base["indicadores"]
    print("\n## Indicadores")
    for sede, importe in indicadores["ventas_por_sede_centimos"].items():
        print(f"- Ventas de {sede}: S/ {importe // 100:,}.{importe % 100:02d}")
    lider = indicadores["producto_lider"]
    print(f"- Producto líder: {lider['producto']} con {lider['kg']:,} kg")
    mes, importe = max(indicadores["tendencia_mensual_centimos"].items(), key=lambda item: item[1])
    print(f"- Mes con mayores ventas: {mes}, S/ {importe // 100:,}.{importe % 100:02d}")
    print("- La serie completa de 60 meses está en los JSON de resultados.")


if __name__ == "__main__":
    main()
