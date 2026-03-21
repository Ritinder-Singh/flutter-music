#!/usr/bin/env bash
# deploy-pixelpod.sh — Build, push, and deploy PixelPod containers
#
# Usage: ./scripts/deploy-pixelpod.sh [staging|production|all]
# Follows the same pattern as the ci-cd-rpi deploy.sh script.
#
# Requirements on the host:
#   - podman or docker
#   - podman-compose or docker-compose
#   - registry.lan:5000 running (from ci-cd-rpi stack)

set -euo pipefail

REGISTRY="${REGISTRY:-registry.lan:5000}"
IMAGE="pixelpod-server"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$(cd "${SCRIPT_DIR}/../server" && pwd)"
TARGET="${1:-all}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
GIT_SHA="$(git -C "${SCRIPT_DIR}/.." rev-parse --short HEAD 2>/dev/null || echo 'unknown')"

# Detect container runtime
if command -v podman &>/dev/null; then
    RUNTIME="podman"
    COMPOSE="podman-compose"
elif command -v docker &>/dev/null; then
    RUNTIME="docker"
    COMPOSE="docker-compose"
else
    echo "ERROR: Neither podman nor docker found on PATH" >&2
    exit 1
fi

log() { echo "[$(date '+%H:%M:%S')] $*"; }

build_image() {
    local tag="$1"
    log "Building image: ${REGISTRY}/${IMAGE}:${tag}"
    "${RUNTIME}" build \
        -t "${REGISTRY}/${IMAGE}:${tag}" \
        -t "${REGISTRY}/${IMAGE}:${TIMESTAMP}" \
        "${SERVER_DIR}"
}

push_image() {
    local tag="$1"
    log "Pushing ${REGISTRY}/${IMAGE}:${tag}"
    "${RUNTIME}" push "${REGISTRY}/${IMAGE}:${tag}"
}

health_check() {
    local port="$1"
    local label="$2"
    log "Health-checking ${label} at port ${port}..."
    for i in $(seq 1 12); do
        if curl -sf "http://localhost:${port}/dashboard" > /dev/null 2>&1; then
            log "${label} is healthy ✓"
            return 0
        fi
        sleep 5
    done
    log "ERROR: ${label} did not become healthy within 60s" >&2
    return 1
}

deploy_staging() {
    log "=== Deploying STAGING ==="
    build_image "staging"
    push_image "staging"
    cd "${SERVER_DIR}"
    "${COMPOSE}" -f docker-compose.staging.yml pull
    "${COMPOSE}" -f docker-compose.staging.yml up -d --remove-orphans
    health_check 8010 "staging"
}

deploy_production() {
    log "=== Deploying PRODUCTION ==="
    # Tag the current staging image as latest for production
    "${RUNTIME}" tag "${REGISTRY}/${IMAGE}:${GIT_SHA}" "${REGISTRY}/${IMAGE}:latest" 2>/dev/null || \
        build_image "latest"
    push_image "latest"
    cd "${SERVER_DIR}"
    "${COMPOSE}" pull
    "${COMPOSE}" up -d --remove-orphans
    health_check 8000 "production"
}

case "${TARGET}" in
    staging)    deploy_staging ;;
    production) deploy_production ;;
    all)        deploy_staging && deploy_production ;;
    *)
        echo "Usage: $0 [staging|production|all]" >&2
        exit 1
        ;;
esac

log "Done."
