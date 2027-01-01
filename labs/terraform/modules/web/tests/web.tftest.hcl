mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }

  # OpenTofu สุ่มค่าปลอมตั้งแต่ plan ค่าที่ provider ตรวจรูปแบบจึงต้องกำหนดเอง
  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:ap-southeast-1:123456789012:loadbalancer/app/test/1" }
  }

  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:ap-southeast-1:123456789012:targetgroup/test/1" }
  }

  mock_resource "aws_launch_template" {
    defaults = { id = "lt-12345678" }
  }
}

variables {
  name          = "test"
  vpc_id        = "vpc-12345678"
  subnet_ids    = ["subnet-aaaaaaaa", "subnet-bbbbbbbb"]
  allowed_cidrs = ["203.0.113.7/32"]
  size          = { min = 2, max = 4 }
  user_data     = "#!/bin/bash"
}

run "only_listed_addresses_can_open_the_site" {
  command = plan

  assert {
    condition     = [for rule in aws_vpc_security_group_ingress_rule.lb : rule.cidr_ipv4] == ["203.0.113.7/32"]
    error_message = "load balancer ต้องเปิดเฉพาะช่วง IP ที่ระบุ"
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.app_from_lb.cidr_ipv4 == null
    error_message = "แอปต้องรับจาก load balancer เท่านั้น"
  }
}

run "instances_require_imdsv2_and_encrypted_disk" {
  command = plan

  assert {
    condition     = aws_launch_template.app.metadata_options[0].http_tokens == "required"
    error_message = "ต้องบังคับ IMDSv2"
  }

  assert {
    condition     = tobool(aws_launch_template.app.block_device_mappings[0].ebs[0].encrypted)
    error_message = "disk ต้องเข้ารหัส"
  }
}

run "rejects_bad_size" {
  command = plan

  variables {
    size = { min = 3, max = 2 }
  }

  expect_failures = [var.size]
}

run "rejects_long_name" {
  command = plan

  variables {
    name = "a-name-that-is-longer-than-32-characters"
  }

  expect_failures = [var.name]
}
