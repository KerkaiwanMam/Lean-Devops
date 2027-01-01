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

variable "api_key" {
  type      = string
  sensitive = true
  ephemeral = true
  default   = "not-a-real-key-123" # ของจริงส่งผ่าน TF_VAR_api_key
}

resource "aws_ssm_parameter" "api_key" {
  name             = "/drill/api-key"
  type             = "SecureString"
  value_wo         = var.api_key
  value_wo_version = 1
}
