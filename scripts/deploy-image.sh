#!/bin/bash
# Deploys the pushed image to AWS EKS. Run from the repository root: ./scripts/deploy-image.sh
set -e
set -o pipefail

APP_NAME="mono-cs-mqqsl-db-1"
NAMESPACE="mono-cs-mqqsl-db-1"

echo "=== Deploying $APP_NAME to AWS EKS ==="

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is required"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is required"; exit 1; }

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag): " IMAGE_URI
[ -n "$AWS_REGION" ] && [ -n "$CLUSTER_NAME" ] && [ -n "$IMAGE_URI" ] || { echo "ERROR: region, cluster name and image URI are required"; exit 1; }

# The application's only setting is its database connection string (a credential)
read -r -s -p "Enter value for DB_CONNECTION_STRING (SQL Server connection string, input is hidden): " DB_CONNECTION_STRING
echo ""
[ -n "$DB_CONNECTION_STRING" ] || { echo "ERROR: DB_CONNECTION_STRING is required"; exit 1; }

echo "Configuring kubectl for cluster $CLUSTER_NAME ..."
aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME || { echo "ERROR: could not configure kubectl for the cluster"; exit 1; }
kubectl cluster-info || exit 1

echo "Checking for Windows nodes ..."
if [ -z "$(kubectl get nodes -l kubernetes.io/os=windows -o name)" ]; then
    echo "WARNING: the cluster has no Windows nodes; the pods will stay Pending until a Windows node group exists"
fi

echo "Filling in the placeholders ..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

rollback_help() {
    echo ""
    echo "Deployment failed. To inspect and roll back:"
    echo "  kubectl describe pods -n $NAMESPACE"
    echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
    echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
}
trap rollback_help ERR

echo "Applying the namespace ..."
kubectl apply -f kubernetes/namespace.yaml

echo "Creating the secret $APP_NAME-secrets ..."
kubectl create secret generic $APP_NAME-secrets -n $NAMESPACE --from-literal=DB_CONNECTION_STRING="$DB_CONNECTION_STRING" --dry-run=client -o yaml | kubectl apply -f -

echo "Applying the deployment, service and ingress ..."
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

echo "Waiting for the rollout (Windows images are large, this can take several minutes) ..."
kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s

echo ""
kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
    echo "Application URL: http://$INGRESS_HOST/  (health: http://$INGRESS_HOST/health)"
else
    echo "The load balancer address is not ready yet; run: kubectl get ingress -n $NAMESPACE"
fi

trap - ERR
echo "=== Deployment finished ==="
echo "To roll back: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
