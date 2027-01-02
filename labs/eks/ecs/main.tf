# แอปเดียวกันบน ECS Fargate ไว้เทียบกับ infra/ (ตอน 8.12) ไม่มี cluster ให้ดูแล ไม่มี Kubernetes
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

provider "aws" {
  region = "ap-southeast-1"

  default_tags {
    tags = { Project = "lean-devops", Lab = "ecs", ManagedBy = "terraform" }
  }
}

variable "image" {
  description = "image ใน ECR รวม tag เช่น 123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/demo:v1"
  type        = string
}

variable "allowed_cidrs" {
  description = "IP ที่เปิดเว็บได้"
  type        = list(string)
}

locals {
  name = "lean-devops-ecs"
}

module "network" {
  source = "../../terraform/modules/network"

  name = local.name
  cidr = "10.50.0.0/16"
}

# --- load balancer ---
resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "Web traffic to the load balancer"
  vpc_id      = module.network.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = each.key
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_lb" "main" {
  name            = local.name
  subnets         = module.network.public_subnet_ids
  security_groups = [aws_security_group.alb.id]
}

resource "aws_lb_target_group" "app" {
  name                 = local.name
  vpc_id               = module.network.vpc_id
  port                 = 8080
  protocol             = "HTTP"
  target_type          = "ip"
  deregistration_delay = 30

  health_check {
    path = "/healthz"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# --- แอป ---
resource "aws_security_group" "app" {
  name        = "${local.name}-app"
  description = "App tasks"
  vpc_id      = module.network.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

# ดึง image และส่ง log
resource "aws_vpc_security_group_egress_rule" "app_https" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

data "aws_iam_policy_document" "task_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# สิทธิ์ของ ECS ตอนเปิด container ไม่ใช่สิทธิ์ของแอป (แอปใช้ task_role_arn ซึ่ง demo ไม่ต้องมี)
resource "aws_iam_role" "execution" {
  name               = "${local.name}-execution"
  assume_role_policy = data.aws_iam_policy_document.task_trust.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${local.name}"
  retention_in_days = 7
}

resource "aws_ecs_cluster" "main" {
  name = local.name
}

# task definition ≈ Pod template
resource "aws_ecs_task_definition" "app" {
  family                   = local.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.execution.arn

  runtime_platform {
    cpu_architecture        = "X86_64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name                   = "demo"
    image                  = var.image
    essential              = true
    readonlyRootFilesystem = true
    portMappings           = [{ containerPort = 8080 }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = "ap-southeast-1"
        awslogs-stream-prefix = "demo"
      }
    }
  }])
}

# service ≈ Deployment + Service
resource "aws_ecs_service" "app" {
  name            = "demo"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  launch_type     = "FARGATE"
  desired_count   = 2

  # เวอร์ชันใหม่เปิดไม่ขึ้น ย้อนกลับเอง (Kubernetes ไม่ทำให้)
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # มี public IP เพื่อดึง image โดยไม่ต้องมี NAT แต่ security group รับเฉพาะจาก load balancer
  network_configuration {
    subnets          = module.network.public_subnet_ids
    security_groups  = [aws_security_group.app.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "demo"
    container_port   = 8080
  }

  depends_on = [aws_lb_listener.http, aws_iam_role_policy_attachment.execution]
}

output "url" {
  description = "ที่อยู่ของเว็บ"
  value       = "http://${aws_lb.main.dns_name}"
}
