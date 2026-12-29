output "eks_cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.main.name
}

output "eks_cluster_endpoint" {
  description = "Endpoint for EKS cluster control plane"
  value       = aws_eks_cluster.main.endpoint
}

output "rds_endpoint" {
  description = "Connection endpoint for PokeVault MySQL RDS instance"
  value       = aws_db_instance.mysql.endpoint
}

output "redis_endpoint" {
  description = "Primary endpoint address for PokeVault ElastiCache Redis"
  value       = aws_elasticache_cluster.redis.cache_nodes[0].address
}

output "ecr_repository_urls" {
  description = "Map of ECR repository names to registry URLs"
  value       = { for k, v in aws_ecr_repository.services : k => v.repository_url }
}

output "secrets_manager_arn" {
  description = "ARN of the Secrets Manager configuration secret"
  value       = aws_secretsmanager_secret.config.arn
}

output "eso_irsa_role_arn" {
  description = "ARN of the IAM role for External Secrets Operator IRSA"
  value       = aws_iam_role.eso_irsa.arn
}

output "github_actions_role_arn" {
  description = "ARN of the IAM role assumed by GitHub Actions via OIDC"
  value       = aws_iam_role.github_ci.arn
}
