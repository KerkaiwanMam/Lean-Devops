# ปกติใส่ ID ตรง ๆ เช่น id = "vpc-0abc123"  ที่นี่ค้นจากชื่อเพื่อให้ไฟล์ใช้ได้กับทุกคน
data "aws_vpc" "lab" {
  tags = { Name = "lean-devops-lab-main" }
}

data "aws_subnet" "lab" {
  for_each = local.subnets
  tags     = { Name = "lean-devops-lab-${each.key}" }
}

data "aws_internet_gateway" "lab" {
  tags = { Name = "lean-devops-lab-igw" }
}

data "aws_route_table" "lab" {
  tags = { Name = "lean-devops-lab-public" }
}

import {
  to = aws_vpc.main
  id = data.aws_vpc.lab.id
}

import {
  for_each = local.subnets
  to       = aws_subnet.this[each.key]
  id       = data.aws_subnet.lab[each.key].id
}

import {
  to = aws_internet_gateway.main
  id = data.aws_internet_gateway.lab.id
}

import {
  to = aws_route_table.public
  id = data.aws_route_table.lab.id
}
