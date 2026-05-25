#!/bin/bash

# IoT Platform Health Check Script
# Monitors health of all platform components

set -e

# Configuration
NAMESPACE="${NAMESPACE:-iot-platform}"
CHECK_INTERVAL="${CHECK_INTERVAL:-30}"
MAX_RETRIES="${MAX_RETRIES:-3}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') $1"
}

log_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $(date '+%Y-%m-%d %H:%M:%S') $1"
}

check_kubernetes_cluster() {
    log_debug "Checking Kubernetes cluster..."

    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        return 1
    fi

    log_debug "Cluster is healthy"
    return 0
}

check_namespace() {
    log_debug "Checking namespace: $NAMESPACE..."

    if ! kubectl get namespace $NAMESPACE &> /dev/null; then
        log_error "Namespace $NAMESPACE does not exist"
        return 1
    fi

    log_debug "Namespace is healthy"
    return 0
}

check_pod_health() {
    local pod_name="$1"
    local retries=0

    while [ $retries -lt $MAX_RETRIES ]; do
        local pod_status=$(kubectl get pod $pod_name -n $NAMESPACE -o jsonpath='{.status.phase}' 2>/dev/null)

        if [ "$pod_status" == "Running" ]; then
            log_debug "Pod $pod_name is Running"
            return 0
        elif [ "$pod_status" == "Pending" ]; then
            log_warn "Pod $pod_name is Pending"
            retries=$((retries + 1))
            sleep 5
        else
            log_error "Pod $pod_name is in state: $pod_status"
            return 1
        fi
    done

    log_error "Pod $pod_name failed to reach Running state"
    return 1
}

check_deployment_health() {
    local deployment="$1"

    log_debug "Checking deployment: $deployment..."

    local desired=$(kubectl get deployment $deployment -n $NAMESPACE -o jsonpath='{.spec.replicas}')
    local ready=$(kubectl get deployment $deployment -n $NAMESPACE -o jsonpath='{.status.readyReplicas}')

    if [ "$desired" == "$ready" ] && [ -n "$ready" ]; then
        log_info "Deployment $deployment is healthy ($ready/$desired replicas)"
        return 0
    else
        log_warn "Deployment $deployment has $ready/$desired replicas ready"
        return 1
    fi
}

check_service_health() {
    local service="$1"

    log_debug "Checking service: $service..."

    local endpoints=$(kubectl get endpoints $service -n $NAMESPACE -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null)

    if [ -n "$endpoints" ]; then
        log_info "Service $service has endpoints: $endpoints"
        return 0
    else
        log_warn "Service $service has no endpoints"
        return 1
    fi
}

check_api_health() {
    log_debug "Checking API health endpoint..."

    local pod=$(kubectl get pod -n $NAMESPACE -l app=api-backend -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

    if [ -z "$pod" ]; then
        log_error "No API pod found"
        return 1
    fi

    # Port forward in background
    kubectl port-forward -n $NAMESPACE $pod:8000:8000 &> /dev/null &
    local pf_pid=$!

    sleep 2

    if curl -s -m 5 http://localhost:8000/health | grep -q "healthy"; then
        log_info "API health check passed"
        kill $pf_pid 2>/dev/null || true
        return 0
    else
        log_error "API health check failed"
        kill $pf_pid 2>/dev/null || true
        return 1
    fi
}

check_database_connection() {
    log_debug "Checking database connection..."

    local pod=$(kubectl get pod -n $NAMESPACE -l app=postgresql -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

    if [ -z "$pod" ]; then
        log_warn "No PostgreSQL pod found"
        return 1
    fi

    if kubectl exec -n $NAMESPACE $pod -- pg_isready -U postgres &> /dev/null; then
        log_info "Database connection is healthy"
        return 0
    else
        log_error "Database connection check failed"
        return 1
    fi
}

check_redis_connection() {
    log_debug "Checking Redis connection..."

    local pod=$(kubectl get pod -n $NAMESPACE -l app=redis -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

    if [ -z "$pod" ]; then
        log_warn "No Redis pod found"
        return 1
    fi

    if kubectl exec -n $NAMESPACE $pod -- redis-cli ping &> /dev/null | grep -q PONG; then
        log_info "Redis connection is healthy"
        return 0
    else
        log_error "Redis connection check failed"
        return 1
    fi
}

check_certificate_expiration() {
    log_debug "Checking certificate expiration..."

    local cert=$(kubectl get secret api-tls-cert -n $NAMESPACE -o jsonpath='{.data.tls\.crt}' 2>/dev/null)

    if [ -z "$cert" ]; then
        log_warn "TLS certificate not found"
        return 0
    fi

    local expiry_date=$(echo "$cert" | base64 -d | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    local expiry_epoch=$(date -d "$expiry_date" +%s 2>/dev/null || echo 0)
    local current_epoch=$(date +%s)
    local days_left=$(( ($expiry_epoch - $current_epoch) / 86400 ))

    if [ $days_left -lt 0 ]; then
        log_error "Certificate has expired ($days_left days ago)"
        return 1
    elif [ $days_left -lt 30 ]; then
        log_warn "Certificate expires in $days_left days"
        return 0
    else
        log_info "Certificate is valid for $days_left more days"
        return 0
    fi
}

check_pod_memory_usage() {
    log_debug "Checking pod memory usage..."

    local pods=$(kubectl get pods -n $NAMESPACE -o jsonpath='{.items[*].metadata.name}')

    for pod in $pods; do
        local limits=$(kubectl get pod $pod -n $NAMESPACE -o jsonpath='{.spec.containers[*].resources.limits.memory}' 2>/dev/null)
        local requests=$(kubectl get pod $pod -n $NAMESPACE -o jsonpath='{.spec.containers[*].resources.requests.memory}' 2>/dev/null)

        if [ -z "$limits" ] || [ -z "$requests" ]; then
            log_warn "Pod $pod does not have memory requests/limits"
        fi
    done

    return 0
}

generate_report() {
    log_info "====== Health Check Report ======"
    log_info "Timestamp: $(date)"
    log_info "Namespace: $NAMESPACE"
    log_info "Check Interval: ${CHECK_INTERVAL}s"
    log_info ""

    log_info "Deployments:"
    kubectl get deployments -n $NAMESPACE

    log_info ""
    log_info "Pods:"
    kubectl get pods -n $NAMESPACE -o wide

    log_info ""
    log_info "Services:"
    kubectl get svc -n $NAMESPACE

    log_info ""
    log_info "Recent Events:"
    kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -10

    log_info "====== End Report ======"
}

continuous_health_check() {
    log_info "Starting continuous health checks (interval: ${CHECK_INTERVAL}s)"

    while true; do
        log_info "Running health checks..."

        local failed=0

        check_kubernetes_cluster || failed=$((failed + 1))
        check_namespace || failed=$((failed + 1))
        check_deployment_health "api-backend" || failed=$((failed + 1))
        check_service_health "api-backend" || failed=$((failed + 1))
        check_api_health || failed=$((failed + 1))
        check_database_connection || failed=$((failed + 1))
        check_redis_connection || failed=$((failed + 1))
        check_pod_memory_usage || failed=$((failed + 1))

        if [ $failed -eq 0 ]; then
            log_info "All health checks passed"
        else
            log_warn "$failed health checks failed"
        fi

        log_debug "Next check in ${CHECK_INTERVAL}s..."
        sleep $CHECK_INTERVAL
    done
}

main() {
    local mode="${1:-once}"

    case $mode in
        once)
            log_info "Running health check (once)..."
            check_kubernetes_cluster || exit 1
            check_namespace || exit 1
            check_deployment_health "api-backend" || exit 1
            check_service_health "api-backend" || exit 1
            check_api_health || exit 1
            check_database_connection || exit 1
            check_redis_connection || exit 1
            check_certificate_expiration || exit 1
            generate_report
            log_info "Health check completed"
            ;;

        continuous)
            continuous_health_check
            ;;

        report)
            check_kubernetes_cluster || exit 1
            check_namespace || exit 1
            generate_report
            ;;

        *)
            log_error "Unknown mode: $mode"
            echo "Usage: $0 {once|continuous|report}"
            exit 1
            ;;
    esac
}

# Trap signals
trap 'log_info "Health check interrupted"; exit 0' INT TERM

# Run main
main "$@"
