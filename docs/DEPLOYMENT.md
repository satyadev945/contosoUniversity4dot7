# Deployment guide: dotnet10-upgrade-mssql-db on AWS EKS

ContosoUniversity is an ASP.NET MVC 5 application on .NET Framework 4.7 (IIS, Entity Framework 6, SQL Server, Application Insights). It runs in a **Windows container** and is deployed to **AWS EKS** with kubectl.

## 1. Prerequisites and system requirements

- Docker with **Windows containers** mode, on a Windows Server or Windows 10/11 host. The Windows version of the host must match the container's Windows Server base image (the process-isolation rule). Image build and runtime base are Windows Server images: `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022` (build stage, LTSC 2022) and `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (runtime stage, the job's base image).
- AWS CLI v2, kubectl, and eksctl (to create the cluster and the Windows node group).
- An AWS account with IAM permissions for ECR (`ecr:*` for the repository and push), EKS (`eks:DescribeCluster`, `eks:ListClusters`, and cluster creation for eksctl), EC2, IAM and CloudFormation (for eksctl).
- An external SQL Server reachable from the cluster (for example Amazon RDS for SQL Server). The container does not include a database.
- Licensing: Windows Server container images are subject to the Windows Server licence terms. The host or the Windows nodes must be licensed for it, and the EKS Windows node (EC2) price includes the Windows licence.

## 2. Local setup with Docker Compose

`docker-compose.yml` has one service, `dotnet10-upgrade-mssql-db`, mapped to port 80. Credentials are taken from your shell:

```
set DB_USER=<sql user>
set DB_PASSWORD=<sql password>
set DB_SERVER=<sql host>
docker compose up --build
```

Open http://localhost/. The compose file mounts a volume for `App_Data` and a read-only `./config` folder at `C:\app-config`.

## 3. Build and push

Run both scripts from the repository root.

- Linux/macOS (against a Windows Docker host): `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

They ask for the registry (1 = AWS ECR, 2 = Docker Hub), then its details, then `IMAGE_TAG` (empty means `latest`). They build with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, log in (for ECR: `aws ecr get-login-password`, and the repository is created if missing) and push. The script prints the full image URI to use for the deployment.

## 4. Deployment to AWS EKS

### 4.1 Cluster setup and kubectl configuration

A Windows workload needs a cluster with a **Windows node group**. Windows support in EKS is enabled on the cluster, and the Linux nodes still run the system pods. Example:

```
eksctl create cluster --name my-cluster --region us-east-1 --nodegroup-name linux-ng --nodes 2
eksctl utils install-vpc-controllers --cluster my-cluster --region us-east-1 --approve   # older clusters only
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name win-ng --node-ami-family WindowsServer2022CoreContainer --nodes 2 --node-type t3.large
aws eks update-kubeconfig --region us-east-1 --name my-cluster
kubectl get nodes -L kubernetes.io/os
```

Install the AWS Load Balancer Controller (Helm) so the Ingress creates an ALB. Use a Windows Server version on the nodes that matches the image base (the aspnet:4.7.2 tag supports LTSC 2019 or the version in its manifest list; check the tag before choosing the node AMI).

### 4.2 Deploy

`./scripts/deploy-image.sh` or `scripts\deploy-image.bat` asks for the AWS region, the cluster name, the image URI, `DB_SERVER`, `DB_NAME`, `APPINSIGHTS_INSTRUMENTATIONKEY` (each can be skipped), and the credentials `DB_USER` and `DB_PASSWORD` (entered without echo). It then: runs `aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME`; checks `kubectl cluster-info`; fills the `{{...}}` placeholders in `kubernetes/deployment.yaml` (with `sed -i.bak`, and removes the `.bak` copy); applies the namespace; creates the Secret `dotnet10-upgrade-mssql-db-secrets`; applies deployment, service, ingress; waits with `kubectl rollout status deployment/dotnet10-upgrade-mssql-db -n dotnet10-upgrade-mssql-db`; and prints `kubectl get pods,svc,ingress` and the ingress address. The placeholders are replaced in the manifest in your working copy, so restore the file from version control before the next deployment.

### 4.3 The manifests

- `kubernetes/namespace.yaml`: Namespace `dotnet10-upgrade-mssql-db`, with the label `name`.
- `kubernetes/deployment.yaml`: 2 replicas; `nodeSelector: kubernetes.io/os: windows`; container port 80; env `DB_SERVER`, `DB_NAME`, `APPINSIGHTS_INSTRUMENTATIONKEY` from placeholders, and `DB_USER`, `DB_PASSWORD` from the Secret `dotnet10-upgrade-mssql-db-secrets` (`secretKeyRef`); requests 250m CPU / 512Mi, limits 500m / 1Gi; liveness and readiness `tcpSocket` probes on port 80 (long initial delays for IIS start-up).
- `kubernetes/service.yaml`: ClusterIP `dotnet10-upgrade-mssql-db-service`, port 80 to container port 80.
- `kubernetes/ingress.yaml`: ALB ingress (`kubernetes.io/ingress.class: alb`, `alb.ingress.kubernetes.io/scheme: internet-facing`, `target-type: ip`) for the host `dotnet10-upgrade-mssql-db.example.com`, path `/`, to the service on port 80. Change the host to your DNS name.

### 4.4 Health endpoint

The application has **no health endpoint** and none was added. The probes check that port 80 accepts a TCP connection. The ALB health check uses `/`.

## 5. Configuration management and environment variables

| Variable | Purpose | Source |
|---|---|---|
| `DB_SERVER`, `DB_NAME` | SQL Server host and database | placeholder in deployment.yaml |
| `DB_USER`, `DB_PASSWORD` | SQL Server login | Kubernetes Secret `dotnet10-upgrade-mssql-db-secrets` |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights key (optional) | placeholder |

Important: the application's `Web.config` has no `connectionStrings` entry. Entity Framework falls back to its default LocalDB factory (`mssqllocaldb`), which does not exist in a container, and the code does not read the `DB_*` variables. The container files pass these variables as the deployment's configuration contract, but the application must be configured to use them (a `SchoolContext` connection string in `Web.config` or a transform at start-up) before the database works. That is an application change that this containerization did not make.

## 6. Security considerations and best practices

- Credentials are only in Kubernetes Secrets, created by the deploy script from hidden input; never commit them. Use AWS Secrets Manager with the Secrets Store CSI driver for stronger control.
- Restrict the SQL Server security group to the node group.
- Push images to a private ECR repository, enable ECR image scanning, and use immutable tags.
- Use TLS on the ALB (an ACM certificate and the `alb.ingress.kubernetes.io/certificate-arn` annotation) before real use.
- Keep Windows base images patched: rebuild regularly.
- `compilation debug="true"` is set in `Web.config`; use a release transform for production.
- Windows containers have no non-root Linux user; the default IIS pool identity is used.

## 7. Troubleshooting

- **Pods Pending**: no Windows node, or the node's Windows version does not match the image (`kubectl describe pod`). Check `kubectl get nodes -L kubernetes.io/os`.
- **ImagePullBackOff**: the node role needs ECR read access (`AmazonEC2ContainerRegistryReadOnly`); check the image URI. Windows images are large (several GB), the first pull is slow.
- **CrashLoopBackOff / not ready**: `kubectl logs`, `kubectl describe pod`; the readiness probe waits 30 s, and IIS may need more time; check the database settings.
- **OOMKilled**: the 1Gi limit may be small for IIS on Windows; raise the limits.
- **Service**: `kubectl get endpoints -n dotnet10-upgrade-mssql-db`; the selector is `app: dotnet10-upgrade-mssql-db`.
- **Ingress has no address**: the AWS Load Balancer Controller is not installed or lacks IAM permissions; check `kubectl logs -n kube-system deployment/aws-load-balancer-controller`, and the subnet tags.
- **kubectl cannot connect**: rerun `aws eks update-kubeconfig`, and check that your IAM identity is mapped in the cluster (access entries or aws-auth).

## 8. Scaling and management

- Manual: `kubectl scale deployment/dotnet10-upgrade-mssql-db -n dotnet10-upgrade-mssql-db --replicas=4`.
- HPA: `kubectl autoscale deployment dotnet10-upgrade-mssql-db -n dotnet10-upgrade-mssql-db --cpu-percent=70 --min=2 --max=6` (needs metrics-server). Scale the Windows node group with `eksctl scale nodegroup` or the Cluster Autoscaler/Karpenter.
- Rolling update: set a new image with `kubectl set image deployment/dotnet10-upgrade-mssql-db dotnet10-upgrade-mssql-db=<new image> -n dotnet10-upgrade-mssql-db`; watch with `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/dotnet10-upgrade-mssql-db -n dotnet10-upgrade-mssql-db`; history with `kubectl rollout history`.

## 9. Windows containers on Kubernetes: limits

Windows containers run only on Windows nodes (hence the `kubernetes.io/os: windows` nodeSelector). Images are large, start slowly, and the host OS version must match the image. CPU/memory limits behave differently from Linux, there is no privileged mode, and the pod's `securityContext` options are limited. A cluster needs at least one Linux node for system components.

## 10. .NET notes

- Project: .NET Framework 4.7 web application (`ContosoUniversity.csproj`, MSBuild, packages.config), solution `ContosoUniversity.sln`. There is no `global.json`.
- The Dockerfile restores with `nuget restore`, and publishes with MSBuild (`DeployOnBuild`, `WebPublishMethod=FileSystem`) to `C:\app\publish`, then copies it to `C:\inetpub\wwwroot` in the aspnet:4.7.2 image, which serves it through IIS on port 80.
- The build image is .NET Framework 4.8 SDK (LTSC 2022); the project targets 4.7, which the 4.7.2 runtime image runs.
- Entity Framework migrations are in `Migrations/`; the container does not run them.
