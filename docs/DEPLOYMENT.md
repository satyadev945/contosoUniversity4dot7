# Deployment guide: Retest dotnet with mssql db (ContosoUniversity) on AWS EKS

The application is an ASP.NET MVC 5 web application (.NET Framework 4.7, Entity Framework 6, built with MSBuild, hosted in IIS) that stores its data in SQL Server. It runs as a **Windows container**, so it needs Windows nodes in the EKS cluster.

| Item | Value |
| --- | --- |
| Name used for every object | `retest-dotnet-with-mssql-db` |
| Build stage | `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019` |
| Runtime stage | `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (IIS) |
| Windows Server version | Windows Server 2019 (LTSC 2019) |
| Port | 80 (IIS in a Windows container) |
| Health endpoint | None. The application has none and none was added: the probes use a `tcpSocket` check on port 80 |

## 1. Prerequisites and system requirements

- A Windows machine (Windows 10/11 Pro or Windows Server) with Docker in **Windows-container mode** to build the image. Linux and macOS cannot build Windows images.
- The build host OS version must be compatible with the Windows Server 2019 base image (process isolation needs a matching build number; otherwise use Hyper-V isolation).
- At least 8 GB RAM and 40 GB free disk (the Windows base images are several GB).
- AWS CLI v2, `kubectl`, and `eksctl` (see section 4), and an AWS account with the IAM permissions listed there.
- An external SQL Server reachable from the cluster. It is not part of these files.
- Licensing: Windows Server container images are subject to the Microsoft licence terms for Windows containers. Running them needs properly licensed Windows hosts or Windows nodes.

## 2. Local setup with Docker Compose

`docker-compose.yml` has one service, `retest-dotnet-with-mssql-db`, with the port mapping `8080:80`, the environment variables and two named volumes (`iis-logs` for `C:\inetpub\logs`, `app-data` for `C:\inetpub\wwwroot\App_Data`). No database is started: point it at your SQL Server.

```powershell
$env:DB_SERVER = "sqlhost,1433"      # optional, default localhost,1433
$env:DB_NAME = "ContosoUniversity"   # optional
$env:DB_USER = "<sql user>"
$env:DB_PASSWORD = "<sql password>"
docker compose up --build
```

Then open `http://localhost:8080`. `DB_USER` and `DB_PASSWORD` are required (`${DB_PASSWORD:?set DB_PASSWORD}`): they are never written in a file.

### Database connection (read this before deploying)

The application's `Web.config` has **no `connectionStrings` entry**. Its `SchoolContext` therefore uses the Entity Framework default factory, LocalDB (`mssqllocaldb`), which does not exist in a container. The application code does not read `DB_SERVER`, `DB_NAME`, `DB_USER` or `DB_PASSWORD` either (no `GetEnvironmentVariable` call). These variables are passed to the container as the configuration values the deployment needs, but for the application to use them, **before deploying** you must do one of the following (this job did not change application source):

1. add a `<connectionStrings>` entry named `SchoolContext` to `Web.config` (for example through a `Web.Release.config` transform) and rebuild the image; or
2. change the application so that it builds its connection string from these variables.

Until then the pods start and answer on port 80, but database pages will fail.

## 3. Build and push

Both scripts run from the repository root, never change directory, and ask the same questions.

```bash
./scripts/build-push.sh          # Linux/macOS shell, Git Bash or WSL (needs a Docker that builds Windows images)
scripts\build-push.bat           # Windows
```

They ask for the registry (1. AWS ECR, 2. Docker Hub), then the details of the chosen one (AWS region and account ID, or Docker Hub user and password), then `IMAGE_TAG` (empty means `latest`). They build with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, log in (`aws ecr get-login-password ... | docker login --username AWS --password-stdin <registry>`), create the ECR repository when it is missing, and push. The image name and the tag are sanitized. The last line shows the full image URI to use for the deployment.

### The Dockerfile

1. Build stage (`sdk:4.8-windowsservercore-ltsc2019`): copies the `.sln`, `.csproj` and `packages.config`, runs `nuget restore`, copies the source, and runs one `msbuild` web publish (`DeployOnBuild`, `WebPublishMethod=FileSystem`) into `C:\app\publish`. A .NET Framework web application is built with MSBuild, not `dotnet publish`.
2. Runtime stage (`aspnet:4.7.2`): empties `C:\inetpub\wwwroot`, copies the published site there and exposes port 80. The base image's entry point (`ServiceMonitor.exe w3svc`) keeps IIS running. There is no `HEALTHCHECK` and no extra tool.

The project targets .NET Framework 4.7 and the runtime image is 4.7.2, which runs 4.7 applications.

## 4. AWS EKS: prerequisites, cluster setup and kubectl

### Prerequisites

- **AWS CLI v2**, configured with `aws configure` or SSO.
- **kubectl** within one minor version of the cluster.
- **eksctl** to create the cluster.
- **IAM permissions** for the deploying identity: `ecr:*` on the repository (create, push, `GetAuthorizationToken`), `eks:DescribeCluster`, `eks:ListClusters`, and, for eksctl, rights to create EKS, EC2, IAM roles and CloudFormation stacks. The identity must also be mapped in the cluster (EKS access entries or the `aws-auth` ConfigMap) with rights on the `retest-dotnet-with-mssql-db` namespace.
- The **AWS Load Balancer Controller** installed in the cluster (the ingress uses the `alb` class).

### Cluster with a Windows node group

Windows containers run only on Windows nodes. The cluster needs a Linux node group for the system pods and a **Windows Server 2019** node group (the host OS version must match the container base image):

```bash
eksctl create cluster --name my-cluster --region us-east-1 --nodes 2
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name win2019 \
  --node-ami-family WindowsServer2019CoreContainer --nodes 2 --node-type t3.large
```

Windows support is enabled by default on current EKS versions (the VPC resource controller). Then install the AWS Load Balancer Controller (Helm chart `eks/aws-load-balancer-controller`) following the AWS documentation.

### kubectl configuration

```bash
aws eks update-kubeconfig --region us-east-1 --name my-cluster
kubectl cluster-info
kubectl get nodes -L kubernetes.io/os
```

### Limits of Windows containers on Kubernetes

- Pods are scheduled only on Windows nodes (`nodeSelector: kubernetes.io/os: windows` in the deployment).
- The image must match the node OS version (Windows Server 2019 here); a mismatch fails the pod start.
- Images are large and pulled slowly; the first pod start can take several minutes, so the probes wait 60 to 90 seconds.
- No privileged containers, no Linux features, limited resource-limit semantics, and each node runs fewer pods than a Linux node.
- Windows nodes cost more and require Windows licensing (included in the Windows EC2 price).

## 5. Deploying to EKS

```bash
./scripts/deploy-image.sh        # or scripts\deploy-image.bat on Windows
```

The script asks for the AWS region, the cluster name and the full image URI. It then asks, for each variable, `Enter value for <variable> (or press Enter to skip)`: `DB_SERVER`, `DB_NAME` and `DB_USER`, and `DB_PASSWORD` without echo. It then:

1. runs `aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME` and `kubectl cluster-info`;
2. applies `kubernetes/namespace.yaml`;
3. creates the Secret `retest-dotnet-with-mssql-db-secrets` (keys `DB_USER`, `DB_PASSWORD`) with `kubectl create secret generic ... --dry-run=client -o yaml | kubectl apply -f -`;
4. replaces the `{{IMAGE_URI}}`, `{{NAMESPACE}}`, `{{DB_SERVER}}` and `{{DB_NAME}}` placeholders in `deployment.yaml` with `sed -i.bak 's|...|...|g'`, removes the `.bak` copy, and restores the template when it ends;
5. applies `deployment.yaml`, `service.yaml` and `ingress.yaml` in that order;
6. waits with `kubectl rollout status deployment/retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db`;
7. shows `kubectl get pods,svc,ingress -n retest-dotnet-with-mssql-db` and the load balancer address of the ingress.

On a failure it prints the rollback commands.

### The manifests

- `kubernetes/namespace.yaml`: the namespace `retest-dotnet-with-mssql-db`, label `name: retest-dotnet-with-mssql-db`.
- `kubernetes/deployment.yaml`: 2 replicas, the `nodeSelector` `kubernetes.io/os: windows`, one container on port 80 with the image `"{{IMAGE_URI}}"`, requests 250m CPU / 512Mi, limits 500m CPU / 1Gi, `DB_SERVER` and `DB_NAME` from placeholders, `DB_USER` and `DB_PASSWORD` from `secretKeyRef` of `retest-dotnet-with-mssql-db-secrets`, and `tcpSocket` liveness and readiness probes on port 80 (no health endpoint exists).
- `kubernetes/service.yaml`: `retest-dotnet-with-mssql-db-service`, ClusterIP, port 80 to container port 80, selector `app: retest-dotnet-with-mssql-db`.
- `kubernetes/ingress.yaml`: `retest-dotnet-with-mssql-db-ingress`, annotations `kubernetes.io/ingress.class: alb`, `alb.ingress.kubernetes.io/scheme: internet-facing` (plus `target-type: ip`, needed for a ClusterIP service); host `retest-dotnet-with-mssql-db.example.com`, path `/` (Prefix) to the service on port 80.

Replace `example.com` with your domain, and create a DNS record (CNAME) to the ALB address. For HTTPS add an ACM certificate annotation (`alb.ingress.kubernetes.io/certificate-arn`) and a 443 listener.

## 6. Configuration management and environment variables

| Variable | Source | Use |
| --- | --- | --- |
| `DB_SERVER` | placeholder, asked by the script | SQL Server host and port |
| `DB_NAME` | placeholder, asked by the script | database name |
| `DB_USER` | Secret key `DB_USER` | SQL login |
| `DB_PASSWORD` | Secret key `DB_PASSWORD` | SQL password |

See "Database connection" above: the application needs a code or `Web.config` change before it uses them. `Web.config` also holds `ApplicationInsights.config` settings (no instrumentation key is set).

## 7. Security considerations and best practices

- Credentials only live in the Kubernetes Secret and in the shell that runs compose. Never write them in a manifest, an image or a script. The deploy scripts read the password without echo.
- Secrets are only base64-encoded: enable EKS envelope encryption with KMS, or use AWS Secrets Manager with the Secrets Store CSI driver.
- Use a SQL login with the least rights, and restrict the database security group to the node security group.
- Keep the ECR repository private, turn on image scanning and use immutable tags (a version, not `latest`).
- Patch the Windows base images regularly: rebuild when new Windows updates are published.
- `Web.config` has `compilation debug="true"`; use a Release transform for production. Put TLS on the ALB.
- The container runs as the IIS app pool identity; Windows containers have no non-root user setting equivalent to Linux.

## 8. Troubleshooting

### Pod failures

```bash
kubectl get pods -n retest-dotnet-with-mssql-db -o wide
kubectl describe pod <pod> -n retest-dotnet-with-mssql-db
kubectl logs <pod> -n retest-dotnet-with-mssql-db
```

- `Pending` with a scheduling message: no Windows node, or the node group is not Windows Server 2019.
- `ImagePullBackOff`: wrong image URI, or the node role lacks `AmazonEC2ContainerRegistryReadOnly`.
- `CrashLoopBackOff` or failed probes: the image takes more than 60 to 90 seconds to start; raise `initialDelaySeconds`. A container OS version mismatch shows as a start error in `describe`.
- `CreateContainerConfigError`: the Secret `retest-dotnet-with-mssql-db-secrets` is missing.
- Database errors on pages: see "Database connection".

### Service issues

```bash
kubectl get endpoints retest-dotnet-with-mssql-db-service -n retest-dotnet-with-mssql-db
```

Empty endpoints mean no pod is Ready, or the selector `app: retest-dotnet-with-mssql-db` does not match.

### Ingress problems

```bash
kubectl describe ingress retest-dotnet-with-mssql-db-ingress -n retest-dotnet-with-mssql-db
kubectl logs -n kube-system deployment/aws-load-balancer-controller
```

No address: the AWS Load Balancer Controller is missing, or its IAM role or the subnet tags (`kubernetes.io/role/elb`) are wrong. 502/503 from the ALB: the pods are not Ready or the target group health check fails (the ALB checks `/`).

### EKS troubleshooting

- `aws eks update-kubeconfig` fails or `kubectl` is Unauthorized: check `aws sts get-caller-identity`, the region, and that the identity has an EKS access entry.
- Nodes not Ready: `kubectl describe node`, and the node group state in `eksctl get nodegroup --cluster my-cluster`.

## 9. Scaling and management

```bash
kubectl scale deployment/retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db --replicas=4
kubectl autoscale deployment retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db --cpu-percent=70 --min=2 --max=6
kubectl set image deployment/retest-dotnet-with-mssql-db retest-dotnet-with-mssql-db=<new image URI> -n retest-dotnet-with-mssql-db
kubectl rollout status deployment/retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db
kubectl rollout history deployment/retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db
kubectl rollout undo deployment/retest-dotnet-with-mssql-db -n retest-dotnet-with-mssql-db
```

- **HPA** needs the metrics server; it scales on CPU against the 250m request. Scale the Windows node group too (`eksctl scale nodegroup`) or use the Cluster Autoscaler or Karpenter.
- **Rolling updates** are the default Deployment strategy: new pods must pass the readiness probe before old pods stop; Windows pods start slowly, so allow time.
- **Rollbacks** with `kubectl rollout undo`, or to a revision with `--to-revision=N`.
- To remove everything: `kubectl delete namespace retest-dotnet-with-mssql-db`.

## 10. .NET notes

- Project: `ContosoUniversity.sln` and `ContosoUniversity/ContosoUniversity.csproj`, a web application project (not SDK-style), `TargetFrameworkVersion` v4.7, NuGet `packages.config`, entry point `Global.asax` (`MvcApplication`), Entity Framework 6 with migrations and the `SchoolInitializer`.
- There is no `global.json` and no Kestrel: IIS serves the application on port 80.
- No health endpoint exists and none was added.
- `launchSettings.json`, `bin/`, `obj/` and the markdown files are excluded from the build context by `.dockerignore`.
