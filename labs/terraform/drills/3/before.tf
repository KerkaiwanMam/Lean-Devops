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

variable "users" {
  type    = list(string)
  default = ["drill-alice", "drill-bob", "drill-carol"]
}

resource "aws_iam_user" "this" {
  count = length(var.users)

  name = var.users[count.index]
}
