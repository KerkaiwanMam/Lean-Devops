# ตอน 7.4: รับ network ที่ labs/aws/up.sh สร้างไว้ด้วยมือเข้ามาดูแล โดยไม่สร้างใหม่
terraform {
  required_version = ">= 1.14" # terraform query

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
    tags = { Project = "lean-devops-lab" }
  }
}

locals {
  subnets = {
    public-a  = { zone = "a", cidr = "10.20.1.0/24" }
    public-b  = { zone = "b", cidr = "10.20.2.0/24" }
    private-a = { zone = "a", cidr = "10.20.11.0/24" }
    private-b = { zone = "b", cidr = "10.20.12.0/24" }
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_hostnames = true

  tags = { Name = "lean-devops-lab-main" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "lean-devops-lab-igw" }
}

resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = "ap-southeast-1${each.value.zone}"

  tags = { Name = "lean-devops-lab-${each.key}" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "lean-devops-lab-public" }
}
