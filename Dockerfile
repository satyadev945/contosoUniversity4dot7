# escape=`
# Retest-Msql-M-Mono-Cs -2: ASP.NET MVC 5 / Entity Framework 6 on .NET Framework 4.7, hosted by IIS in a Windows container.
# Windows Server 2019 (LTSC 2019) is the Windows version: the Windows host or node must run the same Windows Server version.

# Build stage: .NET Framework SDK with MSBuild, NuGet and the web publishing targets
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
WORKDIR C:\src

# Restore NuGet packages first so that this layer is cached until packages.config changes
COPY ContosoUniversity.sln .
COPY ContosoUniversity\ContosoUniversity.csproj ContosoUniversity\
COPY ContosoUniversity\packages.config ContosoUniversity\
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder, without debug symbols
COPY ContosoUniversity\ ContosoUniversity\
RUN msbuild ContosoUniversity\ContosoUniversity.csproj /nologo /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:DeleteExistingFiles=true /p:publishUrl=C:\publish /p:DebugSymbols=false /p:DebugType=none /p:MvcBuildViews=false

# Runtime stage: IIS with ASP.NET, the job's base image
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS final
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR C:\inetpub\wwwroot

ENV ASPNETCORE_ENVIRONMENT=Production

# Copy only the published files, then remove debug symbols, XML docs and the Web.config transforms
COPY --from=build C:\publish\ .
RUN Get-ChildItem -Path C:\inetpub\wwwroot -Recurse -Include *.pdb,Web.Debug.config,Web.Release.config -ErrorAction SilentlyContinue | Remove-Item -Force

EXPOSE 80

# The base image's entry point, ServiceMonitor.exe, runs IIS (w3svc), keeps the container alive and stops it cleanly on a shutdown signal.
