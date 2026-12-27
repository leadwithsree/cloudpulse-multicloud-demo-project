# CloudPulse – Multi-Cloud DevOps Demo (Azure AKS + AWS EKS)

**One application. Two clouds. One repeatable deployment workflow.**

CloudPulse is a small Flask application intended for a 5–10 minute physical meetup demonstration. It packages one app as a container, publishes it to GitHub Container Registry (GHCR), deploys it to Azure Kubernetes Service (AKS) and Amazon EKS, exposes health and Prometheus metrics endpoints, and demonstrates Kubernetes desired-state reconciliation by deleting one pod and observing its replacement.

> This is a demonstration starter project, not a production-ready multi-cloud platform. Provision cloud infrastructure before the event, rehearse both clusters, and review cloud charges.

## What is included

- Flask application: `/`, `/health`, `/ready`, `/info`, `/metrics`
- Non-root Docker image
- Kubernetes Deployment (2 replicas), Service (LoadBalancer), and CPU HPA
- Prometheus Operator `ServiceMonitor`
- GitHub Actions build/publish workflow using immutable commit-SHA tags
- Optional manual GitHub Actions deployment workflow for AKS and EKS
- Terraform roots for Azure AKS and AWS EKS
- Local deployment and safe pod-replacement demo scripts

## Architecture

```text
Developer -> GitHub -> GitHub Actions -> GHCR
                                      |
                         +------------+------------+
                         |                         |
                      Azure                      AWS
                       AKS                       EKS
                         |                         |
                    CloudPulse                CloudPulse
                    2 replicas                2 replicas
                         |                         |
                    Prometheus                Prometheus
                    + Grafana                 + Grafana
```

The same image is used in both clouds. Only `CLOUD_PROVIDER` and cluster context differ. This project does not implement cross-cloud traffic failover or shared global observability.

## Prerequisites

### Local tools
- Docker
- Git
- kubectl
- Helm (for monitoring)
- Azure CLI (for AKS)
- AWS CLI (for EKS)
- Terraform >= 1.5
- A GitHub repository with Actions enabled

### Cloud access
- Azure subscription with permissions to create a resource group and AKS.
- AWS account with permissions to create VPC/EKS/IAM resources.
- For EKS Terraform, set `admin_cidr_blocks` to your public IP `/32`.
- GHCR package must be readable by the cluster nodes. For a simple event demo, make the package public after publishing, or configure image pull secrets for a private package.

## 1. Run locally

```bash
docker build -t cloudpulse:local .
docker run --rm -p 5000:5000 \
  -e CLOUD_PROVIDER=LOCAL \
  -e ENVIRONMENT=developer-demo \
  cloudpulse:local
```

Open `http://localhost:5000`. Test:

```bash
curl http://localhost:5000/health
curl http://localhost:5000/ready
curl http://localhost:5000/info
curl http://localhost:5000/metrics
```

Or run `bash scripts/local-test.sh` (it starts a named container in the background).

## 2. Build and publish to GHCR

1. Create a GitHub repository and push this project to its `main` branch.
2. The workflow `.github/workflows/build-push.yml` builds and publishes:
   - `ghcr.io/OWNER/cloudpulse:<12-char-commit-sha>`
   - `ghcr.io/OWNER/cloudpulse:latest`
3. In GitHub, open **Packages** and verify the package exists.
4. For the easiest event setup, set the package visibility to **Public**. If private, configure `imagePullSecrets` in both clusters.

The workflow has `packages: write` permission and uses the automatically supplied `GITHUB_TOKEN`. No long-lived registry token is needed for publishing.

## 3. Provision Azure AKS with Terraform (optional)

```bash
cd terraform/azure
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set your real subscription_id.
az login
az account set --subscription "<SUBSCRIPTION_ID>"
terraform init
terraform validate
terraform plan
terraform apply
```

Connect kubectl:

```bash
az aks get-credentials \
  --resource-group cloudpulse-rg \
  --name cloudpulse-aks \
  --overwrite-existing
kubectl get nodes
```

The example uses two `Standard_D2s_v5` nodes in Central India. Confirm VM availability and pricing in your subscription/region before applying. AKS may require quota increases.

## 4. Provision AWS EKS with Terraform (optional)

```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars
# Edit admin_cidr_blocks to ["YOUR_PUBLIC_IP/32"].
aws configure
terraform init
terraform validate
terraform plan
terraform apply
```

Connect kubectl:

```bash
aws eks update-kubeconfig --region ap-south-1 --name cloudpulse-eks
kubectl get nodes
```

The AWS example uses a VPC module with a single NAT gateway and two `t3.medium` managed nodes. NAT gateways, EKS control plane, worker nodes, and data transfer can incur charges. Check current AWS pricing and service quotas. Do not open the Kubernetes API to `0.0.0.0/0`.

## 5. Deploy CloudPulse to each cluster

After GHCR publishes your image, copy the immutable image tag from the GitHub Actions run. Use the same image tag in both clusters.

### Azure

```bash
az aks get-credentials -g cloudpulse-rg -n cloudpulse-aks --overwrite-existing
export IMAGE="ghcr.io/YOUR_GITHUB_OWNER/cloudpulse:YOUR_SHA_TAG"
export CLOUD=AZURE
export CONTEXT="$(kubectl config current-context)"
bash scripts/deploy.sh
```

### AWS

```bash
aws eks update-kubeconfig --region ap-south-1 --name cloudpulse-eks
export IMAGE="ghcr.io/YOUR_GITHUB_OWNER/cloudpulse:YOUR_SHA_TAG"
export CLOUD=AWS
export CONTEXT="$(kubectl config current-context)"
bash scripts/deploy.sh
```

Check:

```bash
kubectl get pods,svc,hpa -n cloudpulse
kubectl rollout status deployment/cloudpulse -n cloudpulse
```

Wait for the `LoadBalancer` service to receive an external address. For a short event, port-forwarding is often simpler and avoids relying on public DNS:

```bash
kubectl port-forward svc/cloudpulse 8081:80 -n cloudpulse
```

Open `http://localhost:8081`. Use a different local port for the second cluster (for example `8082`).

## 6. Demonstrate self-healing

Make sure the deployment shows `2/2` ready replicas:

```bash
kubectl get deployment cloudpulse -n cloudpulse
kubectl get pods -n cloudpulse -o wide
```

In terminal 1:

```bash
kubectl get pods -n cloudpulse -w
```

In terminal 2:

```bash
bash scripts/demo-failure.sh
```

The Deployment controller creates a replacement pod to restore the desired replica count. Verify:

```bash
kubectl get deployment cloudpulse -n cloudpulse
```

Expected: `READY 2/2` after the replacement is ready.

**Explain accurately:** this demonstrates pod replacement and Kubernetes reconciliation. It does not prove node, zone, region, or cloud-provider disaster recovery. A LoadBalancer may briefly have no ready endpoints while a replacement starts.

## 7. Install Prometheus and Grafana

Run separately in each cluster:

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install monitoring \
  prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace
kubectl get pods -n monitoring
```

Apply the ServiceMonitor:

```bash
kubectl apply -f k8s/monitoring/servicemonitor.yaml
```

The chart's Prometheus Operator selects ServiceMonitors with the `release: monitoring` label. The application Service has the required `app: cloudpulse` label and named `http` port.

Access Grafana:

```bash
kubectl port-forward svc/monitoring-grafana 3000:80 -n monitoring
```

Open `http://localhost:3000`. Retrieve the generated admin password:

```bash
kubectl get secret monitoring-grafana -n monitoring \
  -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

PromQL examples:

```promql
cloudpulse_http_requests_total
```

```promql
sum by (endpoint) (rate(cloudpulse_http_requests_total[1m]))
```

```promql
sum by (pod) (
  rate(container_cpu_usage_seconds_total{
    namespace="cloudpulse", container="cloudpulse"
  }[5m])
)
```

## 8. Optional GitHub Actions deployment workflow

`.github/workflows/deploy-multicloud.yml` supports manual deployment to both clusters. Add two GitHub repository Actions secrets:

- `AKS_KUBECONFIG`: base64-encoded kubeconfig for AKS.
- `EKS_KUBECONFIG`: base64-encoded kubeconfig for EKS.

Generate a base64 value locally:

```bash
base64 -w 0 ~/.kube/config
```

Use separate kubeconfig files/contexts for each cluster. The workflow writes the selected secret to the runner's kubeconfig. Trigger **Actions → Deploy to Azure AKS and AWS EKS → Run workflow** and supply the immutable image tag.

For stronger security, replace long-lived kubeconfig secrets with Azure workload identity/OIDC and AWS IAM role assumption via GitHub OIDC, with narrowly scoped permissions. Treat kubeconfig as a credential.

## 9. Event run-of-show (8 minutes)

1. **0:00–1:00** – Introduce CloudPulse and show the two-cloud architecture.
2. **1:00–2:00** – Show Docker image and explain container portability.
3. **2:00–3:00** – Show successful GitHub Actions build and GHCR image tag.
4. **3:00–4:00** – Open app on AKS, then EKS.
5. **4:00–5:30** – Delete one pod and watch the replacement appear.
6. **5:30–6:30** – Show Grafana and Prometheus metrics.
7. **6:30–7:30** – Explain Terraform, CI/CD, Kubernetes and monitoring.
8. **7:30–8:00** – Close with the key lesson: same container, repeatable deployment, observable runtime.

## 10. Event-day checklist

- [ ] Both clusters and worker nodes are running.
- [ ] GHCR image can be pulled by both clusters.
- [ ] Both deployments show 2/2 ready replicas.
- [ ] Application endpoints work in both clouds.
- [ ] Grafana dashboards and metrics are visible.
- [ ] Pod replacement has been rehearsed in both clusters.
- [ ] kubectl contexts are clearly named (avoid deploying to the wrong cluster).
- [ ] Laptop charger, display adapter, internet hotspot and backup slides are ready.
- [ ] Do not run Terraform destroy or infrastructure provisioning live.

## 11. Cleanup and cost control

Delete the Kubernetes demo resources:

```bash
kubectl delete namespace cloudpulse
helm uninstall monitoring -n monitoring
kubectl delete namespace monitoring
```

Destroy Terraform-managed infrastructure only when you are certain the resources are dedicated to this demo:

```bash
# From terraform/azure
terraform destroy

# From terraform/aws
terraform destroy
```

Review cloud billing after cleanup. Some resources, including disks, public IPs, snapshots, NAT gateways, and load balancers, may have independent lifecycles or charges. Verify the resource groups/VPC before deleting anything.

## Troubleshooting notes

- **ImagePullBackOff:** check GHCR package visibility, image spelling/tag, and image pull credentials.
- **Pending pods:** inspect `kubectl describe pod`; check node capacity, scheduling events, and quotas.
- **LoadBalancer pending:** check cloud controller events and subnet/network configuration; use `kubectl port-forward` for the local demo.
- **No HPA metrics:** verify Metrics Server is available (`kubectl top nodes`).
- **No Prometheus app metrics:** check `ServiceMonitor` labels, Service port name `http`, target path `/metrics`, and Prometheus targets.
- **Wrong cluster:** run `kubectl config current-context` before every destructive or deployment command.

## Security notes

- Never commit `terraform.tfvars`, kubeconfig files, cloud credentials, access keys, or tokens.
- Restrict EKS API endpoint access to trusted IP ranges.
- Use least-privilege cloud identities and GitHub OIDC for non-demo/production use.
- Use private GHCR packages with image pull secrets if public images are not acceptable.
- Keep the demo app free of real personal or confidential data.
- Review and pin GitHub Actions to immutable commit SHAs before production use.

## License

For learning and demonstration. Review dependencies and cloud-provider terms before commercial or production use.
