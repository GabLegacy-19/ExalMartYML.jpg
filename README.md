# Exalmar Cloud

Laboratorio académico de Servicios Cloud para una operación pesquera en Chimbote y su coordinación con Lima. El proyecto integra Odoo para la gestión operativa, Metabase para reportes y un prototipo de Pesaje. Usa datos ficticios y una sede remota simulada. El informe final reúne el diagnóstico, los ensayos de laboratorio y la propuesta de infraestructura para la empresa.

## Arquitectura del laboratorio

- **Plataforma.** Control y dos workers forman un clúster k3s. Producción del laboratorio usa el namespace `exalmar` y desarrollo usa `exalmar-dev`. Odoo conserva sus datos en PostgreSQL.
- **Red.** VirtualBox y OPNsense segmentan gestión, servicios y datos. La demo usa WireGuard para la sede simulada. Tailscale comunica los nodos del clúster. Pesaje corre en una VM dedicada con MariaDB y permanece en la zona de datos.
- **Operación.** Gitea aloja el registro de imágenes y el flujo de despliegue de Odoo dev. Rancher permite administrar el clúster. Grafana reúne tableros y alertas. MinIO almacena los datos sintéticos de analítica y, en un bucket separado, las copias de Velero.
- **Pilotos.** Keycloak se probó con Grafana y Gitea. Traefik, Redis y RabbitMQ se probaron en una demo de patrones. La sala física de la Fase 10, el uso de nube pública y la alta disponibilidad entre nodos son propuestas para una etapa posterior.

## Cómo organizar la entrega en GitHub

Coloca este `README.md` en la raíz. Conserva los nombres y la estructura interna de los paquetes de cada fase, incluidos los archivos ocultos. Si el equipo ya usa nombres distintos, documenta su ubicación real. Esta distribución es una referencia para publicar el código y asociar las evidencias con el informe.

```text
README.md
.gitignore
docs/
  Informe-final.docx
  Resumen-ejecutivo.docx
  evidencias/
  bitacora-semanal.md
Exalmar-Fase-2/
Exalmar-Fase-3/
Exalmar-Fase-4/
Exalmar-Fase-5/
Exalmar-Fase-6/
Exalmar-Fase-7/
Exalmar-Fase-8/
Exalmar-Fase-9/
```

El informe puede conservarse en la nube del equipo. En ese caso, registra su ubicación autorizada en el README de entrega. Incluye las guías de fase junto a sus paquetes, y la arquitectura C4, el plano y las tablas de costos junto al capítulo que los explica. Mantén las evidencias identificadas por fase y prueba, con fecha y resultado. Publica una revisión etiquetada para que las evidencias correspondan a una versión concreta del código.

## Reproducción por etapas

### 1. Preparar el entorno

1. Para un entorno nuevo, prepara VirtualBox, las VM Linux de Control y los dos workers, y sus discos. Usa OPNsense y Pesaje al reproducir la segmentación. Las VM de CI y Rancher se levantan cuando se comprueba su función. Puedes partir de exportaciones autorizadas del equipo o recrearlas con los ajustes descritos en cada guía.
2. Configura la red privada del equipo, la comunicación entre nodos y el acceso a Internet necesario para descargar paquetes. Registra los nombres de nodos, las versiones de k3s, Docker Compose, Helm, Velero y los charts. Para repetir pruebas de rendimiento, registra también recursos de las VM, versión de la imagen y configuración de cada corrida.
3. Copia los archivos `.env.example` a `.env` donde corresponda y crea tus credenciales localmente. En k3s, prepara los Secrets de cada namespace y configura el registro de Gitea en los nodos usando `k8s/registries.yaml` de la Fase 2 como referencia. Confirma la organización, el nombre y la etiqueta de cada imagen publicada antes de desplegar.
4. Sigue el orden de la tabla. Las guías contienen las variables de cada entorno y los pasos de verificación. Comprueba un bloque antes de pasar al siguiente. En un laboratorio existente, conserva la configuración operativa y aplica los cambios específicos de la fase.

### 2. Ejecutar y comprobar cada fase

| Fase | Punto de entrada y orden | Evidencia para el informe final |
|---|---|---|
| **1. Diagnóstico** | Usa los supuestos, el inventario y el diseño de base del informe para preparar el laboratorio. | Diagnóstico, alcance, estrategia cloud y preparación del hipervisor. |
| **2. Contenedores y clúster** | En `Exalmar-Fase-2`, levanta Gitea con `gitea/docker-compose.yml`, construye y etiqueta Odoo y Metabase y publica las imágenes. En k3s, aplica namespace y configuración, crea los Secrets y luego despliega PostgreSQL, Odoo y Metabase con los manifiestos numerados de `k8s/`. Inicializa datos ficticios. | Tres nodos `Ready`, imágenes publicadas, servicios y volúmenes listos. |
| **3. Procesamiento distribuido** | En `Exalmar-Fase-3`, configura `.env`, levanta el Compose y genera el conjunto de prueba. Usa el bloque de comandos de abajo. | Indicadores coincidentes entre Python y Spark y la comparación de tiempos en `resultados/comparacion.md`. |
| **4. Red y Pesaje** | Usa la guía de OPNsense y WireGuard. En la VM de Pesaje, `legado/setup.sh` instala el prototipo. En Control, aplica los manifiestos de MetalLB y Traefik en el orden `01` → `02` → `03` después de preparar la red y el servicio de balanceo. | Diagrama, VPN, acceso autorizado a Pesaje, bloqueo desde la sede simulada y publicación de Odoo y Metabase. |
| **5. Orquestación y gestión** | Aplica `k8s/01-entornos.yaml`, crea los Secrets de dev y aplica `k8s/02-odoo-dev.yaml` con el registro efectivo. Usa `terraform/` y `ansible/` para las VM auxiliares. Configura el runner en Gitea y registra el clúster en Rancher según la guía. | Separación de entornos y permisos, provisión de VM, ejecución del pipeline en `dev` y vista de Rancher. |
| **6. Monitoreo** | En `Exalmar-Fase-6`, ejecuta `bash instalar.sh`. Con una base dev inicializada, usa `bash negocio.sh NOMBRE_BASE_DEV` y carga `dashboards/` y `k8s/alertas.yaml` siguiendo la guía. | Tableros de Operaciones y Gerencia y pruebas de disponibilidad y latencia. |
| **7. Escalabilidad** | Usa los archivos del paquete corregido. Comprueba métricas de recursos, aplica `02-hpa.yaml` y empieza con `bash k6-odoo.sh NOMBRE_BASE_DEV 1 1m`. Sigue la guía para las corridas comparables, Pesaje y las reglas temporales de ubicación. | Salidas de k6, gráfico de réplicas y resultados de ubicación. Conserva también las corridas que incumplieron el objetivo de carga. |
| **8. Arquitectura e identidad** | Conserva el C4, la matriz de evaluación y las decisiones de arquitectura. En `patrones/` usa `preparar.sh` y Compose. En `identidad/` configura Keycloak, la CA, los clientes y la integración del piloto para Grafana y Gitea. | Diagramas C4, evidencias de los tres patrones, inicio de sesión y decisiones justificadas. |
| **9. Resiliencia** | En `Exalmar-Fase-9`, aplica las sondas y presupuestos de interrupción según el README. Prepara MinIO con `preparar-minio.sh` y Velero. Configura los exportadores y confirma el respaldo antes de los fallos. Restaura PostgreSQL dev en un namespace limpio y verifica la copia. | Bitácora, respaldos completados, restauración, PVC nuevo, hash y consulta de datos. Incluye `PLAN-Y-BITACORA.md` y las evidencias del punto 5. |
| **10. Centro de datos** | Incluye en el informe el dimensionamiento, el plano conceptual y el cálculo a 36 meses para centro propio, nube privada y nube pública. | Plano, especificaciones, comparación de costos y recomendación con supuestos. |
| **11. Integración** | Reúne las fases en el informe final y relaciona sus anexos con esta tabla. Adjunta el resumen ejecutivo de dos páginas y usa una revisión identificable del repositorio para la entrega. | Informe final, resumen ejecutivo y repositorio con guías, código y registros por fase. |

Para repetir el procesamiento del conjunto ficticio desde la carpeta de la Fase 3:

```bash
cp -n .env.example .env
# Antes de continuar, completa el archivo .env con credenciales propias.
docker compose up -d --build --scale worker=2
docker compose exec -T runner python3 generar.py
bash medir.sh
```

### 3. Verificar una instalación existente

Ejecuta en Control las consultas que correspondan a las fases instaladas. Son chequeos de estado. Los nombres de pods, los tiempos y la ubicación pueden variar entre instalaciones.

```bash
sudo k3s kubectl get nodes -o wide
sudo k3s kubectl -n exalmar get pods,svc,pvc
sudo k3s kubectl -n exalmar-dev get pods,svc,pvc
sudo k3s kubectl -n monitoring get pods,pvc
sudo k3s kubectl -n exalmar-dev get hpa,pdb
sudo velero --kubeconfig /etc/rancher/k3s/k3s.yaml backup-location get
sudo velero --kubeconfig /etc/rancher/k3s/k3s.yaml backup get
```

- **Servicios.** Abre Odoo y Metabase con el acceso autorizado y confirma que puedes consultar los datos ficticios. Comprueba Pesaje desde Gestión y el bloqueo directo desde la sede simulada. Para Grafana, usa el acceso local documentado en la Fase 6.
- **Automatización.** El workflow `Exalmar-Fase-5/.gitea/workflows/odoo-dev.yml` se instala en `.gitea/workflows/` de la raíz del repositorio de Gitea junto con los archivos de Odoo. Se ejecuta en Gitea Actions con el runner y sus Secrets. GitHub sirve para publicar la documentación y el código.
- **Respaldos.** En el ensayo, Velero recuperó el volcado de PostgreSQL dev. Se comparó su SHA-256 y se comprobó la marca anterior al respaldo, la ausencia de la marca posterior y dos pedidos ficticios. Si se corta la copia por `kubectl exec` o `kubectl cp`, consulta la bitácora de la Fase 9. El procedimiento alternativo importa desde el exportador hacia el PostgreSQL recuperado mediante un servicio interno temporal. Para recuperar Odoo completo, conserva también su almacén de archivos de forma consistente con la base.

### Prueba inicial con Docker Compose

Para comprobar Odoo y Metabase sin levantar todo k3s, usa un host Linux del laboratorio con Docker Compose y los puertos locales 8069 y 3000 disponibles. En `Exalmar-Fase-2`, crea la configuración desde la plantilla y reemplaza la clave de ejemplo por una local antes de levantar los servicios.

```bash
cp -n .env.example .env
# Completa POSTGRES_PASSWORD en .env antes de continuar.
docker compose up -d --build db odoo metabase
docker compose ps
```

Desde el navegador de ese host abre `http://127.0.0.1:8069` y `http://127.0.0.1:3000`. Crea una base ficticia en Odoo. Esta comprobación usa los volúmenes de Compose. El despliegue en k3s usa volúmenes propios.

## Alcance reproducible y operación del repositorio

Los manifiestos y scripts permiten reconstruir partes del laboratorio por etapas. El resultado depende de la red, las versiones, las imágenes y los datos de prueba. VirtualBox, OPNsense, WireGuard, Tailscale, la autorización del runner y los clientes de Keycloak requieren ajustes del equipo. Completa esos pasos en el entorno autorizado. Las pruebas de carga y fallos se hacen sobre el laboratorio con datos de prueba y una ventana coordinada.

- **Secrets y exclusiones.** Versiona plantillas sin valores reales. Excluye `.env`, `.local/`, `.identidad-local/`, kubeconfigs, estados y planes de Terraform, tokens, claves privadas, configuraciones WireGuard reales, manifiestos de registro de Rancher, datos de Gitea, copias de bases y archivos de exportación de VM. Revisa también que las capturas y los registros carezcan de credenciales o datos personales antes de publicar.
- **Participación.** Cada integrante registra sus aportes con su propia cuenta. La bitácora semanal indica fecha, integrante, trabajo realizado, incidentes, decisiones y referencia al commit o evidencia.
- **Conservación de hitos.** Conserva las instantáneas o exportaciones de las VM y los respaldos en almacenamiento autorizado. Anota qué revisión del repositorio corresponde a cada hito y cómo se accede a sus respaldos de forma controlada.
