# คนนอก → load balancer → แอป  ไม่มีใครข้ามไปหาแอปตรง ๆ ได้
resource "aws_security_group" "lb" {
  name        = "${var.name}-lb"
  description = "load balancer"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-lb" }
}

resource "aws_security_group" "app" {
  name        = "${var.name}-app"
  description = "app"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-app" }
}

resource "aws_vpc_security_group_ingress_rule" "lb" {
  for_each = var.allowed_cidrs

  security_group_id = aws_security_group.lb.id
  description       = "allowed visitors"
  cidr_ipv4         = each.key
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "lb_to_app" {
  security_group_id            = aws_security_group.lb.id
  description                  = "to app"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_ingress_rule" "app_from_lb" {
  security_group_id            = aws_security_group.app.id
  description                  = "from load balancer"
  referenced_security_group_id = aws_security_group.lb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

# ติดตั้ง Docker, ดึงโค้ด และคุยกับ Session Manager
resource "aws_vpc_security_group_egress_rule" "app" {
  security_group_id = aws_security_group.app.id
  description       = "packages, images and Session Manager"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# กฎที่มีคนเพิ่มด้วยมือจะขึ้นใน plan และถูกลบ (ตอน 7.4)
resource "aws_vpc_security_group_rules_exclusive" "lb" {
  security_group_id = aws_security_group.lb.id
  ingress_rule_ids  = [for rule in aws_vpc_security_group_ingress_rule.lb : rule.id]
  egress_rule_ids   = [aws_vpc_security_group_egress_rule.lb_to_app.id]
}

resource "aws_vpc_security_group_rules_exclusive" "app" {
  security_group_id = aws_security_group.app.id
  ingress_rule_ids  = [aws_vpc_security_group_ingress_rule.app_from_lb.id]
  egress_rule_ids   = [aws_vpc_security_group_egress_rule.app.id]
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = var.name
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

# เข้าเครื่องผ่าน Session Manager โดยไม่เปิด SSH
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "app" {
  name = var.name
  role = aws_iam_role.app.name
}
