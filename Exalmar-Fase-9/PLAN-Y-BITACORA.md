# Plan de continuidad y bitácora de Exalmar

**Fecha de práctica** ____________________  
**Integrantes y responsables de la prueba** ____________________

## Objetivos de recuperación propuestos

Los plazos son objetivos académicos sujetos a validación con el equipo. La columna de medición se completa con lo observado en el laboratorio.

| Proceso | Criticidad y justificación | RTO objetivo | RPO objetivo | Acción de continuidad y validación |
|---|---|---:|---:|---|
| Recepción y pesaje de descargas | Alta. Las operaciones de planta dependen del registro de peso y embarcación. | 30 min | 24 h | Usar un registro manual de contingencia. Recuperar la VM o su MariaDB desde una copia independiente y reconciliar los registros anotados. Validar la tabla de descargas y anotar si solo se ensayó el reinicio. |
| Ventas y consultas en Odoo | Alta. Una interrupción retrasa el registro de pedidos y su seguimiento. | 1 h | 4 h | Verificar la última copia válida. Recuperar PostgreSQL y, para poner Odoo completo en servicio, recuperar su filestore consistente y validar un pedido y su adjunto. La evidencia de dev demuestra el procedimiento de recuperación de la base. |
| Indicadores para Gerencia | Media. La consulta de reportes puede esperar mientras se prioriza Pesaje y Odoo. | 4 h | 24 h | Recuperar la fuente de datos validada y volver a generar el reporte. Mantener las definiciones de los tableros en el repositorio. |
| Identidad y monitoreo | Alta para la respuesta a incidentes. El equipo necesita acceso y señales de estado. | 2 h | 24 h para configuración | Usar el acceso administrativo local de recuperación. Verificar Keycloak y su PostgreSQL por separado. Recrear la configuración de Grafana y comprobar las sondas y alertas. |

El RPO de Odoo supone una copia vigente cada cuatro horas. Una ejecución omitida, fallida o retrasada puede hacer que se supere el objetivo. El RPO de Pesaje presupone una exportación diaria verificada fuera de su disco. Anota qué copias quedaron automatizadas y cuáles requieren una acción del responsable. Para el laboratorio, una instancia de MinIO en Control cubre la restauración ensayada frente a problemas en los workers. Una pérdida de Control requiere una copia independiente y un procedimiento de recuperación del plano de control.

## Orden de actuación

1. La persona que dirige la prueba registra la hora UTC, el componente afectado y quién puede actuar sobre la VM. El equipo comprueba el impacto con el Service, Grafana o la página de Pesaje.
2. Si falla un pod, verifica el reemplazo y que las réplicas estén listas. Si se pierde el nodo con el PVC local, intenta recuperar el nodo original. Si no vuelve, recupera los datos desde el backup más reciente válido en un entorno limpio.
3. Si falla Pesaje, la persona responsable de planta lleva el registro manual de contingencia. Al restablecer la VM, comprueba el servicio y reconcilia los registros.
4. Da por recuperado el proceso cuando pase su verificación funcional. Guarda la bitácora, contrasta los tiempos con los objetivos y registra la brecha si no se cumplieron.

## Bitácora de las pruebas

| Prueba | Inicio UTC | Primera respuesta fallida | Primera respuesta funcional | Tiempo transcurrido | Evidencia y resultado real |
|---|---|---|---|---|---|
| A. Eliminación de un pod de Odoo dev | | | | | Anota nombre anterior, pod nuevo, vuelta a 2/2 y si el Service mantuvo HTTP 200. |
| B. Apagado de un worker | | | | | Anota el nodo, estado, ubicación de PVC y si fue necesario encenderlo para recuperar el acceso. |
| C. Apagado de Pesaje | | | | | Anota el cambio de la sonda y si reapareció la tabla de descargas. |
| D. Restore de PostgreSQL de Odoo dev | | | | | Anota ID de backup y restore, namespace, PVC nuevo, hash y consulta SQL. |

### Comprobación del punto de recuperación

| Dato | Resultado |
|---|---|
| Fecha UTC de inicio de la copia lógica conservada en `inicio-utc.txt` | |
| Fecha UTC de referencia del fallo o del ejercicio de pérdida de datos | |
| Antigüedad de la copia válida en el momento de referencia | |
| Marca anterior recuperada y marca posterior ausente | |
| Conteo comprobado en la tabla de negocio | |
| Comparación frente al RTO y RPO objetivos | |
| Tamaño del bucket de respaldo para el dimensionamiento de Fase 10 | |

Para medir tiempo de recuperación, resta la hora de inicio del fallo a la primera respuesta funcional verificada. Si la aplicación siguió respondiendo, registra «sin interrupción observable» y mide cuánto tardó el reemplazo del pod. Para el restore mide desde que lo inicias hasta que verificas una consulta de negocio. Identifica el alcance de esa medición como recuperación de base de datos.
