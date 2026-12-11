#!/bin/bash
# Deploys the ContosoUniversity image to AWS EKS (Windows node group) with kubectl.
# Run from the repository root: ./scripts/deploy-image.sh
set -e
set -o pipefail

APP_NAME="contosouniversity"
NAMESPACE="contosouniversity"

echo "=== Deploy $APP_NAME to AWS EKS ==="

command -v aws >/dev/null 2>&1 || { echo "The AWS CLI is required but not installed"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required but not installed"; exit 1; }

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag, as pushed by build-push.sh): " IMAGE_URI
if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "The region, the cluster name and the image URI are required"
  exit 1
fi

read -r -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
read -r -s -p "Enter value for SCHOOLCONTEXT_CONNECTION_STRING, the SQL Server connection string (input is hidden): " SCHOOLCONTEXT_CONNECTION_STRING
echo
if [ -z "$SCHOOLCONTEXT_CONNECTION_STRING" ]; then
  echo "SCHOOLCONTEXT_CONNECTION_STRING is required: the application has no other database setting"
  exit 1
fi

echo "--- Configuring kubectl for the cluster ---"
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME" || { echo "Could not configure kubectl: check the region, the cluster name and your AWS credentials"; exit 1; }
kubectl cluster-info || exit 1

echo "--- Checking for Windows nodes ---"
if ! kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | grep -q .; then
  echo "Warning: the cluster has no Windows node, so the pods will stay Pending. Add a Windows managed node group (see docs/DEPLOYMENT.md)."
fi

echo "--- Filling the placeholders ---"
sed -i.bak 's|{{IMAGE_URI}}|'"$IMAGE_URI"'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'"$NAMESPACE"'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{APPINSIGHTS_INSTRUMENTATIONKEY}}|'"$APPINSIGHTS_INSTRUMENTATIONKEY"'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "--- Applying the namespace ---"
kubectl apply -f kubernetes/namespace.yaml || { echo "Applying the namespace failed"; exit 1; }

echo "--- Creating the Secret $APP_NAME-secrets ---"
kubectl create secret generic "$APP_NAME-secrets" -n "$NAMESPACE" \
  --from-literal=SCHOOLCONTEXT_CONNECTION_STRING="$SCHOOLCONTEXT_CONNECTION_STRING" \
  --dry-run=client -o yaml | kubectl apply -f - || { echo "Creating the Secret failed"; exit 1; }

echo "--- Applying the deployment, the service and the ingress ---"
kubectl apply -f kubernetes/deployment.yaml || { echo "Applying the deployment failed"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "Applying the service failed"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "Applying the ingress failed"; exit 1; }

echo "--- Waiting for the rollout (Windows images can take several minutes to pull) ---"
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "The rollout failed. To go back to the previous version run:"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "To look at the cause run:"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_HOST=$(kubectl get ingress $APP_NAME-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST (the ingress rule matches the host $APP_NAME.example.com: send that Host header or point a DNS record at the load balancer)"
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n $NAMESPACE"
fi

echo "The placeholders in kubernetes/deployment.yaml are now filled: restore the file with your version control before the next deployment."
echo "To roll back later: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
