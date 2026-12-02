#!/bin/bash
# Deploy the pushed ContosoUniversity image to AWS EKS (Windows node group required).
# Run from the repository root: ./scripts/deploy-image.sh
# Requires the AWS CLI and kubectl.
set -e
set -o pipefail

APP_NAME="contosouniversity"
NAMESPACE="contosouniversity"

echo "=== Deploy $APP_NAME to AWS EKS ==="

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is not installed"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is not installed"; exit 1; }

read -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -p "Enter the EKS cluster name: " CLUSTER_NAME
read -p "Enter the image URI (registry/repository:tag, as printed by build-push.sh): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: the region, the cluster name and the image URI are required"
  exit 1
fi

# Credentials: asked without echo, stored only in the Kubernetes Secret
read -s -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
echo ""

echo "[1/6] Configuring kubectl for the cluster $CLUSTER_NAME..."
aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME || { echo "ERROR: aws eks update-kubeconfig failed. Check the region, the cluster name and your IAM permissions."; exit 1; }
kubectl cluster-info || exit 1

echo "[2/6] Creating the namespace..."
kubectl apply -f kubernetes/namespace.yaml

echo "[3/6] Creating the Secret ${APP_NAME}-secrets..."
kubectl create secret generic ${APP_NAME}-secrets -n ${NAMESPACE} \
  --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY="$APPINSIGHTS_INSTRUMENTATIONKEY" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "[4/6] Filling in the placeholders..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

restore_placeholders() {
  sed -i.bak 's|'$IMAGE_URI'|{{IMAGE_URI}}|g' kubernetes/deployment.yaml
  rm -f kubernetes/deployment.yaml.bak
}

echo "[5/6] Applying the manifests..."
if ! kubectl apply -f kubernetes/deployment.yaml; then
  restore_placeholders
  echo "ERROR: applying deployment.yaml failed"
  exit 1
fi
restore_placeholders
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

echo "[6/6] Waiting for the rollout (Windows images can take several minutes to pull)..."
if ! kubectl rollout status deployment/${APP_NAME} -n ${NAMESPACE} --timeout=900s; then
  echo "ERROR: the rollout failed or timed out."
  echo "Inspect:  kubectl describe pods -n ${NAMESPACE}   and   kubectl logs deployment/${APP_NAME} -n ${NAMESPACE}"
  echo "Roll back: kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}"
  exit 1
fi

kubectl get pods,svc,ingress -n ${NAMESPACE}

INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST/  (health check: http://$INGRESS_HOST/health)"
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n ${NAMESPACE}"
fi
echo "Rollback if needed: kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}"
