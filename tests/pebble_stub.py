#!/usr/bin/env python3
"""Minimal HTTPS ACME directory stub for Tier 1 when Docker/Pebble is unavailable.

CI starts real Pebble. This stub only answers GET /dir with a newOrder key so
the skeleton directory check can run on agent VMs without Docker.
"""
from __future__ import annotations

import json
import ssl
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path


def _self_signed(cert_file: Path, key_file: Path) -> None:
    from datetime import datetime, timedelta, timezone

    try:
        from cryptography import x509
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import ec
        from cryptography.x509.oid import NameOID
    except ImportError:
        # Fall back to openssl CLI when cryptography is missing.
        import subprocess

        subprocess.check_call(
            [
                "openssl",
                "req",
                "-x509",
                "-newkey",
                "ec",
                "-pkeyopt",
                "ec_paramgen_curve:prime256v1",
                "-keyout",
                str(key_file),
                "-out",
                str(cert_file),
                "-days",
                "1",
                "-nodes",
                "-subj",
                "/CN=localhost",
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return

    key = ec.generate_private_key(ec.SECP256R1())
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "localhost")])
    now = datetime.now(timezone.utc)
    cert = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now)
        .not_valid_after(now + timedelta(days=1))
        .sign(key, hashes.SHA256())
    )
    key_file.write_bytes(
        key.private_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PrivateFormat.TraditionalOpenSSL,
            encryption_algorithm=serialization.NoEncryption(),
        )
    )
    cert_file.write_bytes(cert.public_bytes(serialization.Encoding.PEM))


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args) -> None:  # noqa: A003
        return

    def do_GET(self) -> None:  # noqa: N802
        if self.path.rstrip("/") != "/dir":
            self.send_error(404)
            return
        body = json.dumps(
            {
                "newNonce": "https://127.0.0.1:14000/nonce-plz",
                "newAccount": "https://127.0.0.1:14000/sign-me-up",
                "newOrder": "https://127.0.0.1:14000/order-plz",
            }
        ).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def main() -> None:
    tmp = Path(tempfile.mkdtemp(prefix="pebble-stub-"))
    cert = tmp / "cert.pem"
    key = tmp / "key.pem"
    _self_signed(cert, key)
    httpd = HTTPServer(("127.0.0.1", 14000), Handler)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(certfile=str(cert), keyfile=str(key))
    httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    thread = threading.Thread(target=httpd.serve_forever, daemon=True)
    thread.start()
    print("pebble-stub listening on https://127.0.0.1:14000/dir", flush=True)
    thread.join()


if __name__ == "__main__":
    main()
