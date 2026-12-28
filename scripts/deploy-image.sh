#!/bin/bash
# Deploy the pushed res-dotnet image to AWS EKS.
# Run from the repository root: ./scripts/deploy-image.sh
# Needs the AWS CLI and kubectl, and a cluster with a Windows node group.
set -e
set -o pipefail

APP_NAME="res-dotnet"
NAMESPACE="res-dotnet"

echo "=== Deploying $APP_NAME to AWS EKS ==="

for tool in aws kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Error: $tool is not installed or not on the PATH"
    exit 1
  fi
done

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the full image URI with registry and tag (for example 123456789012.dkr.ecr.us-east-1.amazonaws.com/res-dotnet:latest): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "Error: the AWS region, the cluster name and the image URI are required"
  exit 1
fi

# Environment variables of the application's configuration (each a placeholder in deployment.yaml)
read -r -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY

# The application reads no credentials from its environment, so no Secret values are asked for.
# If you add credentials, ask for each with: read -r -s -p "Enter value for X: " X
# and create the Secret after the namespace and before the deployment:
#   kubectl create secret generic res-dotnet-secrets -n res-dotnet --from-literal=KEY="$VALUE" --dry-run=client -o yaml | kubectl apply -f -

rollback_help() {
  echo ""
  echo "Deployment failed. To roll back:"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl rollout status deployment/$APP_NAME -n $NAMESPACE"
  echo "To inspect the failure:"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  echo "To remove the deployment:"
  echo "  kubectl delete -f kubernetes/ingress.yaml -f kubernetes/service.yaml -f kubernetes/deployment.yaml"
}
trap 'rollback_help' ERR

echo "Step 1/6: Configuring kubectl for the EKS cluster..."
if ! aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"; then
  echo "Error: could not configure kubectl, check the region, the cluster name and your AWS credentials"
  exit 1
fi
kubectl cluster-info || exit 1

echo "Step 2/6: Replacing the placeholders in kubernetes/deployment.yaml..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{APPINSIGHTS_INSTRUMENTATIONKEY}}|'$APPINSIGHTS_INSTRUMENTATIONKEY'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Step 3/6: Applying the namespace..."
kubectl apply -f kubernetes/namespace.yaml

echo "Step 4/6: Applying the deployment..."
kubectl apply -f kubernetes/deployment.yaml

echo "Step 5/6: Applying the service and the ingress..."
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

echo "Step 6/6: Waiting for the rollout (Windows images are large, this can take several minutes)..."
kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s

echo ""
kubectl get pods,svc,ingress -n $NAMESPACE

echo ""
echo "Waiting for the load balancer address of the ingress..."
INGRESS_HOST=""
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  if [ -n "$INGRESS_HOST" ]; then
    break
  fi
  sleep 10
done

if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST (the ingress rule matches the host $APP_NAME.example.com, send that Host header or point DNS at the load balancer)"
else
  echo "The load balancer address is not ready yet. Check later with: kubectl get ingress -n $NAMESPACE"
fi

trap - ERR
echo "Deployment completed"
echo "To roll back: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
