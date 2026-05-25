#!/bin/bash

# IoT Platform Deployment Script
# Deploys application to Kubernetes with health checks

set -e

# Configuration
NAMESPACE="${NAMESPACE:-iot-platform}"
DEPLOYMENT="${DEPLOYMENT:-api-backend}"
TIMEOUT="${TIMEOUT:-5m}"
IMAGE_TAG="${IMAGE_TAG:-latest}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $1"
}

check_kubectl() {
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed"
        exit 1
    fi

    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi

    log_info "Connected to cluster: $(kubectl config current-context)"
}

check_namespace() {
    if ! kubectl get namespace $NAMESPACE &> /dev/null; then
        log_info "Creating namespace: $NAMESPACE"
        kubectl create namespace $NAMESPACE
    fi
}

deploy_manifests() {
    log_info "Deploying manifests..."

    log_debug "Applying ConfigMaps..."
    kubectl apply -f kubernetes/base/configmap.yaml -n $NAMESPACE

    log_debug "Applying Secrets..."
    kubectl apply -f kubernetes/base/secret.yaml -n $NAMESPACE

    log_debug "Applying PVCs..."
    kubectl apply -f kubernetes/base/pvc.yaml -n $NAMESPACE

    log_debug "Applying RBAC..."
    kubectl apply -f kubernetes/base/rbac.yaml -n $NAMESPACE

    log_debug "Applying Services..."
    kubectl apply -f kubernetes/base/service.yaml -n $NAMESPACE

    log_debug "Applying Deployments..."
    kubectl apply -f kubernetes/base/deployment.yaml -n $NAMESPACE

    log_debug "Applying Network Policies..."
    kubectl apply -f kubernetes/base/network-policy.yaml -n $NAMESPACE

    log_debug "Applying Ingress..."
    kubectl apply -f kubernetes/base/ingress.yaml -n $NAMESPACE

    log_debug "Applying HPA..."
    kubectl apply -f kubernetes/base/hpa.yaml -n $NAMESPACE

    log_info "Manifests deployed successfully"
}

update_image() {
    local new_image="$1"

    if [ -z "$new_image" ]; then
        log_warn "No image specified, skipping image update"
        return
    fi

    log_info "Updating deployment image to: $new_image"

    kubectl set image deployment/$DEPLOYMENT \
        api=$new_image \
        -n $NAMESPACE \
        --record

    log_info "Image updated"
}

wait_for_rollout() {
    log_info "Waiting for rollout to complete (timeout: $TIMEOUT)..."

    if kubectl rollout status deployment/$DEPLOYMENT \
        -n $NAMESPACE \
        --timeout=$TIMEOUT; then
        log_info "Rollout completed successfully"
        return 0
    else
        log_error "Rollout failed"
        return 1
    fi
}

verify_deployment() {
    log_info "Verifying deployment..."

    log_debug "Checking pod status..."
    kubectl get pods -n $NAMESPACE -l app=$DEPLOYMENT

    log_debug "Checking deployment status..."
    kubectl get deployments -n $NAMESPACE

    log_debug "Checking service status..."
    kubectl get svc -n $NAMESPACE

    log_info "Deployment verified"
}

health_check() {
    log_info "Running health checks..."

    local pod=$(kubectl get pod -n $NAMESPACE -l app=$DEPLOYMENT -o jsonpath='{.items[0].metadata.name}')

    if [ -z "$pod" ]; then
        log_error "No pods found for deployment"
        return 1
    fi

    log_debug "Testing health endpoint on pod: $pod"

    # Port forward in background
    kubectl port-forward -n $NAMESPACE $pod:8000:8000 &
    local pf_pid=$!

    sleep 2

    # Test health endpoint
    if curl -s http://localhost:8000/health | grep -q "healthy"; then
        log_info "Health check passed"
        kill $pf_pid 2>/dev/null || true
        return 0
    else
        log_warn "Health check failed"
        kill $pf_pid 2>/dev/null || true
        return 1
    fi
}

show_status() {
    log_info "Deployment Status:"

    echo ""
    echo "Deployments:"
    kubectl get deployments -n $NAMESPACE

    echo ""
    echo "Pods:"
    kubectl get pods -n $NAMESPACE -o wide

    echo ""
    echo "Services:"
    kubectl get svc -n $NAMESPACE

    echo ""
    echo "Recent Events:"
    kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -10
}

rollback_deployment() {
    log_warn "Rolling back deployment..."

    if kubectl rollout undo deployment/$DEPLOYMENT -n $NAMESPACE; then
        log_info "Rollback successful"
        wait_for_rollout || return 1
    else
        log_error "Rollback failed"
        return 1
    fi
}

scale_deployment() {
    local replicas="$1"

    if [ -z "$replicas" ]; then
        log_error "Please specify number of replicas"
        return 1
    fi

    log_info "Scaling $DEPLOYMENT to $replicas replicas..."

    kubectl scale deployment $DEPLOYMENT \
        --replicas=$replicas \
        -n $NAMESPACE

    log_info "Scaled successfully"
}

main() {
    local command="${1:-deploy}"

    case $command in
        deploy)
            log_info "Starting deployment..."
            check_kubectl
            check_namespace
            deploy_manifests
            wait_for_rollout || { rollback_deployment; exit 1; }
            verify_deployment
            health_check || log_warn "Health check failed, but deployment succeeded"
            show_status
            log_info "Deployment completed successfully"
            ;;

        update)
            local image="$2"
            log_info "Updating deployment..."
            check_kubectl
            update_image "$image"
            wait_for_rollout || { rollback_deployment; exit 1; }
            verify_deployment
            health_check || log_warn "Health check failed"
            log_info "Update completed successfully"
            ;;

        rollback)
            log_info "Rolling back deployment..."
            check_kubectl
            rollback_deployment || exit 1
            show_status
            log_info "Rollback completed"
            ;;

        scale)
            local replicas="$2"
            log_info "Scaling deployment..."
            check_kubectl
            scale_deployment "$replicas" || exit 1
            show_status
            ;;

        status)
            check_kubectl
            show_status
            ;;

        health)
            check_kubectl
            health_check || exit 1
            ;;

        *)
            log_error "Unknown command: $command"
            echo "Usage: $0 {deploy|update <image>|rollback|scale <replicas>|status|health}"
            exit 1
            ;;
    esac
}

# Run main with all arguments
main "$@"
