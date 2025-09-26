#!/bin/bash

# AI Agents Platform - Stop Script
# This script stops all services in the AI agents platform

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
}

# Function to stop services gracefully
stop_services() {
    print_status "Stopping AI Agents Platform services..."
    $DOCKER_COMPOSE_CMD down
    print_success "All services stopped"
}

# Function to stop services and remove volumes
stop_and_clean() {
    print_warning "Stopping services and removing volumes..."
    print_warning "This will DELETE ALL DATA including databases, uploaded files, and configurations!"

    read -p "Are you sure you want to continue? (yes/no): " confirm
    if [ "$confirm" = "yes" ]; then
        $DOCKER_COMPOSE_CMD down -v
        docker system prune -f --volumes
        print_success "Services stopped and volumes removed"
    else
        print_status "Operation cancelled"
    fi
}

# Function to force stop all containers
force_stop() {
    print_warning "Force stopping all containers..."

    # Get all container IDs for this project
    containers=$($DOCKER_COMPOSE_CMD ps -q 2>/dev/null || true)

    if [ -n "$containers" ]; then
        echo "$containers" | xargs docker kill 2>/dev/null || true
        echo "$containers" | xargs docker rm -f 2>/dev/null || true
        print_success "All containers force stopped"
    else
        print_status "No containers to stop"
    fi
}

# Function to show what will be stopped
show_status() {
    print_status "Current service status:"
    $DOCKER_COMPOSE_CMD ps 2>/dev/null || print_warning "No services currently running"
}

# Function to stop specific service
stop_service() {
    local service=$1
    if [ -z "$service" ]; then
        print_error "No service specified"
        exit 1
    fi

    print_status "Stopping service: $service"
    $DOCKER_COMPOSE_CMD stop "$service"
    print_success "Service $service stopped"
}

# Function to restart specific service
restart_service() {
    local service=$1
    if [ -z "$service" ]; then
        print_error "No service specified"
        exit 1
    fi

    print_status "Restarting service: $service"
    $DOCKER_COMPOSE_CMD restart "$service"
    print_success "Service $service restarted"
}

# Main execution
main() {
    echo "🛑 AI Agents Platform Stop Script"
    echo "================================="
    echo ""

    check_docker_compose

    # Handle command line arguments
    case "${1:-stop}" in
        "stop")
            show_status
            stop_services
            ;;
        "clean")
            show_status
            stop_and_clean
            ;;
        "force")
            force_stop
            ;;
        "status")
            show_status
            ;;
        "service")
            if [ -z "$2" ]; then
                print_error "Please specify a service name"
                echo "Available services: postgres, redis, litellm, flowise, unstructured, minio, n8n, grafana, nginx, promptfoo"
                exit 1
            fi
            stop_service "$2"
            ;;
        "restart")
            if [ -z "$2" ]; then
                print_error "Please specify a service name"
                echo "Available services: postgres, redis, litellm, flowise, unstructured, minio, n8n, grafana, nginx, promptfoo"
                exit 1
            fi
            restart_service "$2"
            ;;
        *)
            echo "Usage: $0 [stop|clean|force|status|service <name>|restart <name>]"
            echo ""
            echo "Commands:"
            echo "  stop             - Stop all services gracefully (default)"
            echo "  clean            - Stop services and remove volumes (DESTRUCTIVE)"
            echo "  force            - Force stop all containers"
            echo "  status           - Show current service status"
            echo "  service <name>   - Stop specific service"
            echo "  restart <name>   - Restart specific service"
            echo ""
            echo "Available services:"
            echo "  postgres, redis, litellm, flowise, unstructured"
            echo "  minio, n8n, grafana, nginx, promptfoo"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"