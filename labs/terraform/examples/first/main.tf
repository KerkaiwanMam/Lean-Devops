# ตอน 7.1: bucket หนึ่งใบ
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

resource "aws_s3_bucket" "notes" {
  bucket = "lean-devops-notes"
}
