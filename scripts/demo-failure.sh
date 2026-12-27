#!/usr/bin/env bash
set -euo pipefail
NAMESPACE="${NAMESPACE:-cloudpulse}"
POD="$(kubectl get pods -n "$NAMESPACE" -l app=cloudpulse \
  -o jsonpath='{.items[0].metadata.name}')"
if [[ -z "$POD" ]]; then
  echo "No CloudPulse pod found in namespace $NAMESPACE" >&2
  exit 1
fi
echo "Deleting demo pod: $POD"
kubectl delete pod "$POD" -n "$NAMESPACE"
echo "Watch recovery with: kubectl get pods -n $NAMESPACE -w"
