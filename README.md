# IoT Monitoring Platform

A production-oriented IoT monitoring platform demonstrating end-to-end DevOps practices.

## Project Overview

This project demonstrates a complete DevOps workflow for a real-world IoT monitoring platform that collects, processes, and visualizes data from IoT devices using modern cloud-native technologies.

The platform combines containerization, orchestration, infrastructure as code, CI/CD, messaging, observability, and automated deployment into a single reference project.

## Architecture

The platform is organized around the following major components:

- **FastAPI backend** — REST API and application services
- **MQTT / Mosquitto** — IoT device messaging
- **PostgreSQL** — relational data storage
- **Redis** — caching and supporting application workloads
- **Docker & Docker Compose** — local/containerized deployment
- **Kubernetes** — container orchestration and application deployment
- **Terraform** — AWS infrastructure provisioning
- **GitHub Actions** — CI/CD automation
- **Prometheus & Grafana** — metrics and dashboards
- **Loki & Jaeger** — logging and distributed tracing components

## DevOps Workflow

The repository demonstrates an end-to-end workflow:

1. Application source code is maintained in Git.
2. Automated checks and tests run through GitHub Actions.
3. The backend is containerized with Docker.
4. Container images can be published to GitHub Container Registry.
5. AWS infrastructure is defined using Terraform.
6. Kubernetes manifests define application workloads and supporting services.
7. Monitoring and observability components provide visibility into the platform.

## Infrastructure

The Terraform configuration is designed around AWS cloud infrastructure and includes components such as:

- VPC and networking
- Amazon EKS
- Amazon RDS
- Amazon ElastiCache for Redis
- Security groups
- CloudWatch logging

The infrastructure configuration is intended as a reusable DevOps reference implementation; successful production deployment depends on the required AWS account configuration, credentials, GitHub secrets, and environment-specific settings.

## CI/CD

GitHub Actions workflows are included for:

- Building Docker images
- Publishing images to GitHub Container Registry
- Running Python quality checks
- Running automated tests
- Generating test coverage
- Container vulnerability scanning
- Deployment automation

Deployment workflows are provided as automation examples and require environment-specific configuration before they can be used for an actual production deployment.

## Observability

The project includes an observability stack built around:

- **Prometheus** for metrics collection
- **Grafana** for visualization
- **Loki** for log aggregation
- **Jaeger** for distributed tracing

These components demonstrate how application and infrastructure visibility can be incorporated into a cloud-native IoT platform.

## Repository Structure

```text
.
├── .github/              # GitHub Actions workflows
├── backend/              # FastAPI application
├── database/             # Database scripts
├── kubernetes/           # Kubernetes manifests
├── monitoring/           # Monitoring and observability configuration
├── mosquitto/             # MQTT broker configuration
├── scripts/              # Supporting automation scripts
├── terraform/            # AWS infrastructure as code
├── docker-compose.yml    # Local/containerized platform setup
├── DEPLOYMENT.md         # Deployment documentation
└── README.md             # Project documentation
```

## Technology Stack

| Area | Technologies |
|---|---|
| Application | Python, FastAPI |
| Messaging | MQTT, Mosquitto |
| Database | PostgreSQL |
| Cache | Redis |
| Containers | Docker, Docker Compose |
| Orchestration | Kubernetes |
| Cloud | AWS |
| Infrastructure as Code | Terraform |
| CI/CD | GitHub Actions |
| Monitoring | Prometheus, Grafana |
| Logging | Loki |
| Tracing | Jaeger |

## Project Status

This is a portfolio and learning project focused on demonstrating practical DevOps and cloud-native engineering concepts through an IoT use case.

The repository contains working application, containerization, infrastructure, Kubernetes, CI/CD, and observability configurations. Cloud deployment workflows should be treated as environment-dependent automation rather than evidence of a currently running production service.

## Learning Goals

This project was built to practice and demonstrate:

- Cloud infrastructure provisioning with Terraform
- Docker-based application delivery
- Kubernetes deployment and operations
- CI/CD pipeline automation
- Infrastructure and application observability
- Secure and repeatable deployment practices
- Integration of multiple cloud-native technologies in an end-to-end system

## License

This project does not currently specify a license.