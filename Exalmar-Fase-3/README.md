# Fase 3 de Servicios Cloud para Exalmar

El laboratorio genera **1 000 000 de ventas ficticias de 2021 a 2025** para Chimbote y Lima, con harina y aceite de pescado. Guarda los CSV en **MinIO** y compara **Python secuencial, Spark con 1 worker y Spark con 2 workers**. El entregable es el script PySpark, así que puedes seguir estos pasos sin Jupyter.

## 1 Preparar el laboratorio

En Linux Mint, extrae el ZIP en una carpeta nueva y abre una terminal dentro de `Exalmar-Fase-3`. El laboratorio corre en **una VM**, con los tres procesos de Spark en contenedores separados. Usa al menos **2 vCPU** y procura disponer de **6 GB de RAM** para el laboratorio. Si tu equipo lo permite, usa una VM dedicada para evitar que el clúster y las aplicaciones de la Fase 2 afecten la medición. La primera instalación descarga imágenes y compila MinIO desde una versión publicada por su equipo. La compilación se reutiliza en los arranques siguientes.

```bash
docker compose version
cp .env.example .env
nano .env
docker compose up -d --build --scale worker=2
docker compose ps
```

En `.env`, completa `MINIO_ROOT_PASSWORD` con una contraseña de al menos 8 caracteres. Guarda con **Ctrl+O**, confirma con **Enter** y sal con **Ctrl+X**. Conserva tu `.env` al repetir la práctica. Desde el navegador **de la VM**, abre Spark en `http://localhost:18080`. Deben aparecer **2 workers ALIVE**. Toma una captura. El acceso local evita exponer el panel de Spark a otras máquinas.

## 2 Generar el millón de ventas

```bash
docker compose exec -T runner python3 generar.py
```

Al terminar verás **1 000 000 ventas ficticias**. Entra a MinIO en `http://localhost:19001` desde la VM con la cuenta de tu `.env`. En el bucket `exalmar-ventas`, abre `historico/`: hay **32 CSV** de **31 250 ventas** cada uno. Cada archivo tiene las columnas ID, fecha, sede, producto, kilos e importe en céntimos de sol. Toma una captura de los archivos y del mensaje final. La generación se puede repetir y produce los mismos datos. Hazla antes de medir.

## 3 Ejecutar y comparar las tres pruebas

```bash
bash medir.sh
```

El script cambia automáticamente de uno a dos workers y comprueba que ambos participaron en la segunda prueba. Corre tres veces por modalidad, incluye la lectura de MinIO y el cálculo, y usa la **mediana**. El arranque de los contenedores y la generación del dataset quedan fuera de la medición. Corre todas las pruebas en la misma VM y anota sus CPU y RAM. Con este tamaño, Spark puede tardar más que el script secuencial por el costo de repartir y combinar el trabajo. Reporta lo que obtengas.

| Archivo | Qué contiene |
|---|---|
| `src/job_spark.py` | Job PySpark con los tres indicadores |
| `src/secuencial.py` | Cálculo equivalente con un solo proceso |
| `resultados/comparacion.md` | Tabla de tiempos reales y aceleración |
| `resultados/spark-2.json` | Indicadores, tiempos y workers que participaron |
| `referencia-indicadores.json` | Valores de control calculados sobre el dataset ficticio, sin tiempos |

Los tres JSON de `resultados/` se guardan cuando coinciden los indicadores. Usa la última ejecución satisfactoria para el informe. Las ventas por sede y por mes están en céntimos. Divide entre 100 para expresarlas en soles. El producto líder se elige por **kilos vendidos**.

Si el panel muestra menos de dos workers, ejecuta `docker compose logs --tail 60 worker`. Si falla la generación o la consola, revisa `docker compose logs --tail 60 minio`. Si se corta la medición, revisa el error en la terminal y vuelve a ejecutar `bash medir.sh` cuando el servicio esté operativo.

## 4 Explicar MapReduce en el informe

1. **Map.** Spark asigna los 32 archivos a tareas. Cada tarea lee un CSV desde MinIO y acumula subtotales por sede, producto y mes.
2. **Agrupar.** Spark reúne los subtotales que tienen la misma clave. Por ejemplo, las ventas de Chimbote de todos los archivos se juntan para calcular el total de esa sede.
3. **Reduce.** Spark suma esos subtotales. El job devuelve ventas en soles por sede y por mes, y el producto líder por kilos. El JSON conserva los importes en céntimos para que las comparaciones sean exactas.

Para entregar, adjunta el código, la tabla real de tiempos, los tres indicadores y las capturas de Spark y MinIO. Completa la bitácora y conserva los commits individuales. Queda un solo master y dos workers configurados al finalizar la medición.

## 5 Guardar el trabajo para las siguientes fases

Ejecuta `docker compose down` dentro de esta carpeta para detener la Fase 3 y conservar los CSV en el volumen de MinIO. Al volver, levántala con `docker compose up -d --scale worker=2`. Evita agregar `-v` si quieres conservar el volumen. Guarda `resultados/` y exporta la VM al cerrar el hito. Puedes reutilizar el almacenamiento compatible con S3 en la fase de respaldos, con un bucket y credenciales propios para Velero. Mantén las claves en `.env` y los archivos fuente en Git.

Referencias [Spark en modo standalone](https://spark.apache.org/docs/3.5.9/spark-standalone.html), [operaciones RDD de PySpark](https://spark.apache.org/docs/3.5.9/rdd-programming-guide.html) [versión de MinIO usada](https://github.com/minio/minio/releases/tag/RELEASE.2025-10-15T17-29-55Z) y [cliente Python de MinIO](https://minio-py.min.io/).
