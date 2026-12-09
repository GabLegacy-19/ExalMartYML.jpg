import json
import os
import sys
import uuid
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pika
import redis

CACHE_KEY = "fase8:indicadores:v1"
CACHE_TTL = 60
QUEUE = "exalmar.reportes"
DATA = Path(__file__).with_name("indicadores.json")
cache = redis.Redis(host="redis", decode_responses=True,
                    socket_connect_timeout=1, socket_timeout=1)


def read_indicators():
    try:
        cached = cache.get(CACHE_KEY)
        if cached is not None:
            return json.loads(cached), "HIT"
    except redis.RedisError:
        return json.loads(DATA.read_text(encoding="utf-8")), "BYPASS"

    value = json.loads(DATA.read_text(encoding="utf-8"))
    try:
        cache.set(CACHE_KEY, json.dumps(value), ex=CACHE_TTL)
    except redis.RedisError:
        return value, "BYPASS"
    return value, "MISS"


@contextmanager
def broker():
    params = pika.ConnectionParameters(
        host="rabbit",
        credentials=pika.PlainCredentials("exalmar_lab", os.environ["RABBIT_PASSWORD"]),
        socket_timeout=3, stack_timeout=5, blocked_connection_timeout=5, heartbeat=30,
    )
    connection = pika.BlockingConnection(params)
    try:
        channel = connection.channel()
        channel.queue_declare(queue=QUEUE, durable=True)
        yield channel
    finally:
        if connection.is_open:
            connection.close()


def publish_report():
    job_id = str(uuid.uuid4())
    with broker() as channel:
        channel.confirm_delivery()
        channel.basic_publish(
            exchange="", routing_key=QUEUE, mandatory=True,
            body=json.dumps({"id": job_id}).encode("utf-8"),
            properties=pika.BasicProperties(
                content_type="application/json", delivery_mode=2, message_id=job_id,
            ),
        )
    return job_id


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, payload, cache_status=None):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        if cache_status:
            self.send_header("X-Cache", cache_status)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path != "/indicadores":
            self.reply(404, {"error": "ruta inexistente"})
            return
        body, status = read_indicators()
        self.reply(200, body, status)

    def do_POST(self):
        if self.path != "/reportes":
            self.reply(404, {"error": "ruta inexistente"})
            return
        if self.headers.get("Content-Length", "0") != "0" or "Transfer-Encoding" in self.headers:
            self.reply(400, {"error": "el reporte de laboratorio se solicita sin cuerpo"})
            return
        try:
            job_id = publish_report()
        except (pika.exceptions.AMQPError, OSError):
            self.log_error("No se pudo confirmar la publicación")
            self.reply(503, {"error": "cola temporalmente indisponible"})
            return
        self.reply(202, {"estado": "encolado", "reporte_id": job_id})


def consume(channel, delivery, properties, body):
    try:
        job_id = str(uuid.UUID(json.loads(body)["id"]))
    except (ValueError, TypeError, KeyError):
        channel.basic_reject(delivery.delivery_tag, requeue=False)
        return
    # En el laboratorio el resultado se emite al log. No hay escrituras de negocio.
    value, _ = read_indicators()
    print(json.dumps({"estado": "procesado", "reporte_id": job_id, "resumen": value},
                     ensure_ascii=False), flush=True)
    channel.basic_ack(delivery.delivery_tag)


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "worker":
        with broker() as channel:
            channel.basic_qos(prefetch_count=1)
            channel.basic_consume(queue=QUEUE, on_message_callback=consume)
            channel.start_consuming()
    else:
        ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
