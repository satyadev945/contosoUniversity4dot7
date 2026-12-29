#!/bin/bash
# Deploy the pushed image to AWS EKS (Windows node pool required).
# Run from the repository root: ./scripts/deploy-image.sh
set -e
set -o pipefail

PROJECT_NAME="dotnet10-upgrade-mssql-db"
NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')
NAMESPACE="$NAME"

rollback_help() {
  echo ""
  echo "=== Deployment failed ==="
  echo "Rollback instructions:"
  echo "  kubectl rollout undo deployment/${NAME} -n ${NAMESPACE}"
  echo "  kubectl rollout status deployment/${NAME} -n ${NAMESPACE}"
  echo "  kubectl describe pods -n ${NAMESPACE}"
  echo "  kubectl logs deployment/${NAME} -n ${NAMESPACE}"
  echo "To remove everything: kubectl delete namespace ${NAMESPACE}"
}
trap 'rollback_help' ERR

command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is not installed or not on the PATH"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl is not installed or not on the PATH"; exit 1; }

echo "=== Deploy ${NAME} to AWS EKS ==="
read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry, repository and tag): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: the AWS region, the cluster name and the image URI are required"
  exit 1
fi

read -r -p "Enter value for DB_SERVER (or press Enter to skip): " DB_SERVER
read -r -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -r -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
read -r -s -p "Enter value for DB_USER (hidden, or press Enter to skip): " DB_USER
echo
read -r -s -p "Enter value for DB_PASSWORD (hidden, or press Enter to skip): " DB_PASSWORD
echo

echo "Step 1/7: configuring kubectl for the EKS cluster..."
aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME || { echo "ERROR: aws eks update-kubeconfig failed. Check the region, the cluster name and your IAM permissions."; exit 1; }
kubectl cluster-info || exit 1

echo "Checking for Windows nodes (the pods need kubernetes.io/os=windows)..."
if ! kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | grep -q .; then
  echo "WARNING: no Windows node found in the cluster. The pods stay Pending until a Windows node group exists."
fi

echo "Step 2/7: replacing the placeholders in kubernetes/deployment.yaml..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_SERVER}}|'$DB_SERVER'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_NAME}}|'$DB_NAME'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{APPINSIGHTS_INSTRUMENTATIONKEY}}|'$APPINSIGHTS_INSTRUMENTATIONKEY'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Step 3/7: applying the namespace..."
kubectl apply -f kubernetes/namespace.yaml || { echo "ERROR: could not apply namespace.yaml"; exit 1; }

echo "Step 4/7: creating the Secret ${NAME}-secrets..."
kubectl create secret generic ${NAME}-secrets -n ${NAMESPACE} --from-literal=DB_USER="$DB_USER" --from-literal=DB_PASSWORD="$DB_PASSWORD" --dry-run=client -o yaml | kubectl apply -f - || { echo "ERROR: could not create the Secret"; exit 1; }

echo "Step 5/7: applying the deployment, the service and the ingress..."
kubectl apply -f kubernetes/deployment.yaml || { echo "ERROR: could not apply deployment.yaml"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "ERROR: could not apply service.yaml"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "ERROR: could not apply ingress.yaml (is the AWS Load Balancer Controller installed?)"; exit 1; }

echo "Step 6/7: waiting for the rollout (Windows pods can take several minutes to start)..."
kubectl rollout status deployment/${NAME} -n ${NAMESPACE} --timeout=600s || { echo "ERROR: the rollout did not finish"; exit 1; }

echo "Step 7/7: deployment status"
kubectl get pods,svc,ingress -n ${NAMESPACE}

INGRESS_HOST=$(kubectl get ingress ${NAME}-ingress -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://${INGRESS_HOST}"
  echo "The ingress rule matches the host ${NAME}.example.com: send that Host header or point your DNS name at the load balancer."
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n ${NAMESPACE}"
fi

trap - ERR
echo "Deployment finished."
echo "To roll back: kubectl rollout undo deployment/${NAME} -n ${NAMESPACE}"
