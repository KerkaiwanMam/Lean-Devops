# ตอน 7.2: subnet สี่อันจากข้อมูลชุดเดียว
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = "ap-southeast-1"

  default_tags {
    tags = local.tags
  }
}

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  tags = {
    Project     = "lean-devops"
    Environment = var.environment
  }
}

resource "aws_vpc" "main" {
  cidr_block = var.cidr

  tags = { Name = "lean-devops-${var.environment}" }
}

resource "aws_subnet" "this" {
  for_each = var.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.cidr, 8, each.value.number)
  availability_zone = data.aws_availability_zones.available.names[each.value.zone]

  tags = { Name = each.key }
}
