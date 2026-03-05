#!/bin/bash
# deploy-aws.sh - Build and deploy GoPhish to AWS ECS

set -e

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}
PROJECT_NAME=${PROJECT_NAME:-gophish}
ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}"

echo "🚀 Deploying GoPhish to AWS"
echo "Account: ${AWS_ACCOUNT_ID}"
echo "Region: ${AWS_REGION}"
echo "Repository: ${ECR_REPO}"

# Step 1: Build the container
echo "📦 Building production container..."
docker build -f Dockerfile.production -t ${PROJECT_NAME}:latest .

# Step 2: Login to ECR
echo "🔐 Logging into ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REPO}

# Step 3: Tag and push
echo "📤 Pushing to ECR..."
docker tag ${PROJECT_NAME}:latest ${ECR_REPO}:latest
docker push ${ECR_REPO}:latest

# Step 4: Deploy with Terraform
echo "🌐 Deploying infrastructure with Terraform..."
cd terraform
terraform init
terraform apply -auto-approve

echo "✅ Deployment complete!"
echo ""
echo "ECR Repository: ${ECR_REPO}"
echo "ECS Cluster: $(terraform output -raw ecs_cluster_name)"
echo ""
echo "Next steps:"
echo "1. Upload SSL certificates to AWS Secrets Manager"
echo "2. Create an ECS service to run the task"
echo "3. Configure Application Load Balancer (optional)"
