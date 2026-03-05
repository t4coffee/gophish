# Using Custom GoPhish Image with Helm Chart

This guide explains how to build your custom GoPhish Docker image and deploy it using the Helm chart.

## Overview

You have two main options:
1. **Local/Private Registry**: Build locally and use with kind/minikube or push to private registry
2. **Cloud Registry** (ECR, GCR, ACR): Build and push for production Kubernetes clusters

## Step 1: Build Your Custom Image

### Option A: Using Production Dockerfile

```bash
# Navigate to project root
cd /Users/canecorso/Workspace/GoPhish/gophish-after-scanning

# Build the production image
docker build -f Dockerfile.production -t gophish-custom:latest .

# Tag with registry prefix (for pushing)
docker tag gophish-custom:latest your-registry.com/gophish-custom:v1.0.0
```

### Option B: Using Standard Dockerfile

```bash
# Build standard image
docker build -t gophish-custom:latest .

# Tag for registry
docker tag gophish-custom:latest your-registry.com/gophish-custom:v1.0.0
```

### Option C: Build with Custom Modifications

```bash
# Build with specific build args
docker build -f Dockerfile.production \
  --build-arg VERSION=0.12.1 \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  -t gophish-custom:v1.0.0 .
```

## Step 2: Push to Container Registry

### Docker Hub

```bash
# Login
docker login

# Tag with your Docker Hub username
docker tag gophish-custom:latest yourusername/gophish:v1.0.0

# Push
docker push yourusername/gophish:v1.0.0
```

### Amazon ECR

```bash
# Set variables
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/gophish"

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | \
  docker login --username AWS --password-stdin $ECR_REPO

# Create repository (if not exists)
aws ecr create-repository --repository-name gophish --region $AWS_REGION || true

# Tag and push
docker tag gophish-custom:latest ${ECR_REPO}:v1.0.0
docker push ${ECR_REPO}:v1.0.0
```

### Google Container Registry (GCR)

```bash
# Set project
export PROJECT_ID=your-gcp-project

# Configure Docker
gcloud auth configure-docker

# Tag and push
docker tag gophish-custom:latest gcr.io/${PROJECT_ID}/gophish:v1.0.0
docker push gcr.io/${PROJECT_ID}/gophish:v1.0.0
```

### Azure Container Registry (ACR)

```bash
# Login
az acr login --name youracr

# Tag and push
docker tag gophish-custom:latest youracr.azurecr.io/gophish:v1.0.0
docker push youracr.azurecr.io/gophish:v1.0.0
```

## Step 3: Configure Helm Chart

### Method 1: Command Line (Quick)

```bash
cd /Users/canecorso/Workspace/GoPhish/gophish-after-scanning/k8s/helm/gophish

# Install with custom image
helm install my-gophish . \
  --set image.repository=yourusername/gophish \
  --set image.tag=v1.0.0 \
  --set image.pullPolicy=Always
```

### Method 2: Custom values.yaml (Recommended)

Create `values-custom.yaml`:

```yaml
# Custom image configuration
image:
  repository: yourusername/gophish  # or your-registry.com/gophish
  pullPolicy: IfNotPresent
  tag: "v1.0.0"

# If using private registry
imagePullSecrets:
  - name: regcred  # kubectl create secret docker-registry regcred ...

# GoPhish configuration
gophish:
  adminServer:
    listenUrl: 0.0.0.0:3333
    useTls: false
  phishServer:
    listenUrl: 0.0.0.0:80
    useTls: false
  dbPath: /data/gophish.db
  contactAddress: admin@example.com

# Service configuration
service:
  admin:
    type: ClusterIP
    port: 3333
  phish:
    type: LoadBalancer
    port: 80

# Persistence
persistence:
  enabled: true
  size: 5Gi
  storageClass: ""  # Use default
```

Then install:

```bash
helm install my-gophish . -f values-custom.yaml
```

## Step 4: Deploy to Kubernetes

### Local Development (kind/minikube)

```bash
# Load image into kind (if using kind)
kind load docker-image gophish-custom:latest

# Install with local image
helm install my-gophish . \
  --set image.repository=gophish-custom \
  --set image.tag=latest \
  --set image.pullPolicy=Never
```

### Production Cluster

```bash
# Create namespace
kubectl create namespace gophish

# Create image pull secret (for private registries)
kubectl create secret docker-registry regcred \
  --docker-server=your-registry.com \
  --docker-username=username \
  --docker-password=password \
  --docker-email=email@example.com \
  -n gophish

# Install with custom values
helm install my-gophish . \
  -f values-custom.yaml \
  -n gophish \
  --set imagePullSecrets[0].name=regcred
```

## Complete Examples

### Example 1: Docker Hub + TLS Enabled

```bash
# Build and push
docker build -f Dockerfile.production -t myuser/gophish:prod .
docker push myuser/gophish:prod

# Create values file
cat > values-prod.yaml <<EOF
image:
  repository: myuser/gophish
  tag: prod
  pullPolicy: Always

gophish:
  adminServer:
    useTls: true
    certPath: /certs/tls.crt
    keyPath: /certs/tls.key
  contactAddress: security@company.com

secrets:
  adminCert:
    enabled: true
    value: |
$(cat admin.crt | sed 's/^/      /')
  adminKey:
    enabled: true
    value: |
$(cat admin.key | sed 's/^/      /')

ingress:
  admin:
    enabled: true
    hosts:
      - host: gophish.company.com
        paths:
          - path: /
            pathType: Prefix
EOF

# Deploy
helm install gophish-prod . -f values-prod.yaml
```

### Example 2: Amazon EKS with ECR

```bash
# Build and push to ECR
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/gophish"

# Build
docker build -f Dockerfile.production -t gophish:eks .

# Push
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REPO
docker tag gophish:eks ${ECR_REPO}:eks
docker push ${ECR_REPO}:eks

# Create values file
cat > values-eks.yaml <<EOF
image:
  repository: ${ECR_REPO}
  tag: eks
  pullPolicy: Always

replicaCount: 2

resources:
  limits:
    cpu: 1000m
    memory: 1Gi
  requests:
    cpu: 500m
    memory: 512Mi

persistence:
  enabled: true
  size: 10Gi
  storageClass: gp2  # EBS gp2 for EKS

service:
  admin:
    type: ClusterIP
  phish:
    type: LoadBalancer
    annotations:
      service.beta.kubernetes.io/aws-load-balancer-type: nlb
EOF

# Deploy
helm install gophish-eks . -f values-eks.yaml
```

### Example 3: Local Development with hot-reload

```bash
# Build local image
docker build -f Dockerfile.production -t gophish:dev .

# For kind cluster
kind load docker-image gophish:dev

# Install with dev values
helm install gophish-dev . \
  --set image.repository=gophish \
  --set image.tag=dev \
  --set image.pullPolicy=Never \
  --set persistence.enabled=false \
  --set gophish.adminServer.useTls=false \
  --set service.admin.type=NodePort \
  --set service.phish.type=NodePort

# Port forward to access
kubectl port-forward svc/gophish-dev-admin 3333:3333
```

## Verification

### Check Deployment

```bash
# Verify pod is running
kubectl get pods -l app.kubernetes.io/name=gophish

# Check logs
kubectl logs -l app.kubernetes.io/name=gophish --tail=20

# Verify image used
kubectl get pods -l app.kubernetes.io/name=gophish -o jsonpath='{.items[0].spec.containers[0].image}'
```

### Access GoPhish

```bash
# Port forward for admin interface
kubectl port-forward svc/my-gophish-admin 3333:3333

# Or get external IP for phishing server
kubectl get svc my-gophish-phish
```

## Troubleshooting

### ImagePullBackOff Error

```bash
# Check if image exists
kubectl describe pod <pod-name>

# Verify registry credentials
kubectl get secret regcred -o yaml

# For local images, ensure pullPolicy: Never
```

### ErrImagePull Error

```bash
# Verify image tag exists
docker images | grep gophish

# Check registry authentication
docker pull your-registry.com/gophish:v1.0.0
```

### Private Registry Issues

```bash
# Create secret manually
kubectl create secret docker-registry regcred \
  --docker-server=https://index.docker.io/v1/ \
  --docker-username=<username> \
  --docker-password=<password> \
  --docker-email=<email>

# Update values to use it
helm upgrade my-gophish . --set imagePullSecrets[0].name=regcred
```

## Best Practices

1. **Tag Strategy**: Use semantic versioning (v1.0.0) not "latest"
2. **Image Pull Policy**: Use `IfNotPresent` for stability, `Always` for development
3. **Registry Authentication**: Always use imagePullSecrets for private registries
4. **Resource Limits**: Set appropriate CPU/memory limits
5. **Persistence**: Enable PVC for production to avoid data loss
6. **Security**: Run as non-root user (1000), drop all capabilities except NET_BIND_SERVICE

## Upgrading the Image

```bash
# Build new version
docker build -f Dockerfile.production -t yourusername/gophish:v1.1.0 .
docker push yourusername/gophish:v1.1.0

# Upgrade Helm release
helm upgrade my-gophish . --set image.tag=v1.1.0

# Rollback if needed
helm rollback my-gophish 1
```

## Summary

1. **Build**: `docker build -f Dockerfile.production -t gophish:v1.0.0 .`
2. **Tag**: `docker tag gophish:v1.0.0 registry/gophish:v1.0.0`
3. **Push**: `docker push registry/gophish:v1.0.0`
4. **Deploy**: `helm install my-gophish . --set image.repository=registry/gophish --set image.tag=v1.0.0`

The Helm chart is flexible and works with any container registry or local images.
