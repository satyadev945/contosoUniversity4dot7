#!/bin/bash
# Deploys the msql-mono-4 image to AWS EKS with kubectl.
# Run from the repository root: ./scripts/deploy-image.sh
# Needs the AWS CLI and kubectl, and an EKS cluster with a Windows node group.
set -e
set -o pipefail

APP_NAME="msql-mono-4"
NAMESPACE="msql-mono-4"

echo "=== Deploy $APP_NAME to AWS EKS ==="

command -v aws >/dev/null 2>&1 || { echo "The AWS CLI is required but not installed."; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required but not installed."; exit 1; }

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "The AWS region, the cluster name and the image URI are required."
  exit 1
fi

# Environment variables of the application's configuration. The application reads
# none from the environment today; add a name here and a "{{NAME}}" placeholder
# in kubernetes/deployment.yaml when it needs one.
ENV_VARS=()
for VAR_NAME in "${ENV_VARS[@]}"; do
  read -r -p "Enter value for $VAR_NAME (or press Enter to skip): " VAR_VALUE
  eval "VALUE_$VAR_NAME=\$VAR_VALUE"
done

# Credentials: the application has none. When it gets one, ask for it without echo
# (read -s) and create the Secret before the deployment is applied, for example:
#   read -r -s -p "Enter value for DB_PASSWORD: " DB_PASSWORD; echo
#   kubectl create secret generic msql-mono-4-secrets -n msql-mono-4 --from-literal=DB_PASSWORD="$DB_PASSWORD" --dry-run=client -o yaml | kubectl apply -f -

echo "Configuring kubectl for cluster $CLUSTER_NAME in $AWS_REGION"
if ! aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"; then
  echo "Could not configure kubectl. Check the region, the cluster name and your IAM permissions."
  exit 1
fi

kubectl cluster-info || exit 1

if [ -z "$(kubectl get nodes -l kubernetes.io/os=windows -o name 2>/dev/null)" ]; then
  echo "WARNING: the cluster has no Windows nodes. The pods stay Pending until a Windows node group is added."
fi

echo "Replacing the placeholders"
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
for VAR_NAME in "${ENV_VARS[@]}"; do
  eval "VAR_VALUE=\$VALUE_$VAR_NAME"
  sed -i.bak 's|{{'$VAR_NAME'}}|'$VAR_VALUE'|g' kubernetes/deployment.yaml
done
rm -f kubernetes/deployment.yaml.bak

echo "Applying the manifests"
kubectl apply -f kubernetes/namespace.yaml || { echo "Applying namespace.yaml failed."; exit 1; }
kubectl apply -f kubernetes/deployment.yaml || { echo "Applying deployment.yaml failed."; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "Applying service.yaml failed."; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "Applying ingress.yaml failed."; exit 1; }

echo "Waiting for the rollout"
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "The rollout failed. To investigate and roll back:"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "Application URL: http://$INGRESS_HOST"
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n $NAMESPACE"
fi
echo "The ingress host rule is $APP_NAME.example.com. Point your DNS at the load balancer or send that Host header."
