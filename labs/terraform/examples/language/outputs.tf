output "subnet_ids" {
  description = "ID ของ subnet แยกตามชื่อ"
  value       = { for name, subnet in aws_subnet.this : name => subnet.id }
}

output "vpc_id" {
  description = "ID ของ VPC"
  value       = aws_vpc.main.id
}
