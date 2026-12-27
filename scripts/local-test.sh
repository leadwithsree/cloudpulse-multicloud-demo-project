#!/usr/bin/env bash
set -euo pipefail
docker build -t cloudpulse:local .
docker rm -f cloudpulse-local >/dev/null 2>&1 || true
docker run -d --name cloudpulse-local -p 5000:5000 \
  -e CLOUD_PROVIDER=LOCAL -e ENVIRONMENT=developer-demo cloudpulse:local
echo "Open http://localhost:5000"
curl --fail http://localhost:5000/health
