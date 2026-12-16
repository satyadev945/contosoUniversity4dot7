# Windows container for the ContosoUniversity ASP.NET MVC 5 application (msql-mono-4).
# .NET Framework 4.7 web application (System.Web, IIS), built with MSBuild.
# Windows containers need a Windows host whose OS version matches the base images.

# Build stage: .NET Framework SDK (MSBuild, NuGet, web targets)
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8 AS build
SHELL ["powershell", "-Command"]
WORKDIR /src

# Project files first, so the NuGet restore layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Source, then one MSBuild publish to a folder (it also builds the project)
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:SkipInvalidConfigurations=true /verbosity:minimal

# Runtime stage: the job's base image
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2 AS runtime
SHELL ["powershell", "-Command"]

# The runtime image has no web server: enable IIS and ASP.NET 4.x as Windows features
RUN Install-WindowsFeature -Name Web-Server, Web-Asp-Net45, Web-Mgmt-Console | Out-Null; Remove-Item -Recurse -Force C:\inetpub\wwwroot\*

WORKDIR /inetpub/wwwroot
COPY --from=build /app/publish/ ./

# IIS listens on port 80 in Windows containers
EXPOSE 80

# Start IIS and keep the container running while the World Wide Web service runs
ENTRYPOINT ["powershell", "-Command", "Start-Service W3SVC; while ((Get-Service W3SVC).Status -eq 'Running') { Start-Sleep -Seconds 5 }"]
