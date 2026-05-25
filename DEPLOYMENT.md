# Deployment Guide - IoT Monitoring Platform

Complete guide for deploying the IoT Monitoring Platform to production.

## Table of Contents

1. [Local Development](#local-development)
2. [Kubernetes Deployment](#kubernetes-deployment)
3. [AWS Infrastructure](#aws-infrastructure)
4. [CI/CD Pipeline](#cicd-pipeline)
5. [Monitoring](#monitoring)
6. [Scaling](#scaling)
7. [Updates and Rollbacks](#updates-and-rollbacks)

## Local Development

### Prerequisites

- Docker & Docker Compose
- Python 3.11+
- PostgreSQL client tools
- Redis CLI (optional)

### Setup

```bash
# Clone repository
git clone <repository-url>
cd capstone-project

# Create .env file
cat > .env << EOF
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/iot_platform
ENVIRONMENT=development
LOG_LEVEL=INFO
REDIS_URL=redis://localhost:6379/0
MQTT_BROKER=localhost
EOF

# Start services
docker-compose up -d

# Wait for services to be ready
docker-compose ps

# Initialize database
docker-compose exec postgres psql -U postgres -d iot_platform < database/scripts/init.sql

# Run tests
docker-compose exec api pytest tests/ -v

# View logs
docker-compose logs -f api
```

### Access Services

- API: http://localhost:8000
- API Docs: http://localhost:8000/api/docs
- Grafana: http://localhost:3000 (admin/admin)
- Prometheus: http://localhost:9090
- Jaeger: http://localhost:16686

### Stop Services

```bash
docker-compose down -v  # Remove volumes
```

## Kubernetes Deployment

### Prerequisites

- Kubernetes cluster (1.27+)
- kubectl configured
- Helm 3.0+
- AWS IAM roles (for AWS EKS)

### Minikube Setup

```bash
# Start minikube
minikube start --cpus=4 --memory=8192 --disk-size=30g

# Enable ingress addon
minikube addons enable ingress

# Configure Docker to use minikube
eval $(minikube docker-env)
```

### Deploy to Kubernetes

```bash
# Create namespace
kubectl create namespace iot-platform

# Apply base configurations
kubectl apply -f kubernetes/base/

# Verify deployment
kubectl get deployments -n iot-platform
kubectl get pods -n iot-platform
kubectl get svc -n iot-platform

# Check logs
kubectl logs -n iot-platform deployment/api-backend

# Port forward to test
kubectl port-forward -n iot-platform svc/api-backend 8000:8000

# Test API
curl http://localhost:8000/health
```

### Kustomization

```bash
# Deploy development environment
kubectl apply -k kubernetes/overlays/dev/

# Deploy production environment
kubectl apply -k kubernetes/overlays/prod/
```

### Helm Installation

```bash
# Create namespace
kubectl create namespace iot-platform

# Install with Helm
helm install iot-platform kubernetes/helm/iot-platform/ \
  -n iot-platform \
  -f kubernetes/helm/values-prod.yaml

# Verify installation
helm list -n iot-platform
helm status iot-platform -n iot-platform
```

## AWS Infrastructure

### Prerequisites

- AWS CLI configured
- Terraform 1.0+
- AWS account with appropriate permissions

### Infrastructure Setup

```bash
# Navigate to terraform directory
cd terraform/environments/prod

# Initialize Terraform
terraform init \
  -backend-config="bucket=iot-platform-terraform-state" \
  -backend-config="key=prod/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=terraform-locks"

# Validate configuration
terraform validate

# Plan infrastructure
terraform plan -out=tfplan

# Review plan
terraform show tfplan

# Apply infrastructure (requires approval)
terraform apply tfplan

# Get outputs
terraform output -json > outputs.json
```

### EKS Cluster Access

```bash
# Update kubeconfig
aws eks update-kubeconfig \
  --region us-east-1 \
  --name iot-platform-prod

# Verify access
kubectl cluster-info
kubectl get nodes
```

### Database Setup

```bash
# Get RDS endpoint
RDS_ENDPOINT=$(terraform output -raw rds_endpoint)

# Connect to database
psql -h ${RDS_ENDPOINT} -U postgres -d iot_platform

# Run migrations
psql -h ${RDS_ENDPOINT} -U postgres -d iot_platform < database/scripts/init.sql
```

## CI/CD Pipeline

### GitHub Actions

```bash
# Triggers
- Push to main/develop
- Pull requests
- Manual workflow dispatch

# Workflows
1. build.yml - Build Docker image, run tests, security scan
2. deploy-prod.yml - Deploy infrastructure and Kubernetes manifests
```

### Setting Up Secrets

```bash
# GitHub repository secrets to configure

# AWS credentials
AWS_ROLE_TO_ASSUME: arn:aws:iam::ACCOUNT:role/github-actions-role

# Slack notifications
SLACK_WEBHOOK: https://hooks.slack.com/services/...

# Container registry
REGISTRY_USERNAME: github
REGISTRY_PASSWORD: (GitHub token)
```

### OIDC Configuration

```bash
# Create GitHub Actions OIDC provider in AWS
aws iam create-openid-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1

# Create IAM role for GitHub Actions
aws iam create-role \
  --role-name github-actions-role \
  --assume-role-policy-document file://trust-policy.json
```

### Manual Deployment

```bash
# Build Docker image
docker build -t iot-platform:latest backend/

# Tag for registry
docker tag iot-platform:latest <registry>/iot-platform:latest

# Push to registry
docker push <registry>/iot-platform:latest

# Update Kubernetes
kubectl set image deployment/api-backend \
  api=<registry>/iot-platform:latest \
  -n iot-platform
```

## Monitoring

### Prometheus

```bash
# Access Prometheus
kubectl port-forward -n iot-platform svc/prometheus 9090:9090

# View targets
open http://localhost:9090/targets
```

### Grafana

```bash
# Get admin password
kubectl get secret -n iot-platform grafana -o jsonpath="{.data.admin-password}" | base64 --decode

# Port forward
kubectl port-forward -n iot-platform svc/grafana 3000:3000

# Access
open http://localhost:3000
```

### Loki Logs

```bash
# Query logs
kubectl logs -n iot-platform -l app=api-backend -f

# Via Loki endpoint
kubectl port-forward -n iot-platform svc/loki 3100:3100
```

### Jaeger Traces

```bash
# Port forward
kubectl port-forward -n iot-platform svc/jaeger 16686:16686

# Access
open http://localhost:16686
```

## Scaling

### Horizontal Scaling

```bash
# Scale manually
kubectl scale deployment api-backend \
  --replicas=5 \
  -n iot-platform

# View HPA status
kubectl get hpa -n iot-platform

# Edit HPA
kubectl edit hpa api-backend-hpa -n iot-platform
```

### Vertical Scaling

```bash
# Edit resource limits
kubectl edit deployment api-backend -n iot-platform

# Update resource requests/limits in spec.template.spec.containers[0].resources
```

### Auto-scaling

HPA is configured with:
- Min replicas: 2
- Max replicas: 10
- CPU target: 70%
- Memory target: 80%

## Updates and Rollbacks

### Rolling Update

```bash
# Update image
kubectl set image deployment/api-backend \
  api=<registry>/iot-platform:v2.0 \
  -n iot-platform

# Monitor rollout
kubectl rollout status deployment/api-backend -n iot-platform

# View history
kubectl rollout history deployment/api-backend -n iot-platform
```

### Rollback

```bash
# Rollback to previous version
kubectl rollout undo deployment/api-backend -n iot-platform

# Rollback to specific revision
kubectl rollout undo deployment/api-backend \
  --to-revision=2 \
  -n iot-platform

# Check status
kubectl rollout status deployment/api-backend -n iot-platform
```

### Canary Deployment

```bash
# Deploy new version alongside old
kubectl set image deployment/api-backend \
  api=<registry>/iot-platform:canary \
  --record \
  -n iot-platform

# Scale new version
kubectl scale deployment api-backend-canary --replicas=1 -n iot-platform

# Monitor metrics
kubectl top pods -n iot-platform

# Full rollout after verification
kubectl set image deployment/api-backend \
  api=<registry>/iot-platform:v2.0 \
  -n iot-platform
```

## Troubleshooting

### Pod Issues

```bash
# Check pod status
kubectl get pods -n iot-platform
kubectl describe pod <pod-name> -n iot-platform

# View logs
kubectl logs <pod-name> -n iot-platform
kubectl logs <pod-name> -n iot-platform --previous

# Execute command
kubectl exec -it <pod-name> -n iot-platform -- /bin/bash
```

### Database Issues

```bash
# Check RDS instance
aws rds describe-db-instances --db-instance-identifier iot-platform-db

# View logs
aws logs tail /aws/rds/instance/iot-platform-db --follow
```

### Cluster Issues

```bash
# Check cluster health
kubectl get nodes
kubectl top nodes
kubectl describe node <node-name>

# View events
kubectl get events -n iot-platform --sort-by='.lastTimestamp'
```

### Network Issues

```bash
# Test DNS resolution
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup kubernetes.default
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup postgresql.iot-platform

# Test connectivity
kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- curl http://api-backend:8000/health
```

## Disaster Recovery

### Backup

```bash
# Backup Kubernetes manifests
kubectl get all -n iot-platform -o yaml > k8s-backup.yaml

# Backup database
pg_dump -h <rds-endpoint> -U postgres iot_platform > db-backup.sql

# Backup to S3
aws s3 cp k8s-backup.yaml s3://iot-platform-backups/
aws s3 cp db-backup.sql s3://iot-platform-backups/
```

### Restore

```bash
# Restore Kubernetes manifests
kubectl apply -f k8s-backup.yaml

# Restore database
psql -h <rds-endpoint> -U postgres iot_platform < db-backup.sql
```

## Production Checklist

- [ ] Terraform state stored in S3 with encryption
- [ ] Database backups enabled and tested
- [ ] Monitoring and alerting configured
- [ ] Logging to CloudWatch/Loki
- [ ] Secrets managed with AWS Secrets Manager
- [ ] Network policies implemented
- [ ] RBAC configured
- [ ] SSL/TLS certificates valid
- [ ] Auto-scaling tested
- [ ] Disaster recovery plan documented
- [ ] Load testing completed
- [ ] Security scanning enabled

## Support

For issues and assistance:
1. Check logs: `kubectl logs -n iot-platform <pod-name>`
2. Describe resource: `kubectl describe pod <pod-name> -n iot-platform`
3. Review events: `kubectl get events -n iot-platform`
4. Contact platform team or DevOps

---

**Last Updated**: 2025-05-19
**Version**: 1.0.0
