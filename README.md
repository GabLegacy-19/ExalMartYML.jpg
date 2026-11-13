# Exalmar - Fase 2: Contenerizacion y cluster Kubernetes (k3s)

Sistema principal: Odoo 17 + PostgreSQL 15. Servicio complementario: Metabase.
Todos los datos son ficticios. Los secretos NO estan en el repo (usar `.env` y Kubernetes Secrets).

## Estructura
- `odoo/`, `metabase/`: Dockerfile de cada servicio
- `docker-compose.yml`: ejecucion local con volumenes, red interna y limites de CPU/RAM
- `gitea/`: compose del servidor Git + registro de imagenes
- `k8s/`: manifiestos (Namespace, ConfigMap, Secret de ejemplo, Deployments, Services, PVC)

## Reproducir
1. VM de control: instalar Docker (`sudo apt install docker.io docker-compose-v2`).
2. Docker Compose: `cp .env.example .env`, editar y ejecutar `docker compose up -d --build`.
   Odoo: http://IP:8069  |  Metabase: http://IP:3000
3. k3s: control con `--cluster-init`, workers con K3S_URL y K3S_TOKEN.
4. Registro: `cd gitea && docker compose up -d`, crear organizacion `exalmar`, luego
   `docker login`, `docker tag` y `docker push` de las imagenes de Odoo y Metabase.
5. En las 3 VMs: copiar `k8s/registries.yaml` a `/etc/rancher/k3s/registries.yaml` y reiniciar k3s.
6. Desplegar:
   ```
   kubectl apply -f k8s/00-namespace.yaml -f k8s/01-configmap.yaml
   kubectl -n exalmar create secret generic exalmar-secret \
     --from-literal=POSTGRES_USER=odoo --from-literal=POSTGRES_PASSWORD='TU_CLAVE'
   kubectl -n exalmar create secret docker-registry gitea-reg \
     --docker-server=192.168.1.10:3000 --docker-username=USUARIO --docker-password='TOKEN'
   kubectl apply -f k8s/10-postgres.yaml -f k8s/20-odoo.yaml -f k8s/30-metabase.yaml
   ```
7. Acceso: Odoo http://IP_NODO:30069 | Metabase http://IP_NODO:30300
