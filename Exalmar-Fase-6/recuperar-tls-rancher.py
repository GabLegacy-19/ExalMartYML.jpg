#!/usr/bin/env python3
"""Restore serving TLS for the Rancher webhook in Exalmar's downstream k3s."""

import base64
import json
import subprocess
import tempfile
from pathlib import Path

NAMESPACE = "cattle-system"
SERVICE = "rancher-webhook"
SECRET = "cattle-webhook-tls"
DNS_NAME = f"{SERVICE}.{NAMESPACE}.svc"
RECOVERY_LABEL = "exalmar.lab/tls-recovery"
WEBHOOK_KINDS = ("validatingwebhookconfigurations", "mutatingwebhookconfigurations")


def kubectl(*args, payload=None):
    raw = None if payload is None else json.dumps(payload)
    return subprocess.run(
        ["sudo", "k3s", "kubectl", *args],
        input=raw, text=True, stdout=subprocess.PIPE, check=True,
    ).stdout.strip()


def make_certificates(secret_directory):
    ca = secret_directory / "ca.crt"
    key = secret_directory / "tls.key"
    certificate = secret_directory / "tls.crt"

    def openssl(*args):
        subprocess.run(
            ["openssl", *args], cwd=secret_directory, check=True,
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
        )

    openssl(
        "req", "-new", "-x509", "-newkey", "rsa:3072", "-nodes", "-sha256",
        "-days", "90", "-subj", "/CN=Exalmar Rancher Webhook Recovery CA",
        "-addext", "basicConstraints=critical,CA:TRUE,pathlen:0",
        "-addext", "keyUsage=critical,keyCertSign,cRLSign",
        "-keyout", "ca.key", "-out", ca.name,
    )
    openssl(
        "req", "-new", "-newkey", "rsa:2048", "-nodes", "-sha256",
        "-subj", f"/CN={DNS_NAME}", "-keyout", key.name, "-out", "tls.csr",
    )
    (secret_directory / "server.cnf").write_text(
        "[server]\n"
        "basicConstraints=critical,CA:FALSE\n"
        "keyUsage=critical,digitalSignature,keyEncipherment\n"
        "extendedKeyUsage=serverAuth\n"
        f"subjectAltName=DNS:{DNS_NAME},DNS:{DNS_NAME}.cluster.local\n",
        encoding="ascii",
    )
    openssl(
        "x509", "-req", "-in", "tls.csr", "-CA", ca.name, "-CAkey", "ca.key",
        "-CAcreateserial", "-days", "90", "-sha256", "-extfile", "server.cnf",
        "-extensions", "server", "-out", certificate.name,
    )
    openssl("verify", "-CAfile", ca.name, "-verify_hostname", DNS_NAME, certificate.name)

    encoded = {
        path.name: base64.b64encode(path.read_bytes()).decode("ascii")
        for path in (ca, key, certificate)
    }
    return {
        "apiVersion": "v1",
        "kind": "Secret",
        "metadata": {
            "name": SECRET, "namespace": NAMESPACE,
            "labels": {RECOVERY_LABEL: "manual"},
        },
        "type": "kubernetes.io/tls",
        "data": encoded,
    }


def target_patches(ca):
    for kind in WEBHOOK_KINDS:
        configs = json.loads(kubectl("get", kind, "-o", "json"))["items"]
        for configuration in configs:
            metadata = configuration["metadata"]
            patch = [{
                "op": "test", "path": "/metadata/resourceVersion",
                "value": metadata["resourceVersion"],
            }]
            count = 0
            for index, entry in enumerate(configuration.get("webhooks", [])):
                client = entry.get("clientConfig", {})
                service = client.get("service", {})
                if service.get("name") != SERVICE or service.get("namespace") != NAMESPACE:
                    continue
                count += 1
                bundle = base64.b64decode(client.get("caBundle", ""), validate=True)
                if ca.strip() in bundle:
                    continue
                updated = (bundle.rstrip() + b"\n" if bundle else b"") + ca
                patch.append({
                    "op": "add", "path": f"/webhooks/{index}/clientConfig/caBundle",
                    "value": base64.b64encode(updated).decode("ascii"),
                })
            if count:
                yield kind, metadata["name"], count, patch


def main():
    nodes = json.loads(kubectl("get", "nodes", "-o", "json"))["items"]
    if not {"control", "worker1", "worker2"} <= {n["metadata"]["name"] for n in nodes}:
        raise SystemExit("Ejecuta este script en Control, en el clúster de tres nodos de Exalmar.")

    deployment = json.loads(kubectl("-n", NAMESPACE, "get", "deployment", SERVICE, "-o", "json"))
    volumes = deployment["spec"]["template"]["spec"].get("volumes", [])
    if not any(v.get("secret", {}).get("secretName") == SECRET for v in volumes):
        raise SystemExit("El Deployment instalado no está configurado para usar ese Secret.")

    existing = kubectl("-n", NAMESPACE, "get", "secret", SECRET, "--ignore-not-found", "-o", "json")
    secret = None
    if existing:
        saved = json.loads(existing)
        if saved["metadata"].get("labels", {}).get(RECOVERY_LABEL) != "manual":
            raise SystemExit(f"{SECRET} ya existe y pertenece a Rancher. Comprueba el rollout.")
        ca = base64.b64decode(saved["data"]["ca.crt"], validate=True)
    else:
        with tempfile.TemporaryDirectory(prefix="exalmar-webhook-") as temporary:
            secret = make_certificates(Path(temporary))
        ca = base64.b64decode(secret["data"]["ca.crt"], validate=True)

    plans = list(target_patches(ca))
    if not plans:
        raise SystemExit("No encontré configuraciones de admisión que apunten al servicio esperado.")

    if secret is not None:
        kubectl("-n", NAMESPACE, "create", "-f", "-", "--dry-run=server", "-o", "name", payload=secret)

    changes = []
    for kind, name, count, patch in plans:
        print(f"{kind}/{name}: {count} entradas dirigidas al servicio de Rancher.", flush=True)
        if len(patch) > 1:
            args = ("patch", kind, name, "--type=json", "-p", json.dumps(patch))
            kubectl(*args, "--dry-run=server", "-o", "name")
            changes.append(args)

    if secret is not None:
        print(kubectl("-n", NAMESPACE, "create", "-f", "-", "-o", "name", payload=secret))
    for args in changes:
        print(kubectl(*args, "-o", "name"))

    print("TLS configurado. Verifica el rollout y la creación de namespaces con dry-run.")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        if error.cmd[0] == "openssl":
            print(error.stderr or "No se pudo generar el certificado.")
        raise SystemExit("La reparación se detuvo. Conserva el mensaje de error mostrado arriba.")
