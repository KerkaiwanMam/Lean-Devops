# module เดิมจากบท 7 เพิ่มสองอย่างที่ EKS ต้องใช้: ป้ายของ subnet และทางออก
module "network" {
  source = "../../terraform/modules/network"

  name = var.name
  cidr = "10.40.0.0/16"

  # ป้ายบอกว่า load balancer วางที่ subnet ไหน ไม่มีป้าย Ingress จะค้างโดยไม่มี ADDRESS
  # ใส่ผ่าน module เท่านั้น ถ้าใส่จากข้างนอกด้วย aws_ec2_tag  apply รอบถัดไปจะถอดออก
  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}

# ทางออกของเครื่องใน private subnet: ดึง image และคุยกับ AWS
# ตัวเดียวพอสำหรับฝึก ระบบจริงใช้ AZ ละตัว ไม่อย่างนั้น AZ นั้นล่มแล้วทุกเครื่องออกไม่ได้
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = { Name = "${var.name}-nat" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = module.network.public_subnet_ids[0]

  tags = { Name = var.name }
}

resource "aws_route" "private_out" {
  route_table_id         = module.network.private_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}
