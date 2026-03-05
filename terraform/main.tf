terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Variables
variable "aws_region" {
  default = "us-east-1"
}

variable "project_name" {
  default = "gophish"
}

variable "vpc_cidr" {
  default = "10.0.0.0/16"
}

# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# Public Subnet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security Group
resource "aws_security_group" "gophish" {
  name_prefix = "${var.project_name}-sg"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 3333
    to_port     = 3333
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "GoPhish Admin Interface"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "GoPhish Phishing Server"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# ECR Repository
resource "aws_ecr_repository" "gophish" {
  name                 = var.project_name
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}

# ECS Cluster
resource "aws_ecs_cluster" "gophish" {
  name = var.project_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

# ECS Task Definition
resource "aws_ecs_task_definition" "gophish" {
  family                   = var.project_name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "512"
  memory                   = "1024"
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([{
    name  = "gophish"
    image = "${aws_ecr_repository.gophish.repository_url}:latest"
    essential = true
    portMappings = [
      {
        containerPort = 3333
        protocol      = "tcp"
      },
      {
        containerPort = 80
        protocol      = "tcp"
      }
    ]
    environment = [
      {
        name  = "ADMIN_LISTEN_URL"
        value = "0.0.0.0:3333"
      },
      {
        name  = "PHISH_LISTEN_URL"
        value = "0.0.0.0:80"
      },
      {
        name  = "ADMIN_USE_TLS"
        value = "true"
      },
      {
        name  = "PHISH_USE_TLS"
        value = "false"
      },
      {
        name  = "DB_FILE_PATH"
        value = "/data/gophish.db"
      }
    ]
    secrets = [
      {
        name      = "ADMIN_CERT_PATH"
        valueFrom = aws_secretsmanager_secret.cert_path.arn
      },
      {
        name      = "ADMIN_KEY_PATH"
        valueFrom = aws_secretsmanager_secret.key_path.arn
      }
    ]
    mountPoints = [
      {
        sourceVolume  = "gophish-data"
        containerPath = "/data"
      }
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.gophish.name
        awslogs-region        = var.aws_region
        awslogs-stream-prefix = "ecs"
      }
    }
    healthCheck = {
      command     = ["CMD-SHELL", "wget --no-verbose --tries=1 --spider http://localhost:3333/login || exit 1"]
      interval    = 30
      timeout     = 5
      retries     = 3
      startPeriod = 60
    }
  }])

  volume {
    name = "gophish-data"
    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.gophish.id
      transit_encryption = "ENABLED"
      authorization_config {
        access_point_id = aws_efs_access_point.gophish.id
        iam             = "ENABLED"
      }
    }
  }
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "gophish" {
  name              = "/ecs/${var.project_name}"
  retention_in_days = 30
}

# IAM Roles
resource "aws_iam_role" "ecs_execution_role" {
  name = "${var.project_name}-ecs-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution_role_policy" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "ecs_task_role" {
  name = "${var.project_name}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

# EFS for persistent storage
resource "aws_efs_file_system" "gophish" {
  creation_token = var.project_name
  encrypted      = true

  tags = {
    Name = var.project_name
  }
}

resource "aws_efs_mount_target" "gophish" {
  file_system_id  = aws_efs_file_system.gophish.id
  subnet_id       = aws_subnet.public.id
  security_groups = [aws_security_group.gophish.id]
}

resource "aws_efs_access_point" "gophish" {
  file_system_id = aws_efs_file_system.gophish.id

  posix_user {
    gid = 1000
    uid = 1000
  }

  root_directory {
    path = "/data"
    creation_info {
      owner_gid   = 1000
      owner_uid   = 1000
      permissions = "755"
    }
  }
}

# Secrets Manager
resource "aws_secretsmanager_secret" "cert_path" {
  name = "${var.project_name}/cert-path"
}

resource "aws_secretsmanager_secret" "key_path" {
  name = "${var.project_name}/key-path"
}

# Outputs
output "ecr_repository_url" {
  value = aws_ecr_repository.gophish.repository_url
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.gophish.name
}

output "security_group_id" {
  value = aws_security_group.gophish.id
}
