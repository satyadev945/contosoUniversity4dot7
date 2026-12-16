# msql-mono-4 deployment guide (Windows container on AWS EKS)

msql-mono-4 is the ContosoUniversity application: an ASP.NET MVC 5 web application on .NET Framework 4.7 (System.Web, Entity Framework 6, hosted in IIS), built with MSBuild. It runs as a **Windows container**.

## 1. Prerequisites and system requirements

- Docker with **Windows containers** (Docker Desktop in Windows containers mode, or a Windows Server host with the container feature). The Dockerfile cannot be built on a Linux host.
- **Host OS version match.** A Windows container shares the host kernel, so the host (and the EKS Windows nodes) must run a Windows Server version compatible with the images. The images are `mcr.microsoft.com/dotnet/framework/sdk:4.8` (build) and `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` (run). Both are untagged by Windows version, so Docker pulls the variant that matches the build host. Use Windows Server 2022 (LTSC 2022) hosts and nodes where the 4.7.2 image is published for it, otherwise LTSC 2019. Build on the same Windows Server version as the nodes.
- **Licensing.** Windows Server container images are covered by the Microsoft license terms for Windows containers. Running them needs a licensed Windows host (EKS Windows nodes include the license in the instance price). Check the terms before you distribute the images.
- AWS CLI v2, kubectl, eksctl, and an AWS account.
- IAM permissions: `ecr:*` on the repository (create, push), `eks:DescribeCluster`, and an EKS access entry or `aws-auth` mapping for your IAM identity. To create a cluster with eksctl you also need EC2, IAM, CloudFormation and EKS permissions.
- Resources: Windows containers are large (several GB per image) and start slowly. A Windows node needs at least 2 vCPU and 4 GB of memory (for example `m5.large`).

## 2. Local setup with Docker Compose

```
docker compose up --build
```

The application is then at http://localhost:8080 (container port 80). `docker-compose.yml` has one service, `msql-mono-4`, with volumes for the IIS logs and `App_Data`. The application reads **no environment variables**, so compose sets none. There is no database service. The application's database comes from `Web.config`: it has no `connectionStrings` entry, so Entity Framework uses its default LocalDB connection factory (`mssqllocaldb`), which a container does not have. See section 9.

## 3. Build and push

Run both scripts from the repository root.

- Linux, macOS, Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

They ask for the registry (1. AWS ECR, 2. Docker Hub), the details of the chosen one, and the image tag (empty means `latest`). They run `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, log in (for ECR with `aws ecr get-login-password`), create the ECR repository if it is missing, and push. The image name is `msql-mono-4`. The build must run on a Windows host with Docker in Windows containers mode.

### The Dockerfile

- **Build stage:** `mcr.microsoft.com/dotnet/framework/sdk:4.8`. It copies the `.sln`, the `.csproj` and `packages.config`, runs `nuget restore`, copies the source, and publishes once with `msbuild` and `/p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish` (the web application's publish output; a web project has no `bin\Release\net48` folder).
- **Runtime stage:** `FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2`. This image has no IIS, so the Dockerfile enables the IIS and ASP.NET 4.x Windows features (`Install-WindowsFeature Web-Server, Web-Asp-Net45`), copies the published site to `C:\inetpub\wwwroot`, exposes port 80 and starts the W3SVC service. The application targets 4.7, which the 4.7.2 runtime runs (self-contained publishing does not exist for .NET Framework).
- No `HEALTHCHECK` is set. Windows containers run as an administrator account, which IIS needs, so there is no non-root user.

## 4. AWS EKS: cluster setup and kubectl

Windows containers on EKS need a **Windows managed node group** next to at least one Linux node group (for CoreDNS and the controllers).

```
eksctl create cluster --name my-cluster --region us-east-1 --nodegroup-name linux-ng --nodes 2
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name win-ng --node-ami-family WindowsServer2022CoreContainer --node-type m5.large --nodes 2
```

Enable Windows support on the cluster (on current EKS versions, set `enable-windows-ipam: "true"` in the ConfigMap `amazon-vpc-cni` in `kube-system`). Install the **AWS Load Balancer Controller** (needed for the ingress annotations) with its IAM policy and service account, on the Linux nodes.

Configure kubectl and check it:

```
aws eks update-kubeconfig --region us-east-1 --name my-cluster
kubectl cluster-info
kubectl get nodes -l kubernetes.io/os=windows
```

## 5. Deploy

Run `./scripts/deploy-image.sh` or `scripts\deploy-image.bat` from the repository root. They ask for the AWS region, the EKS cluster name and the image URI (full path with registry and tag, for example `123456789012.dkr.ecr.us-east-1.amazonaws.com/msql-mono-4:latest`). Then they configure kubectl with `aws eks update-kubeconfig`, run `kubectl cluster-info`, replace the `{{IMAGE_URI}}` (and `{{NAMESPACE}}`) placeholders in `kubernetes/deployment.yaml`, apply the four manifests in order, wait with `kubectl rollout status deployment/msql-mono-4 -n msql-mono-4`, show `kubectl get pods,svc,ingress -n msql-mono-4`, and print the application's URL from the ingress. The script edits `deployment.yaml` in place (the `.bak` copy is removed), so restore the placeholder from version control before the next run.

On a failed rollout the script prints the rollback commands (section 8).

### The manifests

- `kubernetes/namespace.yaml`: Namespace `msql-mono-4`, label `name: msql-mono-4`.
- `kubernetes/deployment.yaml`: Deployment `msql-mono-4`, 2 replicas, `nodeSelector: kubernetes.io/os: windows`, container port 80, image `"{{IMAGE_URI}}"`, requests 250m CPU and 512Mi, limits 500m CPU and 1Gi, and `tcpSocket` liveness and readiness probes on port 80 (long initial delays, as Windows containers start slowly).
- `kubernetes/service.yaml`: Service `msql-mono-4-service`, ClusterIP, port 80 to container port 80, selector `app: msql-mono-4`.
- `kubernetes/ingress.yaml`: Ingress `msql-mono-4-ingress` with the annotations `kubernetes.io/ingress.class: alb`, `alb.ingress.kubernetes.io/scheme: internet-facing` and `target-type: ip`, host `msql-mono-4.example.com`, path `/` (Prefix) to `msql-mono-4-service` port 80.

Change the host `msql-mono-4.example.com` to your own domain before production use.

## 6. Configuration and environment variables

The application reads no environment variable, and the container files hold no credential. Its configuration is `Web.config` (inside the image). Entity Framework uses a `SchoolContext` connection string or, as none is defined, LocalDB. `Web.config` is part of the application and was not changed, so pointing the container at SQL Server needs a `connectionStrings` entry named `SchoolContext` in the application's configuration (a change to the application, outside this job). If the application later reads variables, add a `"{{NAME}}"` placeholder under `env:` in `deployment.yaml`, and keep credentials in the Kubernetes Secret `msql-mono-4-secrets` (`valueFrom.secretKeyRef`), created with `kubectl create secret generic msql-mono-4-secrets -n msql-mono-4 --from-literal=KEY=value`.

## 7. Security considerations and best practices

- Keep credentials in Kubernetes Secrets (or AWS Secrets Manager), never in the image, the compose file or the manifests.
- `Web.config` has `compilation debug="true"`: use the Release transform and set it to false for production.
- The ingress is internet-facing over HTTP. Add an ACM certificate with `alb.ingress.kubernetes.io/certificate-arn` and `alb.ingress.kubernetes.io/listen-ports` for HTTPS.
- Use a private ECR repository, enable image scanning, pin image tags (not `latest`), and keep the Windows base images patched; rebuild when Microsoft publishes new ones.
- Restrict access with IAM roles for service accounts, security groups and network policies.

## 8. Troubleshooting, scaling and management

**Pod failures**

- `Pending`: no Windows node matches. Check `kubectl get nodes -l kubernetes.io/os=windows` and `kubectl describe pod`.
- `ImagePullBackOff`: wrong URI, or the node role lacks ECR read access (`AmazonEC2ContainerRegistryReadOnly`). A Windows version mismatch also fails ("no matching manifest" or hcsshim errors): rebuild on the nodes' Windows Server version.
- `CrashLoopBackOff` or failing probes: `kubectl logs`, `kubectl describe pod`. Windows images take minutes to pull and start, so raise `initialDelaySeconds` if needed.
- The application has **no health endpoint**, so the probes only check that IIS accepts TCP connections on port 80; an application error page is not detected.

**Service issues:** `kubectl get endpoints msql-mono-4-service -n msql-mono-4` must list pod IPs; check that the selector `app: msql-mono-4` matches the pod labels.

**Ingress problems:** `kubectl describe ingress msql-mono-4-ingress -n msql-mono-4`; check that the AWS Load Balancer Controller runs (`kubectl get pods -n kube-system`), that subnets carry the `kubernetes.io/role/elb` tag, and that the DNS record for the host points at the ALB.

**EKS issues:** `aws eks update-kubeconfig` followed by access errors means your IAM identity has no access entry; Windows nodes that do not join need Windows support enabled in the cluster.

**Scaling**

```
kubectl scale deployment/msql-mono-4 -n msql-mono-4 --replicas=3
kubectl autoscale deployment/msql-mono-4 -n msql-mono-4 --cpu-percent=70 --min=2 --max=6
eksctl scale nodegroup --cluster my-cluster --name win-ng --nodes 3
```

The HPA needs metrics-server. Scale the Windows node group too, or the new pods stay Pending.

**Rolling updates and rollbacks**

```
kubectl set image deployment/msql-mono-4 msql-mono-4=<new image URI> -n msql-mono-4
kubectl rollout status deployment/msql-mono-4 -n msql-mono-4
kubectl rollout history deployment/msql-mono-4 -n msql-mono-4
kubectl rollout undo deployment/msql-mono-4 -n msql-mono-4
```

## 9. .NET notes

- .NET Framework 4.7 web application (`ContosoUniversity.csproj`, ASP.NET MVC 5, EF 6.1.3, Application Insights). Startup is `Global.asax.cs`; there is no `Program.cs`.
- Port: IIS in a Windows container uses 80. The Dockerfile `EXPOSE`, the Service and the probes use it.
- Limits of Windows containers on Kubernetes: they run only on Windows nodes (`kubernetes.io/os: windows`), not on Linux nodes; no privileged containers; larger images and slower start; higher memory use than Linux (the 512Mi request is small for IIS and may need to be raised); fewer supported networking and storage features; Windows node pools cost more.
- Entity Framework: migrations exist in `Migrations/`; `SchoolContext` uses the default connection factory (LocalDB), which is not available in the container. A reachable SQL Server and a connection string in the application's configuration are needed before the application can serve database pages.
- The application has no health endpoint and none was added.
