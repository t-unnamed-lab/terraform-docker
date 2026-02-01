#!/bin/bash
# =============================================================================
# INFRASTRUCTURE MIGRATION SCRIPT
# =============================================================================
# 
# Este script migra da arquitetura atual (single environment) para
# a nova arquitetura em camadas (SHARED/USER com segmentos).
#
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_header() { echo -e "\n${PURPLE}=== $1 ===${NC}"; }

usage() {
    cat << EOF
Usage: $0 [COMMAND]

COMMANDS:
    backup              Backup current infrastructure
    migrate             Migrate to layered architecture
    rollback            Rollback to previous architecture
    status              Show migration status

MIGRATION PROCESS:
    1. Backup current infrastructure configuration
    2. Create new layered directory structure
    3. Generate Docker Swarm initialization
    4. Deploy shared infrastructure layer
    5. Migrate user infrastructure to new format
    6. Cleanup old infrastructure

EOF
}

backup_current() {
    print_header "Backing Up Current Infrastructure"
    
    local backup_dir="$PROJECT_DIR/backup/$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$backup_dir"
    
    print_status "Creating backup in: $backup_dir"
    
    # Backup terraform state
    if [[ -d "$PROJECT_DIR/environments/dev/.terraform" ]]; then
        cp -r "$PROJECT_DIR/environments/dev/.terraform" "$backup_dir/"
        print_status "✓ Terraform state backed up"
    fi
    
    # Backup current containers (export configurations)
    if docker ps --filter 'name=dev-' --format '{{.Names}}' | head -1 > /dev/null; then
        docker ps --filter 'name=dev-' --format '{{.Names}}' > "$backup_dir/containers.list"
        print_status "✓ Container list backed up"
    fi
    
    # Backup current networks
    docker network ls --filter "name=dev-" --format '{{.Name}}' > "$backup_dir/networks.list" 2>/dev/null || true
    
    # Backup current volumes
    docker volume ls --filter "name=dev-" --format '{{.Name}}' > "$backup_dir/volumes.list" 2>/dev/null || true
    
    # Backup configuration files
    cp "$PROJECT_DIR/terraform.tfvars.example" "$backup_dir/" 2>/dev/null || true
    cp -r "$PROJECT_DIR/environments" "$backup_dir/" 2>/dev/null || true
    cp -r "$PROJECT_DIR/modules" "$backup_dir/" 2>/dev/null || true
    
    print_success "Backup completed: $backup_dir"
    echo "$backup_dir" > "$PROJECT_DIR/.last_backup"
}

initialize_swarm() {
    print_header "Initializing Docker Swarm"
    
    if docker info --format '{{.Swarm.LocalNodeState}}' | grep -q "active"; then
        print_warning "Docker Swarm already initialized"
        return 0
    fi
    
    print_status "Initializing Docker Swarm mode..."
    docker swarm init --advertise-addr 127.0.0.1 2>/dev/null || true
    
    if docker info --format '{{.Swarm.LocalNodeState}}' | grep -q "active"; then
        print_success "Docker Swarm initialized successfully"
    else
        print_error "Failed to initialize Docker Swarm"
        exit 1
    fi
}

create_layered_structure() {
    print_header "Creating Layered Directory Structure"
    
    # Create new directories
    mkdir -p "$PROJECT_DIR/layers/shared/infra"
    mkdir -p "$PROJECT_DIR/layers/shared/application"
    mkdir -p "$PROJECT_DIR/layers/users/templates"
    mkdir -p "$PROJECT_DIR/compose/shared"
    mkdir -p "$PROJECT_DIR/compose/users"
    
    print_status "✓ Created layer directories"
    
    # Create layer-specific configuration templates
    create_shared_templates
    create_user_templates
    
    print_success "Layered structure created"
}

create_shared_templates() {
    print_status "Creating shared infrastructure templates..."
    
    # Shared infrastructure compose template
    cat > "$PROJECT_DIR/layers/shared/infra/docker-compose.yml" << 'EOF'
version: '3.8'

networks:
  shared_infra:
    driver: bridge
    attachable: true
    ipam:
      driver: default
      config:
        - subnet: 172.20.1.0/24
          gateway: 172.20.1.1

services:
  shared-dns:
    image: alpine:latest
    command: tail -f /dev/null
    hostname: shared-dns
    networks:
      shared_infra:
        ipv4_address: 172.20.1.10
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=shared"
      - "segment=infra"
      - "type=dns"

  shared-monitoring:
    image: alpine:latest
    command: tail -f /dev/null
    hostname: shared-monitoring
    networks:
      shared_infra:
        ipv4_address: 172.20.1.11
    deploy:
      replicas: 1
    labels:
      - "layer=shared"
      - "segment=infra"
      - "type=monitoring"

EOF

    # Shared application compose template
    cat > "$PROJECT_DIR/layers/shared/application/docker-compose.yml" << 'EOF'
version: '3.8'

networks:
  shared_application:
    driver: bridge
    attachable: true
    ipam:
      driver: default
      config:
        - subnet: 172.20.2.0/24
          gateway: 172.20.2.1

services:
  shared-registry:
    image: alpine:latest
    command: tail -f /dev/null
    hostname: shared-registry
    networks:
      shared_application:
        ipv4_address: 172.20.2.10
    deploy:
      replicas: 1
    labels:
      - "layer=shared"
      - "segment=application"
      - "type=registry"

  shared-database:
    image: alpine:latest
    command: tail -f /dev/null
    hostname: shared-database
    networks:
      shared_application:
        ipv4_address: 172.20.2.11
    deploy:
      replicas: 1
    labels:
      - "layer=shared"
      - "segment=application"
      - "type=database"

EOF
}

create_user_templates() {
    print_status "Creating user infrastructure templates..."
    
    # User infrastructure template
    cat > "$PROJECT_DIR/layers/users/templates/user-infra-compose.yml" << 'EOF'
version: '3.8'

networks:
  user_{{USER}}_infra:
    driver: bridge
    attachable: true
    external_networks:
      - shared_infra
    ipam:
      driver: default
      config:
        - subnet: 192.168.{{USER_ID}}.0/24
          gateway: 192.168.{{USER_ID}}.1

services:
  {{USER}}-control:
    image: vm-sim:latest
    hostname: {{USER}}-control
    privileged: true
    tty: true
    stdin_open: true
    networks:
      user_{{USER}}_infra:
        ipv4_address: 192.168.{{USER_ID}}.10
    ports:
      - "{{SSH_PORT}}:22"
    volumes:
      - /sys/fs/cgroup:/sys/fs/cgroup:rw
      - {{USER}}-ssh-keys:/home/ansible/.ssh
    deploy:
      replicas: 1
    labels:
      - "layer=user"
      - "user={{USER}}"
      - "segment=infra"
      - "type=control"

  {{USER}}-vpn-server:
    image: vm-sim:latest
    hostname: {{USER}}-vpn-server
    privileged: true
    tty: true
    stdin_open: true
    networks:
      user_{{USER}}_infra:
        ipv4_address: 192.168.{{USER_ID}}.6
    ports:
      - "{{VPN_SSH_PORT}}:22"
      - "{{VPN_PORT}}:51820/udp"
    volumes:
      - /sys/fs/cgroup:/sys/fs/cgroup:rw
      - {{USER}}-ssh-keys:/home/ansible/.ssh
    deploy:
      replicas: 1
    labels:
      - "layer=user"
      - "user={{USER}}"
      - "segment=infra"
      - "type=vpn"

  {{USER}}-firewall:
    image: vm-sim:latest
    hostname: {{USER}}-firewall
    privileged: true
    tty: true
    stdin_open: true
    networks:
      user_{{USER}}_infra:
        ipv4_address: 192.168.{{USER_ID}}.5
    volumes:
      - /sys/fs/cgroup:/sys/fs/cgroup:rw
      - {{USER}}-ssh-keys:/home/ansible/.ssh
    deploy:
      replicas: 1
    labels:
      - "layer=user"
      - "user={{USER}}"
      - "segment=infra"
      - "type=firewall"

volumes:
  {{USER}}-ssh-keys:
    external: false

EOF

    # User application template
    cat > "$PROJECT_DIR/layers/users/templates/user-app-compose.yml" << 'EOF'
version: '3.8'

networks:
  user_{{USER}}_application:
    driver: bridge
    attachable: true
    ipam:
      driver: default
      config:
        - subnet: 192.168.{{APP_SUBNET}}.0/24
          gateway: 192.168.{{APP_SUBNET}}.1

services:
  {{USER}}-app-vm1:
    image: vm-sim:latest
    hostname: {{USER}}-app-vm1
    privileged: true
    tty: true
    stdin_open: true
    networks:
      user_{{USER}}_application:
        ipv4_address: 192.168.{{APP_SUBNET}}.20
    volumes:
      - /sys/fs/cgroup:/sys/fs/cgroup:rw
      - {{USER}}-ssh-keys:/home/ansible/.ssh
    deploy:
      replicas: 1
    labels:
      - "layer=user"
      - "user={{USER}}"
      - "segment=application"
      - "type=worker"

  {{USER}}-app-vm2:
    image: vm-sim:latest
    hostname: {{USER}}-app-vm2
    privileged: true
    tty: true
    stdin_open: true
    networks:
      user_{{USER}}_application:
        ipv4_address: 192.168.{{APP_SUBNET}}.21
    volumes:
      - /sys/fs/cgroup:/sys/fs/cgroup:rw
      - {{USER}}-ssh-keys:/home/ansible/.ssh
    deploy:
      replicas: 1
    labels:
      - "layer=user"
      - "user={{USER}}"
      - "segment=application"
      - "type=worker"

EOF
}

migrate_to_layers() {
    print_header "Migrating to Layered Architecture"
    
    # Initialize Docker Swarm if needed
    initialize_swarm
    
    # Create directory structure
    create_layered_structure
    
    # Deploy shared infrastructure
    print_status "Deploying shared infrastructure..."
    cd "$PROJECT_DIR/layers/shared/infra"
    docker stack deploy -c docker-compose.yml shared-lab-infra
    
    cd "$PROJECT_DIR/layers/shared/application"
    docker stack deploy -c docker-compose.yml shared-lab-application
    
    # Migrate current user infrastructure
    migrate_user_rafael
    
    print_success "Migration to layered architecture completed"
}

migrate_user_rafael() {
    print_status "Migrating user rafael infrastructure..."
    
    # Generate rafael infrastructure
    local user="rafael"
    local user_id="10"
    local ssh_port="2221"
    local vpn_ssh_port="2222"
    local vpn_port="51820"
    local app_subnet="110"  # 192.168.110.0/24 for applications
    
    # Create user-specific directory
    mkdir -p "$PROJECT_DIR/compose/users/$user"
    
    # Generate infrastructure compose
    sed -e "s/{{USER}}/$user/g" \
        -e "s/{{USER_ID}}/$user_id/g" \
        -e "s/{{SSH_PORT}}/$ssh_port/g" \
        -e "s/{{VPN_SSH_PORT}}/$vpn_ssh_port/g" \
        -e "s/{{VPN_PORT}}/$vpn_port/g" \
        "$PROJECT_DIR/layers/users/templates/user-infra-compose.yml" \
        > "$PROJECT_DIR/compose/users/$user/infra-compose.yml"
    
    # Generate application compose
    sed -e "s/{{USER}}/$user/g" \
        -e "s/{{APP_SUBNET}}/$app_subnet/g" \
        "$PROJECT_DIR/layers/users/templates/user-app-compose.yml" \
        > "$PROJECT_DIR/compose/users/$user/app-compose.yml"
    
    # Deploy user infrastructure
    cd "$PROJECT_DIR/compose/users/$user"
    docker stack deploy -c infra-compose.yml "user-$user-infra"
    docker stack deploy -c app-compose.yml "user-$user-application"
    
    print_success "User $user infrastructure migrated"
}

show_migration_status() {
    print_header "Migration Status"
    
    print_status "Docker Swarm Status:"
    docker info --format '{{.Swarm.LocalNodeState}}' | xargs echo "  State:"
    
    print_status "Active Stacks:"
    if docker stack ls --format "table {{.Name}}\t{{.Services}}" | tail -n +2 | head -10; then
        docker stack ls --format "table {{.Name}}\t{{.Services}}" | tail -n +2 | head -10
    else
        echo "  No stacks running"
    fi
    
    print_status "Layer Networks:"
    docker network ls --filter "name=shared_" --filter "name=user_" --format "table {{.Name}}\t{{.Driver}}\t{{.Scope}}" | tail -n +2 | head -10 || echo "  No layer networks found"
    
    if [[ -f "$PROJECT_DIR/.last_backup" ]]; then
        local last_backup=$(cat "$PROJECT_DIR/.last_backup")
        print_status "Last backup: $last_backup"
    fi
}

rollback_migration() {
    print_header "Rolling Back Migration"
    
    if [[ ! -f "$PROJECT_DIR/.last_backup" ]]; then
        print_error "No backup found. Cannot rollback."
        exit 1
    fi
    
    local backup_dir=$(cat "$PROJECT_DIR/.last_backup")
    
    print_warning "This will destroy all layered infrastructure and restore from backup"
    read -p "Continue? (y/N): " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Rollback cancelled"
        exit 0
    fi
    
    # Remove all stacks
    for stack in $(docker stack ls --format "{{.Name}}" | grep -E "(shared-lab|user-)"); do
        print_status "Removing stack: $stack"
        docker stack rm "$stack"
    done
    
    # Wait for cleanup
    sleep 10
    
    # Restore from backup
    if [[ -d "$backup_dir/environments" ]]; then
        cp -r "$backup_dir/environments" "$PROJECT_DIR/"
        print_success "Configuration restored from backup"
    fi
    
    print_success "Rollback completed"
}

# Main command handling
case "${1:-}" in
    "backup")
        backup_current
        ;;
    "migrate")
        backup_current
        migrate_to_layers
        ;;
    "rollback")
        rollback_migration
        ;;
    "status")
        show_migration_status
        ;;
    *)
        usage
        ;;
esac