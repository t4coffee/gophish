#!/bin/bash

# Gophish + Falco Runtime Security Deployment Script
# This script sets up Gophish with comprehensive runtime security monitoring

set -e

echo "🚀 Deploying Gophish with Falco Runtime Security..."

# Check prerequisites
check_prerequisites() {
    echo "📋 Checking prerequisites..."
    
    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        echo "❌ Docker is not installed. Please install Docker first."
        exit 1
    fi
    
    # Check if Docker Compose is installed
    if ! command -v docker-compose &> /dev/null; then
        echo "❌ Docker Compose is not installed. Please install Docker Compose first."
        exit 1
    fi
    
    # Check kernel version for Falco
    KERNEL_VERSION=$(uname -r | cut -d'-' -f1)
    echo "🔍 Kernel version: $KERNEL_VERSION"
    
    if [ "$(printf '%s\n' "4.14" "$KERNEL_VERSION" | sort -V | head -n1)" != "4.14" ]; then
        echo "⚠️  Warning: Falco works best with kernel 4.14 or higher"
    fi
    
    echo "✅ Prerequisites check completed"
}

# Install Falco kernel module
install_falco_module() {
    echo "🔧 Installing Falco kernel module..."
    
    # Try to load Falco kernel module
    if ! lsmod | grep -q falco; then
        echo "📦 Installing Falco kernel module..."
        
        # Install kernel headers if needed
        if command -v apt-get &> /dev/null; then
            sudo apt-get update
            sudo apt-get install -y linux-headers-$(uname -r)
        elif command -v yum &> /dev/null; then
            sudo yum install -y kernel-devel-$(uname -r)
        elif command -v brew &> /dev/null; then
            echo "🍎 macOS detected - Falco will run in limited mode"
            return
        fi
        
        # Load the module
        sudo modprobe falco 2>/dev/null || echo "⚠️  Falco module not available, will use eBPF probe"
    fi
    
    echo "✅ Falco kernel module setup completed"
}

# Generate SSL certificates for Gophish
generate_certificates() {
    echo "🔐 Generating SSL certificates for Gophish..."
    
    if [ ! -f "gophish_admin.crt" ]; then
        openssl req -newkey rsa:2048 -nodes -keyout gophish_admin.key -x509 -days 365 -out gophish_admin.crt -subj "/C=US/ST=State/L=City/O=Organization/CN=localhost"
        echo "✅ SSL certificates generated"
    else
        echo "✅ SSL certificates already exist"
    fi
}

# Create Falco configuration directories
setup_directories() {
    echo "📁 Setting up directories..."
    
    mkdir -p falco/rules
    mkdir -p falco/logs
    mkdir -p logs
    
    echo "✅ Directories created"
}

# Deploy the application
deploy_application() {
    echo "🚀 Deploying Gophish with Falco..."
    
    # Build and start containers
    docker-compose up -d --build
    
    echo "✅ Application deployed"
}

# Verify deployment
verify_deployment() {
    echo "🔍 Verifying deployment..."
    
    # Wait for containers to start
    sleep 10
    
    # Check if Gophish is running
    if docker-compose ps | grep -q "gophish-app.*Up"; then
        echo "✅ Gophish container is running"
    else
        echo "❌ Gophish container failed to start"
        docker-compose logs gophish
        exit 1
    fi
    
    # Check if Falco is running
    if docker-compose ps | grep -q "falco-monitor.*Up"; then
        echo "✅ Falco monitor is running"
    else
        echo "❌ Falco monitor failed to start"
        docker-compose logs falco
        exit 1
    fi
    
    # Check if Falco sidecar is running
    if docker-compose ps | grep -q "falco-sidecar.*Up"; then
        echo "✅ Falco sidecar is running"
    else
        echo "❌ Falco sidecar failed to start"
        docker-compose logs falco-sidecar
        exit 1
    fi
    
    echo "✅ All containers are running successfully"
}

# Show deployment information
show_deployment_info() {
    echo ""
    echo "🎉 Deployment completed successfully!"
    echo ""
    echo "📊 Application Information:"
    echo "  • Gophish Admin Interface: https://localhost:3333"
    echo "  • Phishing Server: http://localhost:80"
    echo "  • Alternative HTTPS: https://localhost:8443"
    echo ""
    echo "🔒 Security Monitoring:"
    echo "  • Falco Logs: ./falco/logs/"
    echo "  • Falco Rules: ./falco/rules/"
    echo "  • Real-time monitoring: docker-compose logs -f falco"
    echo ""
    echo "🔧 Management Commands:"
    echo "  • View logs: docker-compose logs -f"
    echo "  • Stop services: docker-compose down"
    echo "  • Restart services: docker-compose restart"
    echo "  • View Falco events: tail -f falco/logs/falco.log"
    echo ""
    echo "📝 Next Steps:"
    echo "  1. Access Gophish at https://localhost:3333"
    echo "  2. Login with default credentials (check container logs)"
    echo "  3. Monitor Falco alerts in real-time"
    echo "  4. Customize Falco rules as needed"
    echo ""
}

# Main execution
main() {
    check_prerequisites
    install_falco_module
    generate_certificates
    setup_directories
    deploy_application
    verify_deployment
    show_deployment_info
}

# Handle script interruption
trap 'echo "❌ Deployment interrupted"; exit 1' INT

# Run main function
main
