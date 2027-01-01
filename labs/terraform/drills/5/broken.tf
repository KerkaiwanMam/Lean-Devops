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
}

resource "aws_vpc" "main" {
  cidr_block = "10.65.0.0/16"
}

resource "aws_subnet" "this" {
  for_each = toset(["10.65.1.0/24", "10.65.2.0/24"])

  vpc_id     = aws_vpc.main.id
  cidr_block = each.key
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route_table_association" "private" {
  for_each = toset([for subnet in aws_subnet.this : subnet.id])

  subnet_id      = each.key
  route_table_id = aws_route_table.private.id
}
