#!/bin/bash

# IoT Platform Setup Script
# This script sets up the complete IoT monitoring platform

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_requirements() {
    log_info "Checking requirements..."

    local missing=0

    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed"
        missing=$((missing + 1))
    fi

    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose is not installed"
        missing=$((missing + 1))
    fi

    if ! command -v kubectl &> /dev/null; then
        log_warn "kubectl is not installed (required for Kubernetes deployment)"
    fi

    if ! command -v terraform &> /dev/null; then
        log_warn "Terraform is not installed (required for AWS deployment)"
    fi

    if [ $missing -gt 0 ]; then
        log_error "Missing required tools"
        exit 1
    fi

    log_info "All requirements met"
}

setup_docker_compose() {
    log_info "Setting up Docker Compose environment..."

    if [ ! -f .env ]; then
        log_info "Creating .env file..."
        cat > .env << EOF
DATABASE_URL=postgresql://postgres:postgres@postgres:5432/iot_platform
ENVIRONMENT=development
LOG_LEVEL=INFO
REDIS_URL=redis://redis:6379/0
MQTT_BROKER=mosquitto
MQTT_PORT=1883
EOF
        log_info ".env file created"
    fi

    log_info "Starting Docker Compose services..."
    docker-compose up -d

    log_info "Waiting for services to be ready..."
    sleep 10

    log_info "Initializing database..."
    docker-compose exec -T postgres psql -U postgres -d iot_platform < database/scripts/init.sql

    log_info "Docker Compose setup complete"
}

setup_kubernetes() {
    log_info "Setting up Kubernetes environment..."

    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed"
        return 1
    fi

    log_info "Checking cluster connectivity..."
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        return 1
    fi

    log_info "Creating namespace..."
    kubectl create namespace iot-platform --dry-run=client -o yaml | kubectl apply -f -

    log_info "Applying Kubernetes manifests..."
    kubectl apply -f kubernetes/base/

    log_info "Waiting for deployment to be ready..."
    kubectl rollout status deployment/api-backend -n iot-platform --timeout=5m

    log_info "Kubernetes setup complete"
}

setup_terraform() {
    log_info "Setting up Terraform environment..."

    if ! command -v terraform &> /dev/null; then
        log_error "Terraform is not installed"
        return 1
    fi

    cd terraform/environments/prod

    log_info "Initializing Terraform..."
    terraform init

    log_info "Validating configuration..."
    terraform validate

    log_info "Creating plan..."
    terraform plan -out=tfplan

    log_info "Terraform setup complete"
    log_warn "Review the plan and run 'terraform apply tfplan' to deploy"

    cd ../../..
}

test_api() {
    log_info "Testing API..."

    # Wait for API to be ready
    sleep 5

    local api_url="http://localhost:8000"

    if curl -s "$api_url/health" > /dev/null; then
        log_info "API health check passed"
        curl -s "$api_url/api/docs" > /dev/null && log_info "API documentation available at $api_url/api/docs"
    else
        log_warn "API health check failed"
    fi
}

cleanup() {
    log_info "Cleaning up..."
    docker-compose down -v
    log_info "Cleanup complete"
}

# Main execution
main() {
    log_info "Starting IoT Platform setup..."

    # Parse arguments
    local mode="${1:-local}"

    case $mode in
        local)
            log_info "Setting up for local development"
            check_requirements
            setup_docker_compose
            test_api
            log_info "Local setup complete"
            log_info "Access API at http://localhost:8000"
            log_info "Access Grafana at http://localhost:3000 (admin/admin)"
            ;;
        kubernetes)
            log_info "Setting up for Kubernetes"
            check_requirements
            setup_kubernetes
            log_info "Kubernetes setup complete"
            ;;
        terraform)
            log_info "Setting up Terraform for AWS"
            check_requirements
            setup_terraform
            ;;
        cleanup)
            cleanup
            ;;
        *)
            log_error "Unknown mode: $mode"
            echo "Usage: $0 {local|kubernetes|terraform|cleanup}"
            exit 1
            ;;
    esac
}

# Trap Ctrl+C
trap 'log_warn "Setup interrupted"; exit 130' INT

# Run main
main "$@"
