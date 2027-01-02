output "private_route_table_id" {
  description = "ID ของ route table ฝั่ง private ให้ผู้เรียกเพิ่มทางออกเอง เช่น NAT Gateway"
  value       = aws_route_table.private.id
}

output "private_subnet_ids" {
  description = "ID ของ private subnet"
  value       = [for subnet in aws_subnet.private : subnet.id]
}

output "public_subnet_ids" {
  description = "ID ของ public subnet"
  value       = [for subnet in aws_subnet.public : subnet.id]
}

output "vpc_id" {
  description = "ID ของ VPC"
  value       = aws_vpc.main.id
}
