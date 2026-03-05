# GoPhish AWS Deployment Guide

## Overview

This guide explains how to deploy the GoPhish Docker container to AWS using ECS Fargate, ECR, and Terraform.

## Architecture

- **ECS Fargate**: Serverless container runtime
- **ECR**: Container registry for GoPhish images
- **EFS**: Persistent storage for SQLite database
- **Secrets Manager**: SSL certificates and sensitive configuration
- **CloudWatch**: Logging and monitoring
- **Application Load Balancer** (optional): HTTPS termination and traffic distribution

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Docker installed locally
3. Terraform >= 1.0
4. SSL certificates (for production HTTPS)

## Quick Start

### 1. Build and Push to ECR

```bash
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# Build production image
docker build -f Dockerfile.production -t gophish:latest .

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | \
  docker login --username AWS --password-stdin \
  ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

# Create ECR repository (if not exists)
aws ecr create-repository --repository-name gophish --region $AWS_REGION || true

# Tag and push
docker tag gophish:latest ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/gophish:latest
docker push ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/gophish:latest
```

### 2. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 3. Upload SSL Certificates

```bash
# Create or obtain SSL certificates for your domain
# Upload to AWS Secrets Manager

aws secretsmanager create-secret \
  --name gophish/admin-cert \
  --secret-string file://admin.crt

aws secretsmanager create-secret \
  --name gophish/admin-key \
  --secret-string file://admin.key
```

### 4. Create ECS Service

```bash
aws ecs create-service \
  --cluster gophish \
  --service-name gophish-service \
  --task-definition gophish \
  --desired-count 1 \
  --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[$(terraform output -raw subnet_id)],securityGroups=[$(terraform output -raw security_group_id)],assignPublicIp=ENABLED}"
```

## Configuration Options

### Database Options

1. **SQLite (default)**: Uses EFS for persistence
   - Pros: Simple, no additional infrastructure
   - Cons: Single instance only, slower with large datasets

2. **Amazon RDS (MySQL/PostgreSQL)**: 
   - Modify `terraform/main.tf` to add RDS instance
   - Update environment variables in task definition
   - Pros: Multi-AZ, backups, scalable
   - Cons: Additional cost, complexity

### Security Best Practices

1. **Network Security**:
   - Place admin interface (3333) behind VPN or whitelist IPs
   - Use WAF for phishing server (80) if exposed
   - Enable VPC Flow Logs

2. **Data Protection**:
   - Encrypt EFS at rest
   - Use Secrets Manager for all credentials
   - Enable CloudTrail for API auditing

3. **Access Control**:
   - Use IAM roles (not access keys)
   - Enable MFA for AWS console access
   - Restrict security group ingress

### Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `ADMIN_LISTEN_URL` | Admin server bind address | Yes |
| `PHISH_LISTEN_URL` | Phishing server bind address | Yes |
| `ADMIN_USE_TLS` | Enable HTTPS for admin | Yes |
| `PHISH_USE_TLS` | Enable HTTPS for phishing | No |
| `DB_FILE_PATH` | SQLite database path | Yes |
| `ADMIN_CERT_PATH` | SSL certificate path | If TLS enabled |
| `ADMIN_KEY_PATH` | SSL private key path | If TLS enabled |
| `CONTACT_ADDRESS` | Contact email for transparency | Recommended |

### Health Checks

The container includes a health check that verifies the admin interface:

```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://localhost:3333/login || exit 1
```

ECS will automatically restart unhealthy containers.

### Logging

Logs are sent to CloudWatch Logs:
- Log group: `/ecs/gophish`
- Stream prefix: `ecs`
- Retention: 30 days (configurable)

View logs:
```bash
aws logs tail /ecs/gophish --follow
```

## Cost Optimization

1. **Fargate Spot**: Use for non-production workloads (70% savings)
2. **EFS Lifecycle**: Move old logs to Infrequent Access
3. **Reserved Capacity**: Use Savings Plans for steady workloads
4. **ALB Sharing**: Use single ALB for multiple services

## Troubleshooting

### Container Won't Start

```bash
# Check ECS service events
aws ecs describe-services --cluster gophish --services gophish-service

# Check task status
aws ecs describe-tasks --cluster gophish --tasks $(aws ecs list-tasks --cluster gophish --query 'taskArns[0]' --output text)
```

### Database Issues

```bash
# Check EFS mount
aws efs describe-mount-targets --file-system-id $(terraform output -raw efs_id)

# Verify access point
aws efs describe-access-points --file-system-id $(terraform output -raw efs_id)
```

### SSL Certificate Errors

```bash
# Verify certificates are in Secrets Manager
aws secretsmanager list-secrets --filter Key="name",Values="gophish"

# Check IAM permissions for ECS task role
aws iam get-role --role-name gophish-ecs-task-role
```

## Production Checklist

- [ ] SSL certificates configured and validated
- [ ] Domain names configured (Route 53)
- [ ] Admin interface restricted (IP whitelist or VPN)
- [ ] Database backups configured
- [ ] Monitoring and alerting enabled (CloudWatch alarms)
- [ ] Log retention configured
- [ ] Security groups reviewed and minimized
- [ ] IAM roles follow least privilege
- [ ] Container scanning enabled in ECR
- [ ] WAF rules configured (if exposed to internet)
- [ ] Incident response plan documented

## Migration from Local Development

1. Export local SQLite database:
   ```bash
   docker cp gophish-app:/opt/gophish/gophish.db ./gophish.db
   ```

2. Upload to EFS:
   ```bash
   # Mount EFS temporarily and copy database
   ```

3. Update DNS to point to ALB or ECS service

## Support

For issues related to:
- **GoPhish application**: https://github.com/gophish/gophish/issues
- **AWS infrastructure**: AWS Support or Terraform docs
- **Container configuration**: Check logs in CloudWatch
