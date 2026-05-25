output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = module.vpc.vpc_cidr
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "eks_cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
  sensitive   = false
}

output "eks_cluster_version" {
  description = "EKS cluster version"
  value       = module.eks.cluster_version
}

output "eks_oidc_provider_arn" {
  description = "EKS OIDC provider ARN"
  value       = module.eks.oidc_provider_arn
}

output "eks_node_group_id" {
  description = "EKS node group ID"
  value       = module.eks.node_group_id
}

output "rds_endpoint" {
  description = "RDS database endpoint"
  value       = module.rds.db_instance_endpoint
  sensitive   = true
}

output "rds_database_name" {
  description = "RDS database name"
  value       = module.rds.db_instance_name
}

output "rds_port" {
  description = "RDS database port"
  value       = module.rds.db_instance_port
}

output "redis_endpoint" {
  description = "Redis cluster endpoint"
  value       = module.redis.cluster_address
}

output "redis_port" {
  description = "Redis port"
  value       = module.redis.port
}

output "cloudwatch_log_group_eks" {
  description = "CloudWatch log group for EKS"
  value       = try(aws_cloudwatch_log_group.eks_cluster[0].name, null)
}

output "cloudwatch_log_group_application" {
  description = "CloudWatch log group for application"
  value       = try(aws_cloudwatch_log_group.application[0].name, null)
}

output "kubernetes_config" {
  description = "Kubernetes configuration command"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "environment" {
  description = "Environment"
  value       = var.environment
}

output "region" {
  description = "AWS region"
  value       = var.aws_region
}
