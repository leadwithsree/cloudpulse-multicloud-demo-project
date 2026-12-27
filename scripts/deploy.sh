#!/usr/bin/env bash
set -euo pipefail
: "${IMAGE:?Set IMAGE, e.g. ghcr.io/owner/cloudpulse:latest}"
: "${CLOUD:?Set CLOUD to AZURE or AWS}"
: "${CONTEXT:?Set CONTEXT to the kubectl context name}"

kubectl config use-context "$CONTEXT"
kubectl apply -f k8s/base/namespace.yaml
sed -e "s|ghcr.io/REPLACE_OWNER/cloudpulse:latest|${IMAGE}|g" \
    -e "s|REPLACE_CLOUD|${CLOUD}|g" \
    k8s/base/deployment.yaml | kubectl apply -f -
kubectl apply -f k8s/base/service.yaml
kubectl rollout status deployment/cloudpulse -n cloudpulse --timeout=180s
kubectl get pods,svc,hpa -n cloudpulse
