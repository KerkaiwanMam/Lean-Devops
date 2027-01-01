provider "aws" {
  region = "ap-southeast-1"

  default_tags {
    tags = {
      Project     = "lean-devops"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

locals {
  name = "lean-devops-prod"
  # script เดียวกับบท 6 เปลี่ยนแค่ชื่อเวอร์ชัน
  user_data = replace(file("${path.root}/../../../aws/user-data.sh"), "RELEASE=v1\n", "RELEASE=${var.release}\n")
}

module "network" {
  source = "../../modules/network"

  name = local.name
  cidr = "10.30.0.0/16"
}

module "web" {
  source = "../../modules/web"

  name          = local.name
  vpc_id        = module.network.vpc_id
  subnet_ids    = module.network.public_subnet_ids
  allowed_cidrs = var.allowed_cidrs
  size          = { min = 2, max = 4 }
  user_data     = local.user_data
}

output "url" {
  description = "ที่อยู่ของเว็บ"
  value       = module.web.url
}
