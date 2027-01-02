# ตรวจสิ่งที่ถ้าผิดแล้วพังตอนใช้จริง โดยไม่ต้องมี AWS
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"] }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/test" }
  }
}

variables {
  allowed_cidrs = ["203.0.113.7/32"]
}

run "auto_mode_is_complete" {
  command = apply

  assert {
    condition = alltrue([
      aws_eks_cluster.main.compute_config[0].enabled,
      aws_eks_cluster.main.storage_config[0].block_storage[0].enabled,
      aws_eks_cluster.main.kubernetes_network_config[0].elastic_load_balancing[0].enabled,
      !aws_eks_cluster.main.bootstrap_self_managed_addons,
    ])
    error_message = "Auto Mode ต้องเปิดเครื่อง disk และ load balancer พร้อมกัน"
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.cluster) == 5 && length(aws_iam_role_policy_attachment.node) == 2
    error_message = "role ของ Auto Mode ต้องมี policy ครบ"
  }
}

run "api_server_is_not_open_to_everyone" {
  command = plan

  variables {
    allowed_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.allowed_cidrs]
}

run "no_surprise_bill" {
  command = plan

  assert {
    condition     = aws_eks_cluster.main.upgrade_policy[0].support_type == "STANDARD"
    error_message = "ต้องไม่เข้า extended support โดยไม่รู้ตัว"
  }
}

run "registry_keeps_releases" {
  command = plan

  assert {
    condition     = aws_ecr_repository.demo.image_tag_mutability == "IMMUTABLE"
    error_message = "tag ต้องเปลี่ยนไม่ได้"
  }

  assert {
    condition     = alltrue([for rule in jsondecode(aws_ecr_lifecycle_policy.demo.policy).rules : rule.selection.tagStatus != "any"])
    error_message = "กฎ any ลบ image ที่ production ใช้อยู่ได้"
  }
}
