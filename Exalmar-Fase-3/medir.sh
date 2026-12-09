#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p resultados
temp="$(mktemp -d resultados/.medicion.XXXXXX)"
trap 'rm -f "$temp/secuencial.json" "$temp/spark-1.json" "$temp/spark-2.json" "$temp/comparacion.md"; rmdir "$temp"' EXIT

echo "Midiendo Python secuencial..."
docker compose exec -T runner python3 secuencial.py > "$temp/secuencial.json"

for workers in 1 2; do
  echo "Midiendo Spark con $workers worker(s)..."
  docker compose up -d --scale "worker=$workers" worker
  docker compose exec -T runner /opt/spark/bin/spark-submit \
    --master spark://master:7077 --deploy-mode client \
    --driver-memory 768m \
    --conf spark.driver.host=runner --conf spark.driver.bindAddress=0.0.0.0 \
    --conf spark.executor.cores=1 --conf "spark.cores.max=$workers" \
    --conf spark.executor.memory=768m \
    --py-files ventas.py job_spark.py --workers "$workers" > "$temp/spark-$workers.json"
done

python3 src/reportar.py "$temp" > "$temp/comparacion.md"
mv "$temp/"* resultados/
cat resultados/comparacion.md
