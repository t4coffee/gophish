#!/bin/bash

# Gophish + Falco Runtime Security Deployment Script for macOS
# This script sets up Gophish with limited runtime security monitoring on macOS

set -e

echo "🍎 Deploying Gophish with Falco Runtime Security on macOS..."

# Check prerequisites
check_prerequisites() {
    echo "📋 Checking prerequisites..."
    
    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        echo "❌ Docker is not installed. Please install Docker Desktop for Mac first."
        echo "📥 Download from: https://www.docker.com/products/docker-desktop/"
        exit 1
    fi
    
    # Check if Docker is running
    if ! docker info &> /dev/null; then
        echo "❌ Docker is not running. Please start Docker Desktop for Mac."
        echo "🚀 Start Docker Desktop from your Applications folder."
        exit 1
    fi
    
    # Check if Docker Compose is installed
    if ! command -v docker-compose &> /dev/null; then
        echo "❌ Docker Compose is not installed."
        exit 1
    fi
    
    echo "✅ Prerequisites check completed"
}

# Start Docker Desktop if not running
start_docker() {
    echo "🐳 Checking Docker status..."
    
    if ! docker info &> /dev/null; then
        echo "🚀 Starting Docker Desktop..."
        open -a "Docker Desktop"
        
        echo "⏳ Waiting for Docker to start..."
        for i in {1..30}; do
            if docker info &> /dev/null; then
                echo "✅ Docker is now running"
                break
            fi
            echo "⏳ Waiting... ($i/30)"
            sleep 2
        done
        
        if ! docker info &> /dev/null; then
            echo "❌ Docker failed to start. Please start Docker Desktop manually."
            exit 1
        fi
    else
        echo "✅ Docker is already running"
    fi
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
    echo "🚀 Deploying Gophish with Falco (macOS mode)..."
    
    # Use macOS-specific docker-compose file
    docker-compose -f docker-compose-macos.yml up -d --build
    
    echo "✅ Application deployed"
}

# Verify deployment
verify_deployment() {
    echo "🔍 Verifying deployment..."
    
    # Wait for containers to start
    sleep 15
    
    # Check if Gophish is running
    if docker-compose -f docker-compose-macos.yml ps | grep -q "gophish-app.*Up"; then
        echo "✅ Gophish container is running"
    else
        echo "❌ Gophish container failed to start"
        docker-compose -f docker-compose-macos.yml logs gophish
        exit 1
    fi
    
    # Check if Falco is running
    if docker-compose -f docker-compose-macos.yml ps | grep -q "falco-monitor.*Up"; then
        echo "✅ Falco monitor is running (limited mode)"
    else
        echo "❌ Falco monitor failed to start"
        docker-compose -f docker-compose-macos.yml logs falco-monitor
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
    echo "🔒 Security Monitoring (macOS Limited Mode):"
    echo "  • Falco Logs: ./falco/logs/"
    echo "  • Falco Rules: ./falco/rules/"
    echo "  • Real-time monitoring: docker-compose -f docker-compose-macos.yml logs -f falco-monitor"
    echo ""
    echo "⚠️  macOS Limitations:"
    echo "  • No kernel-level monitoring (macOS restriction)"
    echo "  • Limited syscall visibility"
    echo "  • Container-level monitoring only"
    echo ""
    echo "🔧 Management Commands:"
    echo "  • View logs: docker-compose -f docker-compose-macos.yml logs -f"
    echo "  • Stop services: docker-compose -f docker-compose-macos.yml down"
    echo "  • Restart services: docker-compose -f docker-compose-macos.yml restart"
    echo "  • View Falco events: tail -f falco/logs/falco.log"
    echo ""
    echo "📝 Next Steps:"
    echo "  1. Access Gophish at https://localhost:3333"
    echo "  2. Login with default credentials (check container logs)"
    echo "  3. Monitor Falco alerts in real-time"
    echo "  4. Consider cloud deployment for full security features"
    echo ""
}

# Alternative deployment options
show_alternatives() {
    echo ""
    echo "🌐 For Full Runtime Security Capabilities:"
    echo ""
    echo "Option 1: Cloud Deployment"
    echo "  • Deploy to AWS/GCP/Azure with Linux VMs"
    echo "  • Full kernel-level Falco monitoring"
    echo "  • Complete syscall visibility"
    echo ""
    echo "Option 2: Local Linux VM"
    echo "  • Use Parallels/VMware with Ubuntu"
    echo "  • Full Falco functionality"
    echo "  • Kernel-level security monitoring"
    echo ""
    echo "Option 3: Kubernetes Cluster"
    echo "  • Minikube or kind on macOS"
    echo "  • Falco with Kubernetes integration"
    echo "  • Advanced security policies"
    echo ""
}

# Main execution
main() {
    check_prerequisites
    start_docker
    generate_certificates
    setup_directories
    deploy_application
    verify_deployment
    show_deployment_info
    show_alternatives
}

# Handle script interruption
trap 'echo "❌ Deployment interrupted"; exit 1' INT

# Run main function
main
