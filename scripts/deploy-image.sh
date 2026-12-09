#!/bin/bash
set -e
set -o pipefail

# Deploy image script for ContosoUniversity
# Deploys the built image to AWS EKS

echo "=== ContosoUniversity Deployment to AWS EKS ==="

# Prompt for AWS region
read -p "Enter AWS region (e.g., us-east-1): " AWS_REGION
if [ -z "$AWS_REGION" ]; then
    echo "Error: AWS region is required"
    exit 1
fi

# Prompt for EKS cluster name
read -p "Enter EKS cluster name: " CLUSTER_NAME
if [ -z "$CLUSTER_NAME" ]; then
    echo "Error: EKS cluster name is required"
    exit 1
fi

# Prompt for image URI
read -p "Enter full image URI (registry/repo:tag): " IMAGE_URI
if [ -z "$IMAGE_URI" ]; then
    echo "Error: Image URI is required"
    exit 1
fi

NAMESPACE="contoso-university"

# Configure kubectl for the EKS cluster
echo "=== Configuring kubectl for EKS cluster ==="
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"

# Verify cluster connectivity
echo "=== Checking cluster connectivity ==="
kubectl cluster-info || exit 1

# Prompt for environment variables
echo "=== Enter environment variable values ==="
read -p "Enter value for DB_HOST (or press Enter to skip): " DB_HOST
read -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -p "Enter value for DB_USER (or press Enter to skip): " DB_USER
read -s -p "Enter value for DB_PASSWORD (or press Enter to skip): " DB_PASSWORD
echo ""

# Create Kubernetes Secret for credentials
echo "=== Creating Kubernetes Secret ==="
if [ -n "$DB_PASSWORD" ]; then
    kubectl create secret generic contoso-university-secrets -n "$NAMESPACE" \
        --from-literal=db-password="$DB_PASSWORD" \
        --dry-run=client -o yaml | kubectl apply -f -
fi

# Apply namespace
echo "=== Applying namespace ==="
kubectl apply -f kubernetes/namespace.yaml

# Replace placeholders in deployment.yaml
echo "=== Preparing deployment manifest ==="
sed -i.bak "s|{{IMAGE_URI}}|$IMAGE_URI|g" kubernetes/deployment.yaml
sed -i.bak "s|{{DB_HOST}}|$DB_HOST|g" kubernetes/deployment.yaml
sed -i.bak "s|{{DB_NAME}}|$DB_NAME|g" kubernetes/deployment.yaml
sed -i.bak "s|{{DB_USER}}|$DB_USER|g" kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

# Apply deployment
echo "=== Applying deployment ==="
kubectl apply -f kubernetes/deployment.yaml

# Apply service
echo "=== Applying service ==="
kubectl apply -f kubernetes/service.yaml

# Apply ingress
echo "=== Applying ingress ==="
kubectl apply -f kubernetes/ingress.yaml

# Wait for deployment rollout
echo "=== Waiting for deployment rollout ==="
kubectl rollout status deployment/contoso-university -n "$NAMESPACE"

# Show pod and service status
echo "=== Pod and service status ==="
kubectl get pods,svc,ingress -n "$NAMESPACE"

# Show application URL
echo "=== Application URL ==="
echo "https://contoso-university.example.com"

echo "=== Deployment complete ==="
echo "To rollback: kubectl rollout undo deployment/contoso-university -n $NAMESPACE"
