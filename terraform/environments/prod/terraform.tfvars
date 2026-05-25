aws_region = "us-east-1"
environment = "prod"
project_name = "iot-platform"

vpc_cidr             = "10.0.0.0/16"
private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]

# EKS configuration
eks_cluster_version           = "1.27"
eks_node_group_desired_size   = 3
eks_node_group_min_size       = 2
eks_node_group_max_size       = 10
eks_node_instance_types       = ["t3.medium"]

# RDS configuration
rds_allocated_storage       = 100
rds_instance_class          = "db.t3.large"
rds_engine_version          = "15.3"
rds_backup_retention_period = 30

# Redis configuration
redis_engine_version  = "7.0"
redis_node_type       = "cache.t3.small"
redis_num_cache_nodes = 1

# Monitoring and logging
enable_monitoring = true
enable_logging    = true

tags = {
  CostCenter = "engineering"
  Owner      = "platform-team"
  Compliance = "pci-dss"
}
