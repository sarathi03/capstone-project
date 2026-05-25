<<<<<<< HEAD
# IoT Monitoring Platform - Capstone Project

A comprehensive production-grade IoT monitoring platform demonstrating end-to-end DevOps practices.

## Project Overview

This capstone project demonstrates a complete DevOps workflow for a real-world IoT monitoring platform that collects, processes, and visualizes data from IoT devices using modern cloud-native technologies.

### Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    IoT Devices (MQTT)                            │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
        ┌────────────────────────────────────┐
        │   MQTT Broker (Mosquitto)          │
        │   Kubernetes Pod                   │
        └────────────────┬───────────────────┘
                         │
        ┌────────────────┼────────────────────────┐
        ▼                ▼                        ▼
  ┌──────────┐   ┌────────────────┐   ┌──────────────────┐
  │  Data    │   │  API Backend   │   │ Stream Processor │
  │ Pipeline │   │  (REST API)    │   │   (Kafka)        │
  │(PostgreSQL)  │  (Python)      │   │                  │
  └──────────┘   └────┬───────────┘   └──────────────────┘
                      │
        ┌─────────────┼──────────────────┐
        ▼             ▼                  ▼
   ┌─────────┐  ┌──────────┐     ┌─────────────────┐
   │ Metrics │  │ Logs     │     │ Traces          │
   │Prometheus│ │(Loki)    │     │ (Jaeger)        │
   └────┬────┘  └────┬─────┘     └────┬────────────┘
        │            │                 │
        └────────────┼─────────────────┘
                     ▼
            ┌──────────────────┐
            │  Grafana         │
            │  Dashboards      │
            │  & Alerts        │
            └──────────────────┘

        Orchestration: Kubernetes
        Infrastructure: Terraform + AWS
        CI/CD: GitHub Actions + ArgoCD
```

## Technology Stack

### Core Services
- **Backend API**: Python FastAPI
- **Database**: PostgreSQL
- **Message Queue**: Kafka/RabbitMQ
- **MQTT Broker**: Mosquitto
- **Cache**: Redis

### Infrastructure
- **Container Platform**: Docker
- **Orchestration**: Kubernetes
- **Infrastructure as Code**: Terraform
- **Configuration Management**: Ansible

### CI/CD & Deployment
- **Version Control**: Git/GitHub
- **CI/CD Pipeline**: GitHub Actions
- **GitOps**: ArgoCD
- **Image Registry**: Amazon ECR

### Monitoring & Observability
- **Metrics**: Prometheus
- **Logs**: Loki
- **Traces**: Jaeger
- **Visualization**: Grafana
- **Alerting**: AlertManager

### Cloud Platform
- **Provider**: AWS
- **Compute**: EC2 + EKS
- **Database**: RDS (PostgreSQL)
- **Caching**: ElastiCache
- **Message Queue**: SQS/SNS or self-hosted Kafka

## Directory Structure

```
capstone-project/
├── README.md (this file)
├── architecture/
│   ├── architecture-diagram.md
│   ├── deployment-strategy.md
│   └── scaling-strategy.md
├── backend/
│   ├── app/
│   │   ├── __init__.py
│   │   ├── main.py
│   │   ├── models.py
│   │   ├── schemas.py
│   │   ├── database.py
│   │   └── routers/
│   │       ├── devices.py
│   │       ├── metrics.py
│   │       └── health.py
│   ├── tests/
│   │   ├── test_api.py
│   │   └── conftest.py
│   ├── requirements.txt
│   ├── Dockerfile
│   └── docker-compose.yml
├── frontend/
│   ├── public/
│   ├── src/
│   └── Dockerfile
├── database/
│   ├── migrations/
│   │   └── 001_initial_schema.sql
│   ├── scripts/
│   │   ├── init.sql
│   │   └── seed.sql
│   └── backup/
├── kubernetes/
│   ├── base/
│   │   ├── namespace.yaml
│   │   ├── configmap.yaml
│   │   ├── secret.yaml
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   └── ingress.yaml
│   ├── overlays/
│   │   ├── dev/
│   │   ├── staging/
│   │   └── prod/
│   └── helm/
│       └── iot-platform/
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   ├── vpc.tf
│   ├── eks.tf
│   ├── rds.tf
│   ├── monitoring.tf
│   └── environments/
│       ├── dev/
│       ├── staging/
│       └── prod/
├── monitoring/
│   ├── prometheus/
│   │   └── prometheus.yaml
│   ├── grafana/
│   │   ├── dashboards/
│   │   └── datasources/
│   ├── loki/
│   │   └── loki-config.yaml
│   └── jaeger/
│       └── jaeger-config.yaml
├── ci-cd/
│   ├── .github/workflows/
│   │   ├── build.yml
│   │   ├── test.yml
│   │   ├── deploy-dev.yml
│   │   ├── deploy-staging.yml
│   │   └── deploy-prod.yml
│   ├── scripts/
│   │   └── deploy.sh
│   └── argocd/
│       ├── app.yaml
│       └── app-set.yaml
├── ansible/
│   ├── playbooks/
│   │   └── configure-nodes.yml
│   ├── roles/
│   │   └── base/
│   └── inventory/
├── docs/
│   ├── DEPLOYMENT.md
│   ├── SCALING.md
│   ├── MONITORING.md
│   ├── TROUBLESHOOTING.md
│   └── API.md
└── scripts/
    ├── setup.sh
    ├── deploy.sh
    ├── destroy.sh
    └── health-check.sh
```

## Quick Start

### Prerequisites
- Docker & Docker Compose
- Kubernetes cluster (minikube, kind, or AWS EKS)
- Terraform >= 1.0
- kubectl
- Helm
- AWS CLI (for cloud deployment)

### Local Development

```bash
# Clone repository
git clone <repository-url>
cd capstone-project

# Start services with Docker Compose
docker-compose up -d

# Initialize database
docker-compose exec postgres psql -U postgres -d iot_platform < database/scripts/init.sql

# View logs
docker-compose logs -f

# Stop services
docker-compose down
```

### Kubernetes Deployment

```bash
# Create namespace
kubectl create namespace iot-platform

# Apply configurations
kubectl apply -f kubernetes/base/namespace.yaml
kubectl apply -f kubernetes/base/configmap.yaml
kubectl apply -f kubernetes/base/secret.yaml
kubectl apply -f kubernetes/base/deployment.yaml
kubectl apply -f kubernetes/base/service.yaml

# Check deployment
kubectl get deployments -n iot-platform
kubectl get pods -n iot-platform
kubectl logs -n iot-platform deployment/api-backend

# Port forward to access API
kubectl port-forward -n iot-platform svc/api-backend 8000:8000
```

### Infrastructure Deployment (AWS)

```bash
# Navigate to terraform directory
cd terraform/environments/prod

# Initialize Terraform
terraform init

# Plan infrastructure
terraform plan -out=tfplan

# Apply infrastructure
terraform apply tfplan

# Get outputs
terraform output

# Store outputs
terraform output -json > outputs.json
```

### CI/CD Pipeline Setup

```bash
# Push to trigger GitHub Actions workflow
git push origin main

# View workflow runs
gh workflow list
gh workflow run build.yml

# Deploy with ArgoCD
argocd app create iot-platform --repo <git-repo> --path kubernetes/overlays/prod
```

## Key Features

### 1. Containerization
- Multi-stage Docker builds for optimized images
- Docker Compose for local development
- Container security scanning with Trivy
- Image optimization and best practices

### 2. Kubernetes Orchestration
- Stateless API deployments with rolling updates
- StatefulSet for databases
- ConfigMaps and Secrets for configuration
- RBAC and security policies
- Network policies for traffic control
- Persistent volumes for data storage
- Horizontal Pod Autoscaler (HPA) configuration

### 3. Infrastructure as Code
- Terraform modules for reusability
- Multi-environment support (dev, staging, prod)
- AWS VPC with public/private subnets
- EKS cluster configuration
- RDS database setup
- Load balancer configuration

### 4. CI/CD Pipeline
- GitHub Actions for build and test
- Automated Docker image building and pushing
- Multi-stage deployment pipeline
- Environment-specific configurations
- Automated testing and security scanning
- ArgoCD for GitOps-based deployment

### 5. Monitoring & Observability
- Prometheus for metrics collection
- Grafana dashboards for visualization
- Loki for centralized logging
- Jaeger for distributed tracing
- Custom alerts based on thresholds
- Health checks and readiness probes

### 6. Security
- RBAC configuration
- Network policies
- Secret management
- Image scanning
- SSL/TLS encryption
- Database encryption

## Development Workflow

### 1. Feature Development
```bash
git checkout -b feature/new-feature
# Make changes
git commit -m "feat: add new feature"
git push origin feature/new-feature
# Create PR and merge
```

### 2. Testing
```bash
# Run unit tests
pytest tests/

# Run integration tests
pytest tests/ -m integration

# Security scanning
trivy image <image-name>
```

### 3. Deployment
```bash
# Trigger CI/CD pipeline
git push origin feature/new-feature

# View workflow
gh workflow list

# Deploy to staging
# (automatic via GitHub Actions)

# Deploy to production
# (manual approval required)
```

## API Endpoints

### Health Check
- `GET /health` - Health status

### Devices
- `GET /api/v1/devices` - List devices
- `GET /api/v1/devices/{id}` - Get device details
- `POST /api/v1/devices` - Create device
- `PUT /api/v1/devices/{id}` - Update device
- `DELETE /api/v1/devices/{id}` - Delete device

### Metrics
- `GET /api/v1/metrics` - List metrics
- `GET /api/v1/metrics/{id}` - Get metric details
- `POST /api/v1/metrics` - Record metric
- `GET /api/v1/metrics/device/{device_id}` - Get device metrics

### Analytics
- `GET /api/v1/analytics/summary` - Get summary statistics
- `GET /api/v1/analytics/trends` - Get trends
- `GET /api/v1/analytics/alerts` - Get active alerts

## Database Schema

### Devices Table
```sql
CREATE TABLE devices (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(100) NOT NULL,
    location VARCHAR(255),
    status VARCHAR(50) DEFAULT 'active',
    last_seen TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

### Metrics Table
```sql
CREATE TABLE metrics (
    id SERIAL PRIMARY KEY,
    device_id INTEGER REFERENCES devices(id),
    metric_type VARCHAR(100) NOT NULL,
    value FLOAT NOT NULL,
    unit VARCHAR(50),
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_device_time (device_id, timestamp)
);
```

### Alerts Table
```sql
CREATE TABLE alerts (
    id SERIAL PRIMARY KEY,
    device_id INTEGER REFERENCES devices(id),
    alert_type VARCHAR(100) NOT NULL,
    severity VARCHAR(50),
    message TEXT,
    acknowledged BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

## Monitoring & Alerts

### Key Metrics
- API response time (p50, p95, p99)
- Database query latency
- Pod memory usage
- Pod CPU usage
- Network bandwidth

### Alert Rules
- Pod CrashLoopBackOff
- High error rate (>5%)
- Response time > 500ms
- Database connection pool exhausted
- Disk usage > 80%

## Scaling Strategy

### Horizontal Scaling
- HPA configured for API pods
- Min replicas: 2
- Max replicas: 10
- Target CPU: 70%
- Target memory: 80%

### Vertical Scaling
- Resource requests: CPU 100m, Memory 128Mi
- Resource limits: CPU 500m, Memory 512Mi

## Disaster Recovery

### Backup Strategy
- Daily automated database backups
- 30-day retention
- Cross-region replication

### RTO/RPO
- RTO: 1 hour
- RPO: 15 minutes

### Recovery Procedures
See [DISASTER_RECOVERY.md](docs/DISASTER_RECOVERY.md)

## Performance Optimization

### Database
- Connection pooling
- Query indexing
- Caching with Redis

### Application
- Request caching
- Gzip compression
- CDN for static assets

### Infrastructure
- Load balancing
- Auto-scaling
- Multi-AZ deployment

## Security Considerations

### Network Security
- Security groups (firewall rules)
- Network policies in Kubernetes
- VPC isolation
- Private subnets for databases

### Data Security
- Encryption at rest (database)
- Encryption in transit (TLS)
- Secret management (AWS Secrets Manager)
- Database backups encrypted

### Access Control
- RBAC for Kubernetes
- IAM roles for AWS services
- API authentication (JWT)
- Audit logging

## Cost Optimization

### Compute
- Right-sized instances
- Spot instances for dev/staging
- Autoscaling to match demand

### Storage
- Lifecycle policies for old data
- Database tiering
- Log rotation and archival

### Networking
- Optimized data transfer
- Reserved capacity

## Resources

- [API Documentation](docs/API.md)
- [Deployment Guide](docs/DEPLOYMENT.md)
- [Scaling Guide](docs/SCALING.md)
- [Monitoring Guide](docs/MONITORING.md)
- [Troubleshooting Guide](docs/TROUBLESHOOTING.md)
- [Architecture Details](architecture/architecture-diagram.md)

## Contributing

1. Create feature branch
2. Make changes
3. Run tests
4. Create PR
5. Get approval
6. Merge to main

## Support

For issues and questions:
1. Check [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
2. Review logs: `kubectl logs -n iot-platform <pod-name>`
3. Open GitHub issue
4. Contact DevOps team

## License

MIT License

---

**Project Status**: Production-Ready
**Last Updated**: 2025-05-19
**Version**: 1.0.0
