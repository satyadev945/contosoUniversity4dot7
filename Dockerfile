# Dockerfile for ContosoUniversity - ASP.NET MVC 5 on .NET Framework 4.7
# Multi-stage Windows container build for AWS EKS
# Runtime stage uses mcr.microsoft.com/dotnet/framework/aspnet:4.7.2-windowservercore-ltsc2019
# (the aspnet image includes ASP.NET which the MVC 5 application requires; the
#  runtime-only image lacks ASP.NET and cannot serve this application)

# Build stage
FROM mcr.microsoft.com/dotnet/framework/sdk:4.7.2-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-Command"]

WORKDIR C:/src

# Copy project files first for layer caching
COPY ContosoUniversity/ContosoUniversity.csproj C:/src/ContosoUniversity/
COPY ContosoUniversity/packages.config C:/src/ContosoUniversity/

# Restore NuGet packages
RUN nuget restore C:/src/ContosoUniversity/ContosoUniversity.csproj

# Copy source code
COPY ContosoUniversity/ C:/src/ContosoUniversity/

# Build the project in Release mode
WORKDIR C:/src/ContosoUniversity
RUN msbuild ContosoUniversity.csproj /p:Configuration=Release /p:Platform=AnyCPU /m

# Runtime stage
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2-windowsservercore-ltsc2019 AS runtime
SHELL ["powershell", "-Command"]

# Set environment variables for production
ENV ASPNET_ENVIRONMENT=Production

# Configure .NET garbage collector for container memory limits
ENV COMPLUS_ThreadPool_ForceMinWorkerThreads=50

# Copy published application output to IIS web root
WORKDIR C:/inetpub/wwwroot
COPY --from=build C:/src/ContosoUniversity/bin/Release/ .

# Remove PDB and XML documentation files to reduce image size
RUN powershell -Command \
    "Get-ChildItem -Path 'C:/inetpub/wwwroot' -Recurse -Include *.pdb,*.xml -Force | Remove-Item -Force -ErrorAction SilentlyContinue"

# The application listens on port 80 (IIS default)
EXPOSE 80

# Graceful shutdown signal
STOPSIGNAL SIGTERM
