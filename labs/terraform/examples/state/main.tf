# ตอน 7.3: state อยู่ใน S3 และมี lock
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  backend "s3" {
    bucket       = "lean-devops-tfstate"
    key          = "examples/state.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "ap-southeast-1"
}

variable "db_password" {
  description = "รหัสผ่าน database (ตัวอย่างของการเก็บที่ไม่ดี)"
  type        = string
  sensitive   = true
}

variable "db_password_ephemeral" {
  description = "รหัสผ่านเดียวกัน แต่ไม่ถูกบันทึก"
  type        = string
  ephemeral   = true
}

variable "slow" {
  description = "หน่วงตอน apply กี่วินาที เพื่อให้เห็น lock"
  type        = number
  default     = 0
}

resource "aws_ssm_parameter" "stored" {
  name  = "/demo/stored"
  type  = "SecureString"
  value = var.db_password
}

resource "aws_ssm_parameter" "not_stored" {
  name             = "/demo/not-stored"
  type             = "SecureString"
  value_wo         = var.db_password_ephemeral
  value_wo_version = 1 # เพิ่มเลขเมื่อเปลี่ยนรหัส เพราะ Terraform ไม่มีค่าเดิมไว้เทียบ
}

resource "terraform_data" "slow" {
  triggers_replace = var.slow

  provisioner "local-exec" {
    command = "sleep ${var.slow}"
  }
}
