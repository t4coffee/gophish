


## Project Overview: GoPhish Containerized Deployment

### What This Project Is

This is **GoPhish** - an open-source phishing simulation and security awareness training platform - packaged for modern containerized deployment. The project takes the original GoPhish application and makes it deployable on:

1. **Docker** (local development)
2. **Docker Compose** (multi-container orchestration)
3. **Kubernetes** (via Helm chart)
4. **AWS ECS/Fargate** (via Terraform)
5. **Any Kubernetes cluster** (cloud-agnostic)

### What It Does

**Core Application:**
- **Phishing Campaign Management**: Create and manage simulated phishing emails and landing pages
- **Security Awareness Training**: Track user interactions (clicks, credential submissions)
- **Reporting & Analytics**: Dashboard showing campaign results and user susceptibility
- **Email Integration**: Send emails via SMTP, track opens and clicks
- **Landing Page Builder**: Create realistic phishing page templates

**Infrastructure Features:**
- **Web Admin Interface** (port 3333): Campaign management dashboard
- **Phishing Server** (port 80): Delivers phishing emails and landing pages
- **SQLite Database**: Stores campaigns, results, and templates (persistent storage)
- **TLS/SSL Support**: Optional HTTPS for admin interface

### Project Structure

```
gophish-after-scanning/
├── Original GoPhish source code (Go application)
├── docker/                     # Docker configuration
│   ├── Dockerfile              # Multi-stage build (Node.js + Go + Alpine)
│   ├── Dockerfile.production   # Hardened production image
│   └── docker-compose*.yml     # Local development orchestration
├── k8s/
│   ├── helm/gophish/          # Helm chart for Kubernetes
│   │   ├── Chart.yaml         # Chart metadata
│   │   ├── values.yaml        # Default configuration
│   │   └── templates/         # K8s resource templates
│   └── HELM_IMAGE_GUIDE.md    # How to use custom images
├── terraform/
│   └── main.tf                # AWS ECS/Fargate infrastructure
├── AWS_DEPLOYMENT.md          # AWS deployment guide
└── deploy-aws.sh              # Automated AWS deployment script
```

### How to Use It

#### 1. Local Development (Docker)

```bash
# Build and run locally
docker-compose -f docker-compose-macos.yml up -d --build

# Access
open http://localhost:3333/login
# Default credentials shown in logs: admin / <random-password>
```

#### 2. Kubernetes (Helm)

```bash
cd k8s/helm/gophish

# Basic install
helm install my-gophish .

# With custom image and TLS
helm install my-gophish . \
  --set image.repository=yourname/gophish \
  --set image.tag=v1.0.0 \
  --set gophish.adminServer.useTls=true

# Port forward to access
kubectl port-forward svc/my-gophish-admin 3333:3333
```

#### 3. AWS Production (Terraform + ECS)

```bash
# Set AWS credentials
export AWS_REGION=us-east-1

# Deploy infrastructure
cd terraform
terraform init
terraform apply

# Or use automated script
./deploy-aws.sh
```

#### 4. Custom Image Build & Deploy

```bash
# Build production image
docker build -f Dockerfile.production -t mycompany/gophish:v1.0.0 .

# Push to registry
docker push mycompany/gophish:v1.0.0

# Deploy with Helm using custom image
helm install my-gophish k8s/helm/gophish \
  --set image.repository=mycompany/gophish \
  --set image.tag=v1.0.0
```

### Key Configuration Options

**Environment Variables (Docker):**
- `ADMIN_LISTEN_URL`: Admin interface bind address (default: 0.0.0.0:3333)
- `PHISH_LISTEN_URL`: Phishing server bind address (default: 0.0.0.0:80)
- `ADMIN_USE_TLS`: Enable HTTPS for admin (default: false)
- `CONTACT_ADDRESS`: Contact email for transparency
- `DB_FILE_PATH`: SQLite database location

**Helm Values:**
- `replicaCount`: Number of pods
- `persistence.enabled`: Enable persistent storage
- `ingress.enabled`: Expose via Ingress controller
- `resources.limits`: CPU/memory constraints

### Security Considerations

- **Admin Interface**: Should NOT be exposed to public internet without VPN/IP whitelist
- **TLS Certificates**: Enable for production deployments
- **Network Policies**: Restrict pod-to-pod communication
- **Non-root User**: Container runs as UID 1000
- **Image Scanning**: ECR/Trivy scanning enabled

### When to Use What

| Environment | Tool | Best For |
|-------------|------|----------|
| Local dev | Docker Compose | Testing, development |
| Small production | Docker + VM | Single server deployment |
| Enterprise | Kubernetes + Helm | Scale, high availability |
| AWS Cloud | ECS + Terraform | Serverless, managed infrastructure |
| Multi-cloud | Helm chart | Portability across providers |

The project transforms GoPhish from a simple binary into a cloud-native, production-ready application suitable for enterprise security teams and penetration testers.
