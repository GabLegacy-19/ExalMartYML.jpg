FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir pika==1.3.2 redis==5.2.1
COPY servicio.py indicadores.json ./
USER 10001:10001
CMD ["python", "-u", "servicio.py"]
