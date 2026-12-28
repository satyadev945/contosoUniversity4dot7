# dotnet-mssql-mono: containerization and deployment on AWS EKS

dotnet-mssql-mono is the ContosoUniversity sample: an ASP.NET MVC 5 application on **.NET Framework 4.7** (Entity Framework 6, SQL Server), built with MSBuild and hosted by IIS. It is containerized as a **Windows container**.

## 1. Prerequisites and system requirements

- A Windows host (Windows Server 2019 or Windows 10/11 with Docker in **Windows containers** mode) to build and run the image. Linux and macOS cannot build or run Windows images.
- Docker (Windows containers), 8 GB RAM or more, and about 20 GB of disk (the Windows Server Core base images are large).
- AWS CLI v2, kubectl, eksctl, and an AWS account (details in section 4).
- An external SQL Server that the application can reach. No database is part of these container files.

### Windows container notes

- Base images: build stage `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`; runtime stage `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (Windows Server Core **LTSC 2019**).
- The host OS version must match the image. Process-isolated Windows containers need a host with the same Windows Server build (LTSC 2019 for these images); otherwise use Hyper-V isolation locally. On EKS, use the Windows Server 2019 Core node AMI family.
- Licensing: Windows Server container images are covered by the Windows Server licence of the host. Check Microsoft's licensing terms before you run them in production.
- No HEALTHCHECK instruction and no health tools are in the image. The application has **no health endpoint** (none was added), so Kubernetes uses TCP probes on port 80.
- The application listens on port 80 in IIS. Windows images keep port 80.
- The Dockerfile uses MSBuild with `DeployOnBuild` and the FileSystem publish method; the output (`C:\app\publish`) is copied to `C:\inetpub\wwwroot`.

## 2. Local setup with Docker Compose

```
set DB_USER=sa
set DB_PASSWORD=<your password>
set DB_SERVER=<sql server host>
set DB_NAME=ContosoUniversity
docker compose up --build
```

Then open http://localhost:8080. The compose file has one service (`dotnet-mssql-mono`), maps host port 8080 to container port 80, and mounts `./config` (configuration) and the `app-data` volume (data). `DB_USER` and `DB_PASSWORD` are required and are taken from your shell, never written in the file.

## 3. Build and push

Run from the repository root, on a Windows host:

- `scripts/build-push.sh` (Git Bash or WSL on Windows) or `scripts\build-push.bat`.
- Both ask for the registry (1. AWS ECR, 2. Docker Hub), then the details of the chosen one, then `IMAGE_TAG` (empty means `latest`). They run `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, log in and push.
- For ECR they log in with `aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY_URL` and create the repository if it is missing.
- The image name is `dotnet-mssql-mono`.

## 4. AWS EKS deployment

### Prerequisites

- AWS CLI v2 configured (`aws configure` or SSO), kubectl, eksctl.
- IAM permissions: ECR (create repository, push), `eks:DescribeCluster`, `eks:ListClusters`, and rights in the cluster (your IAM identity mapped in the cluster's access entries or `aws-auth`). For cluster creation, eksctl needs permissions for CloudFormation, EC2, IAM and EKS.

### Cluster setup

Windows containers on EKS need a Linux node group for the system pods and a **Windows node group** for the application:

```
eksctl create cluster --name <cluster> --region <region> --nodegroup-name linux-ng --nodes 2
eksctl create nodegroup --cluster <cluster> --region <region> --name win-ng --node-ami-family WindowsServer2019CoreContainer --nodes 2 --node-type t3.xlarge
```

Windows support is enabled by default on current EKS versions. Install the **AWS Load Balancer Controller** (needed by the ingress), following the AWS documentation.

### kubectl configuration

```
aws eks update-kubeconfig --region <region> --name <cluster>
kubectl cluster-info
```

### Deploy

Run `scripts/deploy-image.sh` or `scripts\deploy-image.bat` from the repository root. They ask for the region, the cluster name, the image URI, DB_SERVER, DB_NAME, DB_USER and DB_PASSWORD, configure kubectl, create the Secret `dotnet-mssql-mono-secrets`, fill the `{{...}}` placeholders in `kubernetes/deployment.yaml`, apply the manifests in order, wait for the rollout and print the ingress address.

### The manifests

- `kubernetes/namespace.yaml`: Namespace `dotnet-mssql-mono` with the label `name: dotnet-mssql-mono`.
- `kubernetes/deployment.yaml`: Deployment `dotnet-mssql-mono`, 2 replicas, `nodeSelector: kubernetes.io/os: windows`, image `"{{IMAGE_URI}}"`, container port 80, env `DB_SERVER`, `DB_NAME`, `DB_USER` as placeholders, `DB_PASSWORD` from the Secret `dotnet-mssql-mono-secrets` (key `DB_PASSWORD`), requests 250m CPU / 512Mi, limits 500m CPU / 1Gi, and TCP liveness and readiness probes on port 80 with long start-up delays (IIS and Windows pods start slowly).
- `kubernetes/service.yaml`: ClusterIP Service `dotnet-mssql-mono-service`, port 80 to container port 80.
- `kubernetes/ingress.yaml`: Ingress `dotnet-mssql-mono-ingress` with `kubernetes.io/ingress.class: alb` and `alb.ingress.kubernetes.io/scheme: internet-facing`, host `dotnet-mssql-mono.example.com`, path `/` (Prefix) to the service on port 80. Change the host to your own DNS name.

### Limits of Windows containers on Kubernetes

- They run only on Windows nodes; Linux and Windows pods cannot share a node.
- Windows images are large, so the first pull is slow; the node's OS build must match the image (LTSC 2019).
- CPU and memory limits are less granular than on Linux; privileged containers and some Linux-only features do not exist. The 500m CPU limit is small for IIS: raise it if the site is slow.
- The cluster needs a Windows node pool, otherwise the pods stay Pending.

### Troubleshooting

- **Pods Pending**: `kubectl describe pod`; usually no Windows node, a taint without a toleration, or not enough CPU/memory.
- **ImagePullBackOff**: the node role lacks ECR read permission, the image URI or tag is wrong, or the image's Windows version does not match the node.
- **CrashLoopBackOff / not ready**: `kubectl logs`; IIS needs 30 to 90 seconds to start. Check the SQL Server address and credentials.
- **Service issues**: `kubectl get endpoints -n dotnet-mssql-mono`; no endpoints means the pods are not ready or the selector `app: dotnet-mssql-mono` does not match.
- **Ingress problems**: `kubectl describe ingress -n dotnet-mssql-mono`; check that the AWS Load Balancer Controller runs, the subnets are tagged for ALBs, and use the Host header `dotnet-mssql-mono.example.com`.
- **EKS access errors**: `Unauthorized` after `update-kubeconfig` means your IAM identity is not mapped in the cluster.

### Scaling and management

- Manual scale: `kubectl scale deployment/dotnet-mssql-mono --replicas=4 -n dotnet-mssql-mono`.
- HPA (needs the metrics server): `kubectl autoscale deployment dotnet-mssql-mono --cpu-percent=70 --min=2 --max=6 -n dotnet-mssql-mono`. Scale the Windows node group with `eksctl scale nodegroup` or the Cluster Autoscaler.
- Rolling update: set a new image with `kubectl set image deployment/dotnet-mssql-mono dotnet-mssql-mono=<new image> -n dotnet-mssql-mono`, then `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/dotnet-mssql-mono -n dotnet-mssql-mono`; history with `kubectl rollout history`.

## 5. Configuration management and environment variables

| Variable | Purpose | Source |
|---|---|---|
| `DB_SERVER` | SQL Server host | `{{DB_SERVER}}` placeholder |
| `DB_NAME` | database name | `{{DB_NAME}}` placeholder |
| `DB_USER` | SQL login | `{{DB_USER}}` placeholder |
| `DB_PASSWORD` | SQL password | Kubernetes Secret `dotnet-mssql-mono-secrets`, key `DB_PASSWORD` |

**Important:** as shipped, `Web.config` has no connection string, and Entity Framework falls back to `(localdb)\mssqllocaldb`, which does not exist in a container. The application code does not read the variables above. Before the image can use an external SQL Server you must provide a `connectionStrings` entry for `ContosoUniversity.DAL.SchoolContext` (for example a Web.config change or transform built from these values). This was outside this job, which changes no application source.

## 6. Security considerations and best practices

- Credentials are never written in the files: compose reads them from your shell, Kubernetes reads them from a Secret created at deploy time with `kubectl create secret generic`.
- `deploy-image.bat` reads the password with `set /p`, which shows it on screen; prefer the `.sh` script (hidden input) where you can.
- The deploy scripts edit `kubernetes/deployment.yaml` in place; do not commit the filled file. Restore it with your version control tool.
- Enable encryption of Secrets in EKS with a KMS key, restrict access with RBAC, and use ECR image scanning.
- `Web.config` has `debug="true"`; set it to false for production. The ingress is HTTP only: add an ACM certificate and the `alb.ingress.kubernetes.io/certificate-arn` annotation.
- Keep SQL Server reachable only from the cluster's private subnets and security groups.
- Patch the base images regularly.

## 7. .NET notes

- Project: `ContosoUniversity/ContosoUniversity.csproj` (old-style, ToolsVersion 15, TargetFrameworkVersion v4.7), solution `ContosoUniversity.sln`, NuGet via `packages.config`; the Dockerfile runs `nuget restore` before MSBuild.
- The build stage uses the 4.8 SDK image (it targets 4.7 and the 4.7.2 runtime runs it).
- The runtime is the job's base image `aspnet:4.7.2`; the app is not self-contained.
- Health endpoint: the application has none; none was added. Probes are TCP on port 80.
- `docker-compose.yml` mounts volumes for configuration and data.
