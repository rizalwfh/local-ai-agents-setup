#!/bin/bash

# AI Agents Platform - Startup Script
# This script starts the entire AI agents platform

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if Docker is running
check_docker() {
    if ! docker info > /dev/null 2>&1; then
        print_error "Docker is not running. Please start Docker and try again."
        exit 1
    fi
    print_success "Docker is running"
}

# Function to check if docker-compose is available
check_docker_compose() {
    if command -v docker-compose > /dev/null 2>&1; then
        DOCKER_COMPOSE_CMD="docker-compose"
    elif docker compose version > /dev/null 2>&1; then
        DOCKER_COMPOSE_CMD="docker compose"
    else
        print_error "Docker Compose is not available. Please install Docker Compose and try again."
        exit 1
    fi
    print_success "Docker Compose is available: $DOCKER_COMPOSE_CMD"
}

# Function to create necessary directories
create_directories() {
    print_status "Creating necessary directories..."
    mkdir -p data/postgres data/redis data/minio data/grafana logs
    print_success "Directories created"
}

# Function to check environment file
check_env_file() {
    if [ ! -f .env ]; then
        print_warning ".env file not found. Creating from template..."
        cp .env.example .env
        print_warning "Please edit .env file with your specific configuration before running again."
        exit 1
    fi
    print_success ".env file exists"
}

# Function to pull latest images
pull_images() {
    print_status "Pulling latest Docker images..."
    $DOCKER_COMPOSE_CMD pull
    print_success "Images pulled successfully"
}

# Function to start services in the correct order
start_services() {
    print_status "Starting AI Agents Platform..."

    # Start core infrastructure first
    print_status "Starting core infrastructure (PostgreSQL, Redis)..."
    $DOCKER_COMPOSE_CMD up -d postgres redis

    # Wait for database to be ready
    print_status "Waiting for PostgreSQL to be ready..."
    sleep 10

    # Start application services
    print_status "Starting application services..."
    $DOCKER_COMPOSE_CMD up -d litellm flowise unstructured minio n8n

    # Wait for applications to start
    print_status "Waiting for application services to be ready..."
    sleep 15

    # Start monitoring and proxy
    print_status "Starting monitoring and proxy services..."
    $DOCKER_COMPOSE_CMD up -d grafana nginx

    # Start background services
    print_status "Starting background services..."
    $DOCKER_COMPOSE_CMD up -d promptfoo

    print_success "All services started successfully!"
}

# Function to show service status
show_status() {
    print_status "Checking service status..."
    $DOCKER_COMPOSE_CMD ps
}

# Function to show access URLs
show_urls() {
    echo ""
    print_success "AI Agents Platform is ready!"
    echo ""
    echo "🌐 Access URLs:"
    echo "  ┌─ Main Dashboard: http://localhost:80"
    echo "  ├─ LiteLLM Gateway: http://localhost:4000"
    echo "  ├─ Flowise (AI Agents): http://localhost:3000"
    echo "  ├─ Unstructured API: http://localhost:8000"
    echo "  ├─ n8n (Workflows): http://localhost:5678"
    echo "  ├─ Grafana (Monitoring): http://localhost:3001"
    echo "  ├─ MinIO Console: http://localhost:9001"
    echo "  └─ MinIO API: http://localhost:9000"
    echo ""
    echo "📊 Default Credentials:"
    echo "  ┌─ n8n: admin / admin123"
    echo "  ├─ Grafana: admin / admin123"
    echo "  ├─ MinIO: minioadmin / minioadmin123"
    echo "  └─ LiteLLM Master Key: sk-litellm-master-key-2024"
    echo ""
    echo "📚 Next Steps:"
    echo "  1. Configure models in LiteLLM dashboard at http://localhost:4000"
    echo "  2. Test LLM connectivity via LiteLLM gateway"
    echo "  3. Build your first AI agent in Flowise"
    echo "  4. Set up monitoring in Grafana"
    echo ""
}

# Function to check service health
check_health() {
    print_status "Checking service health..."

    # Check postgres
    if docker exec ai-agents-postgres pg_isready -U ai_user -d ai_agents >/dev/null 2>&1; then
        print_success "postgres is healthy"
    else
        print_warning "postgres may not be ready yet"
    fi

    # Check redis
    if docker exec ai-agents-redis redis-cli ping >/dev/null 2>&1; then
        print_success "redis is healthy"
    else
        print_warning "redis may not be ready yet"
    fi

    # Check litellm
    if docker exec ai-agents-litellm wget --spider --quiet http://localhost:4000/health/liveliness 2>/dev/null; then
        print_success "litellm is healthy"
    else
        print_warning "litellm may not be ready yet"
    fi

    # Check flowise
    if docker exec ai-agents-flowise curl -f http://localhost:3000/api/v1/ping >/dev/null 2>&1; then
        print_success "flowise is healthy"
    else
        print_warning "flowise may not be ready yet"
    fi

    # Check unstructured
    if docker exec ai-agents-unstructured curl -f http://localhost:8000/healthcheck >/dev/null 2>&1; then
        print_success "unstructured is healthy"
    else
        print_warning "unstructured may not be ready yet"
    fi

    # Check n8n
    if docker exec ai-agents-n8n curl -f http://localhost:5678/healthz >/dev/null 2>&1; then
        print_success "n8n is healthy"
    else
        print_warning "n8n may not be ready yet"
    fi

    # Check grafana
    if docker exec ai-agents-grafana curl --fail --silent http://localhost:3000/api/health >/dev/null 2>&1; then
        print_success "grafana is healthy"
    else
        print_warning "grafana may not be ready yet"
    fi

    # Check minio
    if docker exec ai-agents-minio curl -f http://localhost:9000/minio/health/live >/dev/null 2>&1; then
        print_success "minio is healthy"
    else
        print_warning "minio may not be ready yet"
    fi

    # Check nginx
    if docker exec ai-agents-nginx wget --spider --quiet http://localhost:80/ 2>/dev/null; then
        print_success "nginx is healthy"
    else
        print_warning "nginx may not be ready yet"
    fi
}

# Main execution
main() {
    echo "🚀 AI Agents Platform Startup Script"
    echo "===================================="
    echo ""

    # Pre-flight checks
    check_docker
    check_docker_compose
    check_env_file
    create_directories

    # Handle command line arguments
    case "${1:-start}" in
        "pull")
            pull_images
            ;;
        "start")
            pull_images
            start_services
            sleep 10
            check_health
            show_urls
            ;;
        "quick")
            start_services
            sleep 5
            show_urls
            ;;
        "status")
            show_status
            check_health
            ;;
        "health")
            check_health
            ;;
        *)
            echo "Usage: $0 [pull|start|quick|status|health]"
            echo ""
            echo "Commands:"
            echo "  pull   - Pull latest Docker images"
            echo "  start  - Full startup with image pull (default)"
            echo "  quick  - Quick start without pulling images"
            echo "  status - Show service status"
            echo "  health - Check service health"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"