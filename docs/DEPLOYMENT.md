# Defender-1 (ContosoUniversity) deployment guide for AWS EKS

Defender-1 is an ASP.NET MVC 5 application (Entity Framework 6, Razor views, Application Insights) on **.NET Framework 4.7**, built with MSBuild and hosted by **IIS**. It can only run in a **Windows container**, so on Kubernetes it runs on **Windows nodes** only.

## 1. Prerequisites and system requirements

- A Windows 10/11 Pro or Windows Server 2019/2022 host with Docker in **Windows containers** mode, to build and test the image. The build stage uses `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`, the runtime stage `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` (Windows Server 2019, LTSC 2019 family).
- **The host OS version must match the container OS version** (process isolation), or Hyper-V isolation must be used. Windows Server 2019 nodes (build 17763) run this image. The same holds for EKS Windows nodes: use the Windows Server 2019 Core node AMI.
- **Licensing**: Windows Server container images are covered by the Windows Server licence of the host. Check Microsoft's licensing terms before distributing images, and keep the image in a private registry (ECR).
- AWS CLI v2, `kubectl`, `eksctl`, Docker.
- IAM permissions for the user or role that deploys: `ecr:*` on the repository (GetAuthorizationToken, CreateRepository, DescribeRepositories, PutImage, InitiateLayerUpload, UploadLayerPart, CompleteLayerUpload, BatchCheckLayerAvailability), `eks:DescribeCluster`, and a mapping in the cluster's `aws-auth` ConfigMap or an EKS access entry that grants Kubernetes rights in the cluster.
- Disk space: Windows images are large (several GB); keep 30 GB free on the build host and the nodes.

## 2. Local setup with Docker Compose

```
set APPINSIGHTS_INSTRUMENTATIONKEY=<your key, may be a placeholder for a local test>
docker compose up --build
```

The application is then at http://localhost:8080/ and the health endpoint at http://localhost:8080/health. `docker-compose.yml` has the single `defender-1` service, maps host port 8080 to container port 80, and mounts `./logs` (IIS logs) and `./data` (the `App_Data` folder). No database is started: the application reaches its database through its own configuration (see section 6).

## 3. Build and push

Run both scripts from the repository root.

- Linux/macOS/Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

They ask for the registry (1 = AWS ECR, 2 = Docker Hub), then the details of the chosen one, then `IMAGE_TAG` (empty means `latest`). For ECR they log in with `aws ecr get-login-password`, create the repository if it is missing, and push `<account>.dkr.ecr.<region>.amazonaws.com/<repo>:<tag>`. The image name is `defender-1`. Windows images can only be built on a Windows host.

## 4. Kubernetes on AWS EKS

### 4.1 Cluster setup

Windows containers need a cluster with a **Windows node group** next to the Linux one (EKS itself needs a Linux group for system pods and the Windows support is enabled in the cluster's VPC resource controller):

```
eksctl create cluster --name my-cluster --region us-east-1 --nodes 2
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name windows-ng --node-ami-family WindowsServer2019CoreContainer --nodes 2 --node-type t3.large
```

Install the **AWS Load Balancer Controller** in the cluster, because `ingress.yaml` uses the `alb` ingress class.

### 4.2 Configure kubectl

```
aws eks update-kubeconfig --region <region> --name <cluster>
kubectl cluster-info
```

### 4.3 Deploy

`./scripts/deploy-image.sh` (or `scripts\deploy-image.bat`) asks for the AWS region, the cluster name and the image URI (with registry and tag), and the optional `APPINSIGHTS_INSTRUMENTATIONKEY`. It then configures kubectl, applies `namespace.yaml`, creates the Secret `defender-1-secrets`, fills `{{IMAGE_URI}}` and `{{NAMESPACE}}` into `deployment.yaml` (the `.sh` uses `sed -i.bak` and deletes the `.bak` copy), applies `deployment.yaml`, `service.yaml` and `ingress.yaml`, waits with `kubectl rollout status deployment/defender-1 -n defender-1`, and prints `kubectl get pods,svc,ingress -n defender-1`. The script edits `deployment.yaml` in place: restore the placeholder (for example from version control) before a second run.

### 4.4 The manifests

| File | What it holds |
| --- | --- |
| `kubernetes/namespace.yaml` | Namespace `defender-1`, label `name: defender-1`. |
| `kubernetes/deployment.yaml` | Deployment `defender-1`, 2 replicas, `nodeSelector: kubernetes.io/os: windows`, container port 80, image `"{{IMAGE_URI}}"`, requests 250m CPU / 512Mi, limits 500m / 1Gi, liveness and readiness `httpGet /health` on port 80 (long initial delays because IIS and Windows containers start slowly), `APPINSIGHTS_INSTRUMENTATIONKEY` from the Secret `defender-1-secrets` (key `appinsights-instrumentation-key`, optional). |
| `kubernetes/service.yaml` | Service `defender-1-service`, ClusterIP, port 80 to container port 80. |
| `kubernetes/ingress.yaml` | Ingress `defender-1-ingress` with the ALB annotations `kubernetes.io/ingress.class: alb` and `alb.ingress.kubernetes.io/scheme: internet-facing`, host `defender-1.example.com`, path `/` to `defender-1-service:80`. Replace the host with your DNS name. |

### 4.5 Health endpoint

The application had no health endpoint, so `Controllers/HealthController.cs` was added: `GET /health` answers `{"status":"Healthy"}` from the start of the application. It does not touch the database, so a database outage does not restart the pods.

## 5. Troubleshooting

- **Pod Pending**: no Windows node, or the node group is missing. `kubectl describe pod` shows `didn't match Pod's node selector`. Add the Windows node group (section 4.1).
- **ImagePullBackOff / ErrImagePull**: wrong image URI, the ECR repository is in another region, or the node role lacks `AmazonEC2ContainerRegistryReadOnly`. Windows images are several GB: the first pull takes minutes.
- **Container fails to start, OS version mismatch** (`hcsshim ... incompatible`): the node's Windows build differs from the image's. Rebuild on, or use nodes of, the same Windows Server version.
- **CrashLoopBackOff / probe failures**: `kubectl logs -n defender-1 deploy/defender-1`; `kubectl describe pod`. Raise `initialDelaySeconds` if IIS needs longer.
- **Service issues**: `kubectl get endpoints -n defender-1`; empty endpoints mean the pods are not ready or the selector `app: defender-1` does not match.
- **Ingress problems**: `kubectl describe ingress -n defender-1`; check that the AWS Load Balancer Controller runs in `kube-system`, that the subnets carry the `kubernetes.io/role/elb` tag, and that the target health check path is `/health`.
- **Database errors**: see section 6.

## 6. Configuration and environment variables

| Variable | Use |
| --- | --- |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights key, read by the Application Insights Web SDK. A credential: stored in the Secret `defender-1-secrets`, never in an image or manifest. |

Important: the application's code holds **no connection string**. Entity Framework falls back to its default LocalDB factory (`mssqllocaldb` in `Web.config`), which does not exist in a container. Before a real deployment, give the application a SQL Server connection string named `ContosoUniversity.DAL.SchoolContext` in its configuration (for example a `connectionStrings` entry created from an environment variable at start-up, or a mounted configuration), pointing at an external SQL Server (for example Amazon RDS). This job did not change that, and no database is part of the deliverables.

Windows containers cannot bind a single file into a container, so configuration is mounted as a directory, or changed in the image through `Web.config` transforms.

## 7. Security considerations and best practices

- Keep credentials only in Kubernetes Secrets (or AWS Secrets Manager with the External Secrets Operator); never in `Web.config`, `ApplicationInsights.config` or an image layer.
- Use a private ECR repository with image scanning; Windows base images need regular patching, rebuild on every Patch Tuesday image.
- `ServiceMonitor` / IIS need an administrative container user; limit the pod's reach with network policies and avoid host mounts.
- Terminate TLS at the ALB (add `alb.ingress.kubernetes.io/certificate-arn` and `listen-ports`).
- `Web.config` has `<compilation debug="true">`; the `Web.Release.config` transform is not applied by this build. Set `debug="false"` for production.

## 8. Scaling and management

- Manual: `kubectl scale deployment/defender-1 -n defender-1 --replicas=4`.
- HPA: `kubectl autoscale deployment defender-1 -n defender-1 --cpu-percent=70 --min=2 --max=10` (needs metrics-server). The in-process session state of ASP.NET must not be used across replicas without a shared store.
- Rolling update: `kubectl set image deployment/defender-1 defender-1=<new image URI> -n defender-1` then `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/defender-1 -n defender-1`; history with `kubectl rollout history`.
- Node groups: `eksctl scale nodegroup --cluster <cluster> --name windows-ng --nodes 3`.

## 9. Limits of Windows containers on Kubernetes

Windows pods run only on Windows nodes (`kubernetes.io/os: windows`), the images are large and slow to pull, no privileged containers or host-network mode, a single container per pod is advised, the Windows node OS version must match the image, Windows nodes have fewer features (no Linux-only DaemonSets), and the pods cannot be run in the same node group as Linux pods.

## 10. .NET notes

- Runtime settings: IIS and the ASP.NET 4.x pipeline run the application; tune the application pool (recycling, `maxProcesses`, 32/64-bit) with `appcmd` in the Dockerfile or `Web.config`. The .NET Framework garbage collector is tuned through `<runtime><gcServer enabled="true"/></runtime>` in `Web.config`; keep the pod memory limit (1Gi) in mind.
- The base image is `mcr.microsoft.com/dotnet/framework/runtime:4.7.2`, which has no IIS; the Dockerfile adds IIS, ASP.NET and `ServiceMonitor.exe`, which relays the stop signal for a graceful shutdown. The environment settings `ASPNETCORE_*`, Kestrel and the Linux `8080` port do not apply: the container listens on port 80.
- Monitoring: Application Insights Web SDK 2.2 is already in the project; set its key through `APPINSIGHTS_INSTRUMENTATIONKEY`. Use CloudWatch Container Insights for the nodes.
- Security: add HTTPS redirection at the ALB, security headers (`<customHeaders>` in `system.webServer`), authentication and authorization (the application has none today: every page is public), restrict CORS, and configure data protection (a fixed `machineKey` shared by all replicas if forms authentication or view state are added).
- Image size: multi-stage build, no PDB files and no `Web.*.config` transform files in the final image, `.dockerignore` removes sources and build output from the context.
