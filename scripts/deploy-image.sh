#!/bin/bash
# Deploy the pushed dotnet-mssql-mono image to AWS EKS.
# Run from the repository root: ./scripts/deploy-image.sh
# Needs: AWS CLI, kubectl, and an EKS cluster with a Windows node group
# and the AWS Load Balancer Controller installed.
set -e
set -o pipefail

APP_NAME="dotnet-mssql-mono"
NAMESPACE="dotnet-mssql-mono"

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is required"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is required"; exit 1; }

echo "=== Deploy $APP_NAME to AWS EKS ==="
read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry, repository and tag): " IMAGE_URI
if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: region, cluster name and image URI are required"
  exit 1
fi

read -r -p "Enter value for DB_SERVER (or press Enter to skip): " DB_SERVER
read -r -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -r -p "Enter value for DB_USER (or press Enter to skip): " DB_USER
read -r -s -p "Enter value for DB_PASSWORD (hidden, or press Enter to skip): " DB_PASSWORD
echo ""

echo "Configuring kubectl for cluster $CLUSTER_NAME in $AWS_REGION ..."
if ! aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME; then
  echo "ERROR: could not configure kubectl. Check the region, the cluster name and your IAM permissions."
  exit 1
fi

kubectl cluster-info || exit 1

if ! kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | grep -q .; then
  echo "WARNING: no Windows nodes were found in the cluster. The pods stay Pending without a Windows node group."
fi

cleanup_bak() {
  rm -f kubernetes/deployment.yaml.bak
}
rollback_help() {
  echo ""
  echo "Deployment failed. To roll back or inspect:"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl delete namespace $NAMESPACE   (removes everything this script created)"
}
trap 'rollback_help' ERR

echo "Applying the namespace ..."
kubectl apply -f kubernetes/namespace.yaml

echo "Creating the Secret $APP_NAME-secrets ..."
kubectl create secret generic $APP_NAME-secrets -n $NAMESPACE --from-literal=DB_PASSWORD="$DB_PASSWORD" --dry-run=client -o yaml | kubectl apply -f -

echo "Filling in the placeholders in kubernetes/deployment.yaml ..."
sed -i.bak 's|{{IMAGE_URI}}|'"$IMAGE_URI"'|g' kubernetes/deployment.yaml
cleanup_bak
sed -i.bak 's|{{NAMESPACE}}|'"$NAMESPACE"'|g' kubernetes/deployment.yaml
cleanup_bak
sed -i.bak 's|{{DB_SERVER}}|'"$DB_SERVER"'|g' kubernetes/deployment.yaml
cleanup_bak
sed -i.bak 's|{{DB_NAME}}|'"$DB_NAME"'|g' kubernetes/deployment.yaml
cleanup_bak
sed -i.bak 's|{{DB_USER}}|'"$DB_USER"'|g' kubernetes/deployment.yaml
cleanup_bak

echo "Applying the deployment, the service and the ingress ..."
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

echo "Waiting for the rollout (Windows pods can take several minutes to pull the image) ..."
kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s

echo ""
kubectl get pods,svc,ingress -n $NAMESPACE

echo ""
INGRESS_HOST=""
for i in 1 2 3 4 5 6 7 8 9 10; do
  INGRESS_HOST=$(kubectl get ingress $APP_NAME-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  [ -n "$INGRESS_HOST" ] && break
  echo "Waiting for the load balancer address ($i/10) ..."
  sleep 15
done
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST"
  echo "The ingress rule matches the host $APP_NAME.example.com: send that Host header or point your DNS name at the address above."
else
  echo "The load balancer address is not ready yet. Check with: kubectl get ingress -n $NAMESPACE"
fi

trap - ERR
echo ""
echo "Deployment finished. To roll back: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
