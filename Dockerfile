# Windows container for the ContosoUniversity ASP.NET MVC 5 application (.NET Framework 4.7, hosted in IIS).
# Windows Server 2019 (LTSC 2019) images: the host (EKS Windows node) OS version must match.

# ---- Build stage: .NET Framework SDK with MSBuild and NuGet ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Restore the NuGet packages first so that this layer is cached until packages.config changes
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder with one MSBuild call
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:/app/publish /p:DeleteExistingFiles=true /p:VisualStudioVersion=17.0 /verbosity:minimal

# ---- Runtime stage: the job's base image, with IIS and ASP.NET added ----
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2 AS runtime
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# The runtime image has no IIS: add IIS, ASP.NET 4.x and the IIS service monitor that keeps w3svc in the foreground
RUN Add-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45; \
    Remove-Item -Recurse -Force C:\inetpub\wwwroot\*; \
    Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe

WORKDIR /inetpub/wwwroot
COPY --from=build /app/publish/ ./

# IIS serves on port 80 (Windows image)
EXPOSE 80

ENTRYPOINT ["C:\\ServiceMonitor.exe", "w3svc"]
