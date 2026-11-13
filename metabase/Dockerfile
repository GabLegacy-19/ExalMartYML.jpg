# Imagen oficial de Metabase (si este tag no existe, usa otro de hub.docker.com/r/metabase/metabase/tags)
FROM metabase/metabase:v0.50.9
# Metabase guarda sus tableros en un archivo (H2) dentro de un volumen persistente
ENV MB_DB_FILE=/metabase-data/metabase.db
# Limitamos la memoria de Java para que no se coma la VM
ENV JAVA_OPTS="-Xmx512m"
EXPOSE 3000
