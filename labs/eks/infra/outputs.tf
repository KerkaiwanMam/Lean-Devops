output "cluster_name" {
  description = "ใช้กับ aws eks update-kubeconfig"
  value       = aws_eks_cluster.main.name
}

output "repository_url" {
  description = "ที่เก็บ image ของ demo"
  value       = aws_ecr_repository.demo.repository_url
}

output "viewer_role_arn" {
  description = "role ที่ดูได้อย่างเดียว"
  value       = aws_iam_role.viewer.arn
}
