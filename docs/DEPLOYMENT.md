# Deployment guide: Retest-Msql-M-Mono-Cs -2 on AWS EKS

Retest-Msql-M-Mono-Cs -2 (the ContosoUniversity application) is an ASP.NET MVC 5 application with Entity Framework 6 on .NET Framework 4.7 (System.Web, IIS). It is containerized as a **Windows container** and deployed to Amazon EKS on **Windows nodes**.

## 1. Prerequisites and system requirements

- A Windows machine (Windows Server 2019/2022 or Windows 10/11 with Docker Desktop switched to **Windows containers**) to build the image. Linux and macOS hosts cannot build or run Windows images.
- The Windows version of the build host must match the image: the Dockerfile builds on `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019` and runs on `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (the job's base image, a Windows Server Core 2019 image on a 2019 host). **The host OS version of the build machine and of the EKS Windows nodes must match this image (Windows Server 2019, LTSC 2019).**
- Windows Server container images are subject to Microsoft's licensing terms for Windows containers: check that your Windows licensing covers the hosts and nodes that run them (EKS Windows nodes include the licence in the AMI price).
- AWS CLI v2, `kubectl` (within one minor version of the cluster), `eksctl`, Docker.
- IAM permissions: `ecr:*` on the repository (`GetAuthorizationToken`, `CreateRepository`, `DescribeRepositories`, `PutImage`, `InitiateLayerUpload`, `UploadLayerPart`, `CompleteLayerUpload`, `BatchCheckLayerAvailability`), `eks:DescribeCluster`, and a mapping of your IAM identity in the cluster (`aws-auth` ConfigMap or EKS access entries) with rights on the `retest-msql-m-mono-cs-2` namespace.
- Memory: the images are large (several GB). Allow 20 GB free disk for the build and for each node.

## 2. Local setup with Docker Compose

```
set APPINSIGHTS_INSTRUMENTATIONKEY=<your key, or a placeholder value>
docker compose up --build
```

The application listens on port 80 in the container and on http://localhost:8080 on the host (IIS image: port 80, not 8080). `docker-compose.yml` has one service, the application. It mounts `./logs` and `./app-data` and takes `APPINSIGHTS_INSTRUMENTATIONKEY` from the shell (compose stops when it is not set). SQL Server is not part of the compose file: the application reaches it through its connection string (see section 6).

Health check: `GET /health` answers `{"status":"Healthy"}`.

## 3. Build and push

Run from the repository root:

- Linux/macOS shell or Git Bash: `scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

The scripts ask for the registry (1. AWS ECR, 2. Docker Hub), then only that registry's details (for ECR: region, account ID, repository), then `IMAGE_TAG` (empty means `latest`). They build with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, log in (`aws ecr get-login-password ... | docker login --username AWS --password-stdin`), create the ECR repository when it is missing, and push. Docker must be in Windows containers mode.

### The Dockerfile

- Build stage: `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`. `nuget restore` runs first (cached layer), then `msbuild` publishes the web application to `C:\publish` (`WebPublishMethod=FileSystem`) without debug symbols. The project is a classic MSBuild project, so `dotnet publish` is not used.
- Runtime stage: `FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (IIS + ASP.NET). The published files go to `C:\inetpub\wwwroot`; `.pdb` files and the `Web.Debug.config`/`Web.Release.config` transforms are removed. The entry point of the base image, `ServiceMonitor.exe`, runs IIS, keeps the container alive and stops it on a shutdown signal.
- Port 80 (IIS). `ASPNETCORE_ENVIRONMENT=Production` is set although the Framework application does not read it.
- No HEALTHCHECK instruction: Kubernetes probes `/health`. No package manager is used in the runtime stage.
- Windows containers have no non-root user for IIS (the app pool identity runs inside the container, which is isolated by the container boundary); see the security section.

## 4. Deployment to AWS EKS

### Cluster setup

The cluster needs a **Windows node group** (Windows containers run only on Windows nodes) and a Linux node group for the system pods (CoreDNS, the AWS Load Balancer Controller).

```
eksctl create cluster --name my-cluster --region us-east-1 --nodegroup-name linux-ng --nodes 2
eksctl utils install-vpc-controllers --cluster my-cluster --region us-east-1 --approve   # Windows support, on clusters that need it
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name windows-ng --node-ami-family WindowsServer2019FullContainer --nodes 2 --node-type m5.xlarge
```

Install the AWS Load Balancer Controller (needed by the ingress annotations `kubernetes.io/ingress.class: alb`).

### kubectl configuration

```
aws eks update-kubeconfig --region us-east-1 --name my-cluster
kubectl cluster-info
kubectl get nodes -L kubernetes.io/os
```

### Deploying

`scripts/deploy-image.sh` (or `scripts\deploy-image.bat`) asks for the AWS region, the EKS cluster name, the image URI (full path with registry and tag), `ASPNETCORE_ENVIRONMENT` and (without echo) `APPINSIGHTS_INSTRUMENTATIONKEY`. It then configures kubectl, checks `kubectl cluster-info`, applies `namespace.yaml`, creates the Secret `retest-msql-m-mono-cs-2-secrets`, fills in the placeholders of `deployment.yaml` (and restores the file with its placeholders afterwards), applies deployment, service and ingress in that order, waits with `kubectl rollout status`, and prints the pods, service, ingress and the application URL.

### The manifests

- `kubernetes/namespace.yaml`: the namespace `retest-msql-m-mono-cs-2` with the label `name`.
- `kubernetes/deployment.yaml`: Deployment `retest-msql-m-mono-cs-2`, 2 replicas, `nodeSelector: kubernetes.io/os: windows`, the container on port 80 with `image: "{{IMAGE_URI}}"`, resources (requests 250m / 512Mi, limits 500m / 1Gi), env (`ASPNETCORE_ENVIRONMENT`, and `APPINSIGHTS_INSTRUMENTATIONKEY` from the Secret), and liveness/readiness probes on `GET /health` with long start-up delays (IIS and the first request take time on Windows).
- `kubernetes/service.yaml`: `retest-msql-m-mono-cs-2-service`, ClusterIP, port 80 to container port 80.
- `kubernetes/ingress.yaml`: `retest-msql-m-mono-cs-2-ingress`, AWS Load Balancer Controller annotations (`alb`, `internet-facing`, `target-type: ip`, health check path `/health`), host `retest-msql-m-mono-cs-2.example.com`, path `/` to the service on port 80. Change the host to your domain.

Note: the memory limit of 1Gi is the job's default; Windows containers with IIS and EF usually need more, so raise it if pods are OOM-killed.

### Limits of Windows containers on Kubernetes

- Windows pods only run on Windows nodes; the pod must have the `kubernetes.io/os: windows` selector (set in the Deployment) and the node OS version must match the image.
- Images are several GB: first pulls are slow; `imagePullPolicy` IfNotPresent (default for tagged images) avoids repeated pulls.
- No privileged containers, no Linux-only features; resource limits are less precise than on Linux; the nodes cost more and start slower.
- Pod start-up is slow (IIS), hence the probes' delays.

## 5. Troubleshooting

### Pod failures
- `kubectl get pods -n retest-msql-m-mono-cs-2`, `kubectl describe pod <pod> -n retest-msql-m-mono-cs-2`.
- `Pending` with "didn't match Pod's node affinity/selector": there is no Windows node; add a Windows node group.
- `ImagePullBackOff`: wrong image URI, or the node role lacks `AmazonEC2ContainerRegistryReadOnly`. A Windows version mismatch between image and node also fails with an "operating system version" error: rebuild on the node's Windows version.
- `CrashLoopBackOff` or failing probes: `kubectl logs <pod> -n retest-msql-m-mono-cs-2`; raise the probes' `initialDelaySeconds`.
- `OOMKilled`: raise the memory limit.

### Service issues
- `kubectl get endpoints -n retest-msql-m-mono-cs-2` must list the pod IPs; empty endpoints mean the pods are not ready (the readiness probe on `/health` fails) or the selector `app: retest-msql-m-mono-cs-2` does not match.
- Test from inside the cluster: `kubectl run curl --rm -it --image=curlimages/curl -- curl http://retest-msql-m-mono-cs-2-service.retest-msql-m-mono-cs-2/health` (on a Linux node).

### Ingress problems
- `kubectl describe ingress retest-msql-m-mono-cs-2-ingress -n retest-msql-m-mono-cs-2`; no ADDRESS means the AWS Load Balancer Controller is missing or lacks IAM permissions (`kubectl logs -n kube-system deployment/aws-load-balancer-controller`).
- The ALB target group health check uses `/health`; unhealthy targets mean the pod is not ready or the security groups block the ALB to the pods.
- The host rule needs a DNS record for your host that points to the ALB.

### EKS
- `error: You must be logged in to the server`: your IAM identity is not mapped; re-run `aws eks update-kubeconfig`, check `aws sts get-caller-identity` and the `aws-auth` ConfigMap or access entries.
- Windows nodes not joining: check the VPC resource controller and the Windows node group's role.

## 6. Configuration management and environment variables

| Variable | Purpose | Where |
|---|---|---|
| `ASPNETCORE_ENVIRONMENT` | Production marker (not read by .NET Framework code) | Dockerfile, compose, Deployment (`{{ASPNETCORE_ENVIRONMENT}}`) |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights key | Compose (from the shell), Secret `retest-msql-m-mono-cs-2-secrets` |

- Application settings live in `Web.config` (`appSettings`: framework flags such as `webpages:Enabled`, `ClientValidationEnabled`); they are not environment-specific.
- **Database:** the application defines no connection string: Entity Framework falls back to its default connection factory (`mssqllocaldb`, SQL Server LocalDB), which does not exist in a container. Before deploying, provide a `connectionStrings` entry named `SchoolContext` for your SQL Server (for example through a mounted/overridden configuration file or a code change to read it from the environment), keep the password out of the image, and store it in the Secret. This was not changed here because it is not a blocker of the analysis.
- Secrets are never written in the manifests: the deploy scripts create `retest-msql-m-mono-cs-2-secrets` from your input. Do not commit secret values.

## 7. Security considerations and best practices

- Never put credentials in `Web.config`, the image or the manifests; use the Secret (or AWS Secrets Manager with the External Secrets Operator).
- The IIS container runs in an isolated Windows container; there is no supported non-root user for IIS images. Limit the pod with network policies and keep the node IAM role minimal; use IRSA (supported on Windows nodes with limits) for AWS access.
- Terminate TLS at the ALB (add `alb.ingress.kubernetes.io/certificate-arn` and the `listen-ports` annotations for HTTPS and the redirect).
- Scan the ECR image (ECR scanning) and rebuild regularly: the Windows base image gets monthly patches.
- Keep `compilation debug="false"` for production: `Web.Release.config` removes `debug`, but the container build publishes the base `Web.config`; set `debug="false"` before a production release.

## 8. Scaling and management

- Scale: `kubectl scale deployment/retest-msql-m-mono-cs-2 -n retest-msql-m-mono-cs-2 --replicas=3`.
- HPA: `kubectl autoscale deployment retest-msql-m-mono-cs-2 -n retest-msql-m-mono-cs-2 --cpu-percent=70 --min=2 --max=6` (needs the metrics server and node capacity: scale the Windows node group too, with the Cluster Autoscaler or Karpenter).
- Rolling updates: change the image (`kubectl set image deployment/retest-msql-m-mono-cs-2 retest-msql-m-mono-cs-2=<new image URI> -n retest-msql-m-mono-cs-2`) and follow `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/retest-msql-m-mono-cs-2 -n retest-msql-m-mono-cs-2`; history with `kubectl rollout history`.
- Session state: in-process ASP.NET session does not work across replicas; the application does not use session state today, but move it to a distributed store before using it.

## 9. .NET notes

- Runtime: .NET Framework 4.7 on IIS 10 (ASP.NET 4.x pipeline). Kestrel does not apply. Tune IIS through the app pool (`C:\Windows\System32\inetsrv\config\applicationHost.config` or a startup script): the number of worker processes, recycling, queue length.
- Garbage collector: use `<gcServer enabled="false"/>` / `<gcConcurrent>` in `Web.config` `runtime` section; the container's memory limit is visible to the .NET Framework 4.8 GC only partly, so size the limit generously.
- Monitoring: Application Insights (SDK 2.2 in the project); set `APPINSIGHTS_INSTRUMENTATIONKEY` (the `ApplicationInsights.config` holds no key). Use CloudWatch Container Insights for the pods.
- Logs: IIS logs are under `C:\inetpub\logs` (mounted in compose); the application writes through `System.Diagnostics.Trace` and the EF interceptors.
- Culture and time zone: the container uses the image's defaults (en-US, UTC); change with `<globalization>` in `Web.config` or `tzutil /s` in the Dockerfile.
- Security: HTTPS redirection and security headers (`X-Content-Type-Options`, `X-Frame-Options`, HSTS) can be added in `Web.config` `system.webServer/httpProtocol/customHeaders` and the URL Rewrite module (or at the ALB); the application has no authentication, authorization, CORS or data protection configuration today: add them before exposing sensitive data. Machine keys must be shared across replicas if forms authentication or view state is introduced.
- Health: `GET /health` (HealthController, route `health`) answers `{"status":"Healthy"}` and does not touch the database.
- Blockers: the analysis asked for a migration to ASP.NET Core on Linux (rules cz-dotnet-1023, 1025) and the move of `Views/Web.config` settings (cz-dotnet-1036); these were **not** done (see the transformation report): the application stays on .NET Framework in Windows containers.
