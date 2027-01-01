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
