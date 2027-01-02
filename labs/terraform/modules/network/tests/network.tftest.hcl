# รันโดยไม่ต้องมี AWS เลย: provider เป็นของปลอม
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"]
    }
  }
}

variables {
  name = "test"
}

run "two_zones_by_default" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2
    error_message = "ต้องมี public และ private อย่างละ 2"
  }

  assert {
    condition     = length(distinct([for subnet in aws_subnet.public : subnet.availability_zone])) == 2
    error_message = "public subnet ต้องอยู่คนละ AZ"
  }
}

run "subnets_do_not_overlap" {
  command = plan

  variables {
    zone_count = 3
  }

  assert {
    condition = length(distinct(concat(
      [for subnet in aws_subnet.public : subnet.cidr_block],
      [for subnet in aws_subnet.private : subnet.cidr_block],
    ))) == 6
    error_message = "ช่วง IP ซ้ำกัน"
  }
}

run "private_has_no_way_out" {
  command = apply # route รู้ค่าหลัง apply เท่านั้น ยังเป็นของปลอมเหมือนเดิม

  assert {
    condition     = length([for route in aws_route_table.private.route : route if route.cidr_block == "0.0.0.0/0"]) == 0
    error_message = "private subnet ต้องไม่มีทางออกอินเทอร์เน็ต"
  }
}

run "rejects_small_cidr" {
  command = plan

  variables {
    cidr = "10.20.0.0/24"
  }

  expect_failures = [var.cidr]
}

run "subnets_carry_extra_tags" {
  command = plan

  variables {
    public_subnet_tags = { "kubernetes.io/role/elb" = "1" }
  }

  assert {
    condition     = alltrue([for subnet in aws_subnet.public : subnet.tags["kubernetes.io/role/elb"] == "1" && subnet.tags["Name"] != ""])
    error_message = "tag เพิ่มต้องอยู่ครบและไม่ทับชื่อ"
  }

  assert {
    condition     = alltrue([for subnet in aws_subnet.private : !contains(keys(subnet.tags), "kubernetes.io/role/elb")])
    error_message = "ป้ายของ public ต้องไม่ไปติด private"
  }
}
