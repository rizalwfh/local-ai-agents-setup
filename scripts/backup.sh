#!/bin/bash

# AI Agents Platform - Backup Script
# This script creates backups of all important data

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
BACKUP_DIR="./backups"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="ai-agents-backup-$DATE"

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
        print_error "Docker Compose is not available."
        exit 1
    fi
}

# Function to create backup directory
create_backup_dir() {
    mkdir -p "$BACKUP_DIR/$BACKUP_NAME"
    print_success "Backup directory created: $BACKUP_DIR/$BACKUP_NAME"
}

# Function to backup PostgreSQL database
backup_postgres() {
    print_status "Backing up PostgreSQL database..."

    # Check if postgres container is running
    if ! docker ps | grep -q ai-agents-postgres; then
        print_error "PostgreSQL container is not running"
        return 1
    fi

    # Create database dump
    docker exec ai-agents-postgres pg_dump -U ai_user -d ai_agents > "$BACKUP_DIR/$BACKUP_NAME/postgres_dump.sql"

    # Also backup the data directory
    docker exec ai-agents-postgres tar czf - -C /var/lib/postgresql/data . > "$BACKUP_DIR/$BACKUP_NAME/postgres_data.tar.gz"

    print_success "PostgreSQL backup completed"
}

# Function to backup Redis data
backup_redis() {
    print_status "Backing up Redis data..."

    # Check if redis container is running
    if ! docker ps | grep -q ai-agents-redis; then
        print_error "Redis container is not running"
        return 1
    fi

    # Force Redis to save current state
    docker exec ai-agents-redis redis-cli -a ai_redis_password_2024 BGSAVE

    # Wait for background save to complete
    sleep 5

    # Copy Redis data files
    docker cp ai-agents-redis:/data "$BACKUP_DIR/$BACKUP_NAME/redis_data"

    print_success "Redis backup completed"
}

# Function to backup Flowise data
backup_flowise() {
    print_status "Backing up Flowise data..."

    if docker ps | grep -q ai-agents-flowise; then
        docker cp ai-agents-flowise:/root/.flowise "$BACKUP_DIR/$BACKUP_NAME/flowise_data"
        print_success "Flowise backup completed"
    else
        print_warning "Flowise container not running, skipping backup"
    fi
}

# Function to backup n8n data
backup_n8n() {
    print_status "Backing up n8n data..."

    if docker ps | grep -q ai-agents-n8n; then
        docker cp ai-agents-n8n:/home/node/.n8n "$BACKUP_DIR/$BACKUP_NAME/n8n_data"
        print_success "n8n backup completed"
    else
        print_warning "n8n container not running, skipping backup"
    fi
}

# Function to backup Grafana data
backup_grafana() {
    print_status "Backing up Grafana data..."

    if docker ps | grep -q ai-agents-grafana; then
        docker cp ai-agents-grafana:/var/lib/grafana "$BACKUP_DIR/$BACKUP_NAME/grafana_data"
        print_success "Grafana backup completed"
    else
        print_warning "Grafana container not running, skipping backup"
    fi
}

# Function to backup MinIO data
backup_minio() {
    print_status "Backing up MinIO data..."

    if docker ps | grep -q ai-agents-minio; then
        docker cp ai-agents-minio:/data "$BACKUP_DIR/$BACKUP_NAME/minio_data"
        print_success "MinIO backup completed"
    else
        print_warning "MinIO container not running, skipping backup"
    fi
}

# Function to backup configuration files
backup_configs() {
    print_status "Backing up configuration files..."

    cp -r configs "$BACKUP_DIR/$BACKUP_NAME/"
    cp .env "$BACKUP_DIR/$BACKUP_NAME/" 2>/dev/null || print_warning ".env file not found"
    cp docker-compose.yml "$BACKUP_DIR/$BACKUP_NAME/"

    print_success "Configuration backup completed"
}

# Function to create archive
create_archive() {
    print_status "Creating backup archive..."

    cd "$BACKUP_DIR"
    tar czf "$BACKUP_NAME.tar.gz" "$BACKUP_NAME"
    rm -rf "$BACKUP_NAME"

    print_success "Backup archive created: $BACKUP_DIR/$BACKUP_NAME.tar.gz"
}

# Function to list existing backups
list_backups() {
    print_status "Existing backups:"
    if [ -d "$BACKUP_DIR" ] && [ "$(ls -A $BACKUP_DIR)" ]; then
        ls -la "$BACKUP_DIR"/*.tar.gz 2>/dev/null || print_warning "No backup archives found"
    else
        print_warning "No backups found"
    fi
}

# Function to restore from backup
restore_backup() {
    local backup_file=$1

    if [ -z "$backup_file" ]; then
        print_error "Please specify backup file to restore"
        list_backups
        exit 1
    fi

    if [ ! -f "$backup_file" ]; then
        print_error "Backup file not found: $backup_file"
        exit 1
    fi

    print_warning "This will OVERWRITE current data. Are you sure?"
    read -p "Type 'yes' to continue: " confirm

    if [ "$confirm" != "yes" ]; then
        print_status "Restore cancelled"
        exit 0
    fi

    print_status "Stopping services..."
    $DOCKER_COMPOSE_CMD down

    print_status "Extracting backup..."
    cd "$BACKUP_DIR"
    tar xzf "$(basename "$backup_file")"
    restore_dir=$(basename "$backup_file" .tar.gz)

    # Restore PostgreSQL
    if [ -f "$restore_dir/postgres_dump.sql" ]; then
        print_status "Starting PostgreSQL for restore..."
        $DOCKER_COMPOSE_CMD up -d postgres
        sleep 10

        print_status "Restoring PostgreSQL database..."
        docker exec -i ai-agents-postgres psql -U ai_user -d ai_agents < "$restore_dir/postgres_dump.sql"
        print_success "PostgreSQL restored"
    fi

    # Restore other services data
    $DOCKER_COMPOSE_CMD up -d

    print_success "Restore completed"
    rm -rf "$restore_dir"
}

# Function to cleanup old backups
cleanup_backups() {
    local keep_days=${1:-30}

    print_status "Cleaning up backups older than $keep_days days..."

    if [ -d "$BACKUP_DIR" ]; then
        find "$BACKUP_DIR" -name "*.tar.gz" -mtime +$keep_days -delete
        print_success "Cleanup completed"
    else
        print_warning "Backup directory not found"
    fi
}

# Main execution
main() {
    echo "💾 AI Agents Platform Backup Script"
    echo "==================================="
    echo ""

    check_docker_compose

    case "${1:-backup}" in
        "backup")
            create_backup_dir
            backup_postgres
            backup_redis
            backup_flowise
            backup_n8n
            backup_grafana
            backup_minio
            backup_configs
            create_archive
            print_success "Full backup completed: $BACKUP_DIR/$BACKUP_NAME.tar.gz"
            ;;
        "list")
            list_backups
            ;;
        "restore")
            restore_backup "$2"
            ;;
        "cleanup")
            cleanup_backups "$2"
            ;;
        *)
            echo "Usage: $0 [backup|list|restore <file>|cleanup <days>]"
            echo ""
            echo "Commands:"
            echo "  backup           - Create full backup (default)"
            echo "  list             - List existing backups"
            echo "  restore <file>   - Restore from backup file"
            echo "  cleanup <days>   - Remove backups older than N days (default: 30)"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"