# escape=`
# Windows container for the ContosoUniversity ASP.NET MVC 5 application (.NET Framework 4.7, hosted by IIS).
# The build stage compiles and publishes the web application with MSBuild on the .NET Framework 4.8 SDK
# (Windows Server 2022, LTSC); the runtime stage is the job's base image, with IIS and ASP.NET added.

# ---- build stage ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Project files first, so that the NuGet restore layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln -PackagesDirectory C:\src\packages

# Source, then one publish of the web application to a folder
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity\ContosoUniversity.csproj /nologo /v:minimal /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\publish /p:DeleteExistingFiles=true; `
    Get-ChildItem -Path C:\publish -Recurse -Include *.pdb | Remove-Item -Force

# ---- runtime stage ----
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# IIS with ASP.NET, and the IIS ServiceMonitor that keeps the container tied to the w3svc service
RUN Install-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45; `
    Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe; `
    Remove-Item -Recurse -Force C:\inetpub\wwwroot\*

WORKDIR /inetpub/wwwroot
COPY --from=build /publish/ ./
COPY docker-entrypoint.ps1 C:/docker-entrypoint.ps1

EXPOSE 80

# Graceful shutdown: ServiceMonitor stops w3svc when the container receives the stop signal
ENTRYPOINT ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\\docker-entrypoint.ps1"]
