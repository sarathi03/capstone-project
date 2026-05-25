locals {
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "Terraform"
    }
  )
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"

  project_name           = var.project_name
  environment            = var.environment
  vpc_cidr               = var.vpc_cidr
  private_subnet_cidrs   = var.private_subnet_cidrs
  public_subnet_cidrs    = var.public_subnet_cidrs
  availability_zones     = var.availability_zones
  enable_nat_gateway     = true
  enable_vpn_gateway     = false
  enable_flow_logs       = var.environment == "prod"

  tags = local.common_tags
}

# EKS Module
module "eks" {
  source = "./modules/eks"

  project_name              = var.project_name
  environment               = var.environment
  eks_cluster_version       = var.eks_cluster_version
  vpc_id                    = module.vpc.vpc_id
  subnet_ids                = module.vpc.private_subnet_ids
  node_group_desired_size   = var.eks_node_group_desired_size
  node_group_min_size       = var.eks_node_group_min_size
  node_group_max_size       = var.eks_node_group_max_size
  node_instance_types       = var.eks_node_instance_types
  enable_cluster_autoscaler = true

  tags = local.common_tags

  depends_on = [module.vpc]
}

# RDS Module
module "rds" {
  source = "./modules/rds"

  project_name              = var.project_name
  environment               = var.environment
  vpc_id                    = module.vpc.vpc_id
  db_subnet_group_name      = module.rds.db_subnet_group_name
  allocated_storage         = var.rds_allocated_storage
  instance_class            = var.rds_instance_class
  engine_version            = var.rds_engine_version
  backup_retention_period   = var.rds_backup_retention_period
  skip_final_snapshot       = var.environment != "prod"
  enable_multi_az           = var.environment == "prod"
  storage_encrypted         = true
  enable_enhanced_monitoring = var.enable_monitoring

  tags = local.common_tags

  depends_on = [module.vpc]
}

# ElastiCache Redis Module
module "redis" {
  source = "./modules/redis"

  project_name       = var.project_name
  environment        = var.environment
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids
  engine_version     = var.redis_engine_version
  node_type          = var.redis_node_type
  num_cache_nodes    = var.redis_num_cache_nodes
  parameter_group_name = "default.redis7"

  tags = local.common_tags

  depends_on = [module.vpc]
}

# Security Groups
resource "aws_security_group" "eks_cluster" {
  name        = "${var.project_name}-eks-cluster-sg"
  description = "Security group for EKS cluster"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-eks-cluster-sg"
    }
  )
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "eks_cluster" {
  count             = var.enable_logging ? 1 : 0
  name              = "/aws/eks/${var.project_name}-${var.environment}"
  retention_in_days = var.environment == "prod" ? 30 : 7

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-eks-logs"
    }
  )
}

# CloudWatch Log Group for application
resource "aws_cloudwatch_log_group" "application" {
  count             = var.enable_logging ? 1 : 0
  name              = "/aws/iot-platform/${var.environment}"
  retention_in_days = var.environment == "prod" ? 30 : 7

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-app-logs"
    }
  )
}
