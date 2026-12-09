FROM spark:3.5.9-scala2.12-java17-python3-ubuntu
USER root
RUN python3 -m pip install --no-cache-dir minio==7.2.18
COPY src/ /opt/exalmar/
WORKDIR /opt/exalmar
USER spark
