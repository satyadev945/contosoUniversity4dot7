# Windows container for the Defender-1 (ContosoUniversity) ASP.NET MVC 5 application on .NET Framework 4.7.
# Windows Server 2019 (LTSC 2019) family: the host OS build must match the container OS build.

# ---- Build stage: restore, build and publish the web application ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-NoProfile", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR C:/src

# Project files first, so the NuGet restore layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Source, then one MSBuild publish to a folder (no PDB debug symbols in the output)
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /nologo /verbosity:minimal /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\publish /p:DeleteExistingFiles=true /p:DebugSymbols=false /p:DebugType=none

# ---- Runtime stage: IIS hosting the published application ----
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2 AS runtime
SHELL ["powershell", "-NoProfile", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# The runtime image has no IIS: add IIS, ASP.NET 4.x and ServiceMonitor (keeps the container alive with w3svc and ends it when IIS stops)
RUN Add-WindowsFeature Web-Server; Add-WindowsFeature NET-Framework-45-ASPNET; Add-WindowsFeature Web-Asp-Net45; Remove-Item -Recurse C:\inetpub\wwwroot\*; Invoke-WebRequest -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe

WORKDIR C:/inetpub/wwwroot
COPY --from=build C:/publish/ ./

# Keep only what the application needs: no debug symbols, no Web.config transform files
RUN Get-ChildItem -Path C:\inetpub\wwwroot -Recurse -Include *.pdb,Web.Debug.config,Web.Release.config | Remove-Item -Force

EXPOSE 80
ENTRYPOINT ["C:\\ServiceMonitor.exe", "w3svc"]
