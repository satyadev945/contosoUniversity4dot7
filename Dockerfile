# escape=`
# Windows container for the ContosoUniversity ASP.NET MVC 5 (.NET Framework 4.7) application.
# Build and run it on a Windows Server host whose OS version matches the base images (see docs/DEPLOYMENT.md).

# ---- Build stage: MSBuild, NuGet and the web publishing targets of the .NET Framework 4.8 SDK image ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Restore first, from the solution and project files only, so this layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln -PackagesDirectory packages

# Copy the source and publish the web application to a folder
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity\ContosoUniversity.csproj /nologo /m /p:Configuration=Release /p:Platform=AnyCPU /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:DeleteExistingFiles=true /p:publishUrl=C:\publish

# Remove what the image does not need: debug symbols, XML docs of the assemblies, config transforms
RUN Get-ChildItem -Path C:\publish\bin -Recurse -Include *.pdb,*.xml -File | Remove-Item -Force; `
    Get-ChildItem -Path C:\publish\* -Include Web.Debug.config,Web.Release.config -File | Remove-Item -Force

# ---- Runtime stage: the job's base image, with IIS and ASP.NET added ----
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2 AS runtime
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# The runtime image has no web server: add IIS and ASP.NET, and ServiceMonitor, the process that
# keeps the container alive while the IIS service (w3svc) runs and hands the environment to IIS
RUN Add-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45 | Out-Null; `
    Remove-Item -Recurse -Force C:\inetpub\wwwroot\*; `
    Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe

ENV ASPNETCORE_ENVIRONMENT=Production

WORKDIR /inetpub/wwwroot
COPY --from=build C:/publish/ ./
COPY docker/entrypoint.ps1 C:/entrypoint.ps1

# IIS listens on 80 in a Windows container
EXPOSE 80

# entrypoint.ps1 writes the SQL Server connection string from the environment into Web.config, then
# runs ServiceMonitor, which stops IIS cleanly when the container receives a stop signal
ENTRYPOINT ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\\entrypoint.ps1"]
