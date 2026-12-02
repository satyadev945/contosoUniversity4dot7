#!/bin/bash
# Deploys the pushed image of Retest-Msql-M-Mono-Cs -2 to an AWS EKS cluster with kubectl.
# Run from the repository root. The cluster needs a Windows node group (Windows containers).
set -e
set -o pipefail

APP_NAME="retest-msql-m-mono-cs-2"
NAMESPACE="$APP_NAME"

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is not installed"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is not installed"; exit 1; }

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry, repository and tag): " IMAGE_URI
if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: the region, the cluster name and the image URI are required"
  exit 1
fi

read -r -p "Enter value for ASPNETCORE_ENVIRONMENT (or press Enter to skip): " ASPNETCORE_ENVIRONMENT
ASPNETCORE_ENVIRONMENT=${ASPNETCORE_ENVIRONMENT:-Production}

read -r -s -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
echo

echo "Configuring kubectl for the EKS cluster $CLUSTER_NAME"
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME" || { echo "ERROR: aws eks update-kubeconfig failed. Check the region, the cluster name and your AWS credentials"; exit 1; }
kubectl cluster-info || exit 1

# Keep the placeholders in the tracked manifest: restore it when the script ends
BACKUP_FILE=$(mktemp)
cp kubernetes/deployment.yaml "$BACKUP_FILE"
restore_manifest() {
  cp "$BACKUP_FILE" kubernetes/deployment.yaml
  rm -f "$BACKUP_FILE" kubernetes/deployment.yaml.bak
}
trap restore_manifest EXIT

echo "Applying the namespace"
kubectl apply -f kubernetes/namespace.yaml || { echo "ERROR: kubectl apply of the namespace failed"; exit 1; }

echo "Creating the secret $APP_NAME-secrets"
kubectl create secret generic "$APP_NAME-secrets" -n "$NAMESPACE" \
  --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY="$APPINSIGHTS_INSTRUMENTATIONKEY" \
  --dry-run=client -o yaml | kubectl apply -f - || { echo "ERROR: the secret could not be created"; exit 1; }

echo "Filling in the placeholders of kubernetes/deployment.yaml"
sed -i.bak "s|{{IMAGE_URI}}|${IMAGE_URI}|g" kubernetes/deployment.yaml
sed -i.bak "s|{{NAMESPACE}}|${NAMESPACE}|g" kubernetes/deployment.yaml
sed -i.bak "s|{{ASPNETCORE_ENVIRONMENT}}|${ASPNETCORE_ENVIRONMENT}|g" kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Applying the deployment, the service and the ingress"
kubectl apply -f kubernetes/deployment.yaml || { echo "ERROR: kubectl apply of the deployment failed"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "ERROR: kubectl apply of the service failed"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "ERROR: kubectl apply of the ingress failed"; exit 1; }

echo "Waiting for the rollout (Windows images are large and the first pull can take several minutes)"
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "ERROR: the rollout failed"
  echo "Rollback: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "Inspect: kubectl describe pods -n $NAMESPACE and kubectl logs -n $NAMESPACE deployment/$APP_NAME"
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST"
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n $NAMESPACE"
fi
echo "Rollback if needed: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
