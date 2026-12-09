#!/bin/bash
set -e
set -o pipefail

# Deploys the Defender-1 image to an AWS EKS cluster (Windows node group required).
# Run from the repository root:  ./scripts/deploy-image.sh

APP_NAME="defender-1"
NAMESPACE="defender-1"

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is required"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is required"; exit 1; }

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag): " IMAGE_URI
if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: region, cluster name and image URI are required"
  exit 1
fi

read -r -s -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
echo ""

echo "Configuring kubectl for cluster $CLUSTER_NAME in $AWS_REGION ..."
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME" || { echo "ERROR: could not configure kubectl for the cluster"; exit 1; }
kubectl cluster-info || exit 1

echo "Applying the namespace ..."
kubectl apply -f kubernetes/namespace.yaml || { echo "ERROR: namespace apply failed"; exit 1; }

echo "Creating the secret ${APP_NAME}-secrets ..."
kubectl create secret generic ${APP_NAME}-secrets -n ${NAMESPACE} --from-literal=appinsights-instrumentation-key="$APPINSIGHTS_INSTRUMENTATIONKEY" --dry-run=client -o yaml | kubectl apply -f - || { echo "ERROR: secret creation failed"; exit 1; }

echo "Filling in the placeholders of kubernetes/deployment.yaml ..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Applying the deployment, service and ingress ..."
kubectl apply -f kubernetes/deployment.yaml || { echo "ERROR: deployment apply failed"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "ERROR: service apply failed"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "ERROR: ingress apply failed"; exit 1; }

echo "Waiting for the rollout (Windows images can take several minutes to pull) ..."
if ! kubectl rollout status deployment/${APP_NAME} -n ${NAMESPACE} --timeout=900s; then
  echo "ERROR: the rollout did not finish."
  echo "Roll back with: kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}"
  echo "Inspect with:   kubectl describe pods -n ${NAMESPACE}  and  kubectl logs -n ${NAMESPACE} -l app=${APP_NAME}"
  exit 1
fi

kubectl get pods,svc,ingress -n ${NAMESPACE}

INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST"
else
  echo "The load balancer address is not ready yet. Check again with: kubectl get ingress -n ${NAMESPACE}"
fi
echo "To roll back later: kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}"
