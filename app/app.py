from flask import Flask, jsonify
from prometheus_client import Counter, generate_latest, CONTENT_TYPE_LATEST
import os
import socket
import time

app = Flask(__name__)
REQUESTS = Counter("cloudpulse_http_requests_total", "HTTP requests", ["endpoint"])
STARTED = time.time()

CLOUD = os.getenv("CLOUD_PROVIDER", "LOCAL")
ENVIRONMENT = os.getenv("ENVIRONMENT", "demo")
VERSION = os.getenv("APP_VERSION", "dev")

@app.get("/")
def home():
    REQUESTS.labels(endpoint="/").inc()
    return f"""<!doctype html>
<html><head><title>CloudPulse</title>
<style>
body{{font-family:system-ui;background:#101827;color:#f8fafc;display:grid;place-items:center;min-height:90vh}}
main{{background:#1e293b;padding:2rem 3rem;border-radius:18px;max-width:620px}}
h1{{color:#60a5fa}}.pill{{display:inline-block;background:#14532d;padding:.4rem .8rem;border-radius:20px}}
</style></head><body><main>
<h1>CloudPulse</h1><p>Multi-cloud DevOps demonstration</p>
<p class="pill">Application healthy</p>
<p><b>Cloud:</b> {CLOUD}</p><p><b>Environment:</b> {ENVIRONMENT}</p>
<p><b>Version:</b> {VERSION}</p><p><b>Instance:</b> {socket.gethostname()}</p>
<p><a href="/info">Runtime information</a> · <a href="/health">Health</a></p>
</main></body></html>"""

@app.get("/health")
def health():
    REQUESTS.labels(endpoint="/health").inc()
    return jsonify(status="healthy", cloud=CLOUD, version=VERSION), 200

@app.get("/ready")
def ready():
    return jsonify(status="ready"), 200

@app.get("/info")
def info():
    REQUESTS.labels(endpoint="/info").inc()
    return jsonify(application="CloudPulse", cloud=CLOUD, environment=ENVIRONMENT,
                   version=VERSION, hostname=socket.gethostname(),
                   uptime_seconds=round(time.time() - STARTED))

@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
