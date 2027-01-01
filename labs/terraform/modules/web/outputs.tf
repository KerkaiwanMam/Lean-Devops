output "autoscaling_group_name" {
  description = "ชื่อ Auto Scaling group"
  value       = aws_autoscaling_group.app.name
}

output "url" {
  description = "ที่อยู่ของเว็บ"
  value       = "http://${aws_lb.main.dns_name}"
}
