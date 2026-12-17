# Guía de despliegue de mssql-mono-cs en AWS EKS

Aplicación ASP.NET MVC 5 (Contoso University) sobre .NET Framework 4.7, con Entity Framework 6 y SQL Server, compilada con MSBuild y ejecutada en IIS dentro de un **contenedor Windows**.

## 1. Requisitos previos y del sistema

- Docker con **contenedores Windows** (Windows Server 2022 o Windows 10/11 en modo de contenedores Windows). Las imágenes Windows no se construyen en Linux ni en macOS.
- El host de construcción y los nodos del clúster deben usar una versión de Windows Server compatible con la imagen base. Las etapas usan la serie LTSC 2022 (`mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022` para compilar y `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` como imagen de ejecución). La versión del sistema operativo del host debe coincidir con la de la imagen (o usar aislamiento Hyper-V).
- Licencias: las imágenes de contenedor de Windows Server están sujetas a la licencia de Windows Server. Revise los términos de Microsoft antes de distribuirlas o ejecutarlas.
- AWS CLI v2, kubectl, eksctl y una cuenta de AWS.
- Un SQL Server accesible desde el clúster (servicio externo, no incluido aquí).

## 2. Análisis del proyecto

| Aspecto | Valor |
|---|---|
| Proyecto | `ContosoUniversity/ContosoUniversity.csproj` (MVC 5, `TargetFrameworkVersion` v4.7) |
| Compilación | MSBuild con `nuget restore` (paquetes en `packages.config`) |
| Arranque | `Global.asax` / `MvcApplication` en IIS |
| Puerto | 80 (IIS en Windows) |
| Endpoint de salud | **La aplicación no tiene** ninguno; no se añadió. Las sondas usan `tcpSocket` en el puerto 80 |
| Base de datos | `SchoolContext` (EF6). Sin cadena de conexión en `Web.config`, usa LocalDB (`mssqllocaldb`) por defecto, que no existe en el contenedor |
| Variables de entorno | El código no lee ninguna |

Carpeta de publicación: el Dockerfile publica con MSBuild (`DeployOnBuild`, `WebPublishMethod=FileSystem`) en la carpeta `C:\app\publish` y copia esa carpeta a `C:\inetpub\wwwroot` de la imagen `aspnet:4.7.2`. La imagen base de ejecución es la del trabajo; el framework 4.7 es compatible con ella, así que no se publica autocontenida.

## 3. Entorno local con Docker Compose

Ejecute `docker compose up --build`. La aplicación queda en el puerto 80 del equipo. `docker-compose.yml` define solo el servicio `mssql-mono-cs` con los volúmenes `./config` (configuración) y `mssql-mono-cs-data` (datos). No incluye SQL Server: debe proporcionarlo usted y configurar la cadena de conexión.

## 4. Construcción y publicación de la imagen

Desde la raíz del repositorio:

- Linux/macOS o Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

Los scripts piden el registro (1 = AWS ECR, 2 = Docker Hub), sus datos y `IMAGE_TAG` (vacío = `latest`). Para ECR inician sesión con la AWS CLI, crean el repositorio si no existe y suben la imagen `<registro>/mssql-mono-cs` con la etiqueta elegida.

## 5. AWS EKS

### 5.1 Requisitos de AWS

- AWS CLI, kubectl y eksctl instalados.
- Permisos IAM: `eks:DescribeCluster`, `eks:ListClusters`, permisos de ECR (`ecr:GetAuthorizationToken`, `ecr:BatchCheckLayerAvailability`, `ecr:PutImage`, `ecr:InitiateLayerUpload`, `ecr:UploadLayerPart`, `ecr:CompleteLayerUpload`, `ecr:CreateRepository`, `ecr:DescribeRepositories`) y acceso del usuario al clúster (entrada de acceso o `aws-auth`).

### 5.2 Clúster y nodos Windows

Los contenedores Windows solo se ejecutan en nodos Windows. El clúster necesita un grupo de nodos Windows; los nodos Linux alojan CoreDNS y el controlador de balanceador.

```bash
eksctl create cluster --name mi-cluster --region us-east-1 --nodes 2
eksctl create nodegroup --cluster mi-cluster --region us-east-1 --name windows-ng --node-ami-family WindowsServer2022CoreContainer --node-type m5.xlarge --nodes 2
```

Instale el **AWS Load Balancer Controller** (necesario para el Ingress `alb`) en los nodos Linux.

### 5.3 Configuración de kubectl

```bash
aws eks update-kubeconfig --region us-east-1 --name mi-cluster
kubectl cluster-info
```

### 5.4 Despliegue

- Linux/macOS: `./scripts/deploy-image.sh`
- Windows: `scripts\deploy-image.bat`

Piden región, nombre del clúster y URI completo de la imagen (registro, repositorio y etiqueta). Después configuran kubectl, comprueban el acceso al clúster, aplican en orden `namespace.yaml`, `deployment.yaml`, `service.yaml` e `ingress.yaml`, esperan a que termine el rollout del Deployment, muestran los pods, servicios e ingress del namespace y la dirección del ALB. Si algo falla, imprimen las instrucciones de rollback. El script sustituye `{{IMAGE_URI}}` y `{{NAMESPACE}}` y restaura `deployment.yaml` al terminar. Como la aplicación no tiene variables de entorno ni credenciales, no se crea ningún Secret `mssql-mono-cs-secrets`.

### 5.5 Los manifiestos

- `kubernetes/namespace.yaml`: Namespace `mssql-mono-cs` con la etiqueta `name: mssql-mono-cs`.
- `kubernetes/deployment.yaml`: 2 réplicas, `nodeSelector` `kubernetes.io/os: windows`, imagen con el marcador de URI, puerto 80, requests 250m/512Mi y limits 500m/1Gi, sondas `tcpSocket` al puerto 80 con retardos largos por el arranque de IIS.
- `kubernetes/service.yaml`: `mssql-mono-cs-service`, ClusterIP, puerto 80 a 80.
- `kubernetes/ingress.yaml`: `mssql-mono-cs-ingress` con las anotaciones del AWS Load Balancer Controller (clase `alb` y esquema `internet-facing`, más `target-type: ip`), host `mssql-mono-cs.example.com`, ruta `/` Prefix hacia el servicio en el puerto 80.

## 6. Configuración y variables de entorno

La aplicación no lee variables de entorno. La conexión a SQL Server se configura en el archivo Web.config (sección connectionStrings, con el nombre del contexto SchoolContext) y no está incluida en el código, por lo que **antes de desplegar debe proporcionarla** (por ejemplo con una transformación de Web.config en su proceso de compilación). Si añade variables, defínalas como marcadores entre llaves dobles, entre comillas, en deployment.yaml, y las credenciales con secretKeyRef del Secret `mssql-mono-cs-secrets`.

## 7. Seguridad y buenas prácticas

- No guarde contraseñas en la imagen, en el manifiesto ni en el repositorio; use Secrets de Kubernetes (idealmente con AWS Secrets Manager o cifrado KMS).
- Use un rol IAM de mínimo privilegio y active el escaneo de imágenes en ECR.
- Mantenga actualizadas las imágenes base de Windows (parches de seguridad).
- Web.config tiene la compilación en modo debug: desactívela en producción.
- Añada HTTPS en el ALB (anotaciones listen-ports y certificate-arn de ACM).

## 8. Solución de problemas

- **Pods en Pending**: no hay nodos Windows o falta el nodeSelector correcto. Use `kubectl describe pod`.
- **ImagePullBackOff**: URI incorrecto o nodos sin permiso de ECR. Verifique el rol de los nodos.
- **Error de versión del sistema operativo (hcsshim)**: la versión de Windows del nodo no coincide con la de la imagen.
- **CrashLoopBackOff o error 500**: falta la cadena de conexión a SQL Server o LocalDB no existe. Use `kubectl logs`.
- **Servicio sin endpoints**: revise `kubectl get endpoints -n mssql-mono-cs` y que el selector `app: mssql-mono-cs` coincida.
- **Ingress sin dirección**: el AWS Load Balancer Controller no está instalado o las subredes carecen de la etiqueta `kubernetes.io/role/elb`. Use `kubectl describe ingress`.

## 9. Escalado y gestión

```bash
kubectl scale deployment/mssql-mono-cs -n mssql-mono-cs --replicas=3
kubectl autoscale deployment mssql-mono-cs -n mssql-mono-cs --cpu-percent=70 --min=2 --max=6
kubectl set image deployment/mssql-mono-cs mssql-mono-cs=NUEVA_IMAGEN -n mssql-mono-cs
kubectl rollout history deployment/mssql-mono-cs -n mssql-mono-cs
kubectl rollout undo deployment/mssql-mono-cs -n mssql-mono-cs
eksctl scale nodegroup --cluster mi-cluster --name windows-ng --nodes 3 --region us-east-1
```

El HPA requiere metrics-server. `set image` produce una actualización gradual y `rollout undo` es el rollback.

## 10. Notas de .NET y límites de Windows en Kubernetes

- Las imágenes Windows son grandes (varios GB): la primera descarga en un nodo es lenta.
- Sin modo privilegiado ni muchas opciones de securityContext de Linux.
- Los nodos Windows no se mezclan con Linux en un mismo pod, y cada versión de Windows Server necesita su propio grupo de nodos.
- Los límites de CPU y memoria se aplican de forma distinta a Linux; IIS puede necesitar más de 1Gi bajo carga.
- La aplicación no tiene endpoint de salud, por eso las sondas usan tcpSocket.
- ECS Fargate (no usado aquí) exigiría runtimePlatform WINDOWS_SERVER_2022_CORE y cpu de al menos 1024.
