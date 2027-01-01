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
  default = ["drill-bob", "drill-carol"]
}

resource "aws_iam_user" "this" {
  for_each = toset(var.users)

  name = each.key
}

moved {
  from = aws_iam_user.this[0]
  to   = aws_iam_user.this["drill-alice"]
}

moved {
  from = aws_iam_user.this[1]
  to   = aws_iam_user.this["drill-bob"]
}

moved {
  from = aws_iam_user.this[2]
  to   = aws_iam_user.this["drill-carol"]
}
