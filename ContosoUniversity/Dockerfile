# =============================================================================
# Dockerfile – ContosoUniversity ASP.NET Core 6.0 (Linux container)
# =============================================================================
# Rule cz-dotnet-1039: Missing Dockerfile for Web Forms Application
# Rule cz-dotnet-1040: Unoptimized Web Forms Container Image Size
#
# Multi-stage build strategy:
#   Stage 1 (build)   – SDK image compiles and publishes in Release mode.
#                        Release PropertyGroup in .csproj sets DebugSymbols=false
#                        and DebugType=none, so NO *.pdb files are emitted.
#   Stage 2 (runtime) – Minimal ASP.NET runtime image; only published output
#                        is copied (no source code, no PDB files, no SDK tools).
#
# The application has been migrated from ASP.NET MVC 5 / .NET Framework 4.7
# (Windows-only) to ASP.NET Core MVC on .NET 6.0 (Linux-compatible).
# This Dockerfile targets linux/amd64 and is suitable for deployment to an
# AKS Linux node pool with ACR integration.
#
# Build:
#   docker build -t contosouniversity:latest .
#
# Run (local):
#   docker run -p 8080:80 \
#     -e ConnectionStrings__SchoolContext="Server=${DB_HOST};Database=${DB_NAME};User Id=${DB_USER};Password=${DB_PASSWORD};" \
#     contosouniversity:latest
# =============================================================================

# ── Stage 1: Build ────────────────────────────────────────────────────────────
FROM mcr.microsoft.com/dotnet/sdk:6.0 AS build
WORKDIR /src

# Copy project file and restore dependencies (layer-cached)
COPY ["ContosoUniversity.csproj", "./"]
RUN dotnet restore "ContosoUniversity.csproj"

# Copy remaining source files and publish in Release mode.
# -c Release ensures DebugSymbols=false / DebugType=none (cz-dotnet-1040):
#   no *.pdb files are generated, reducing published output size.
COPY . .
RUN dotnet publish "ContosoUniversity.csproj" \
    -c Release \
    -o /app/publish \
    --no-restore \
    /p:DebugSymbols=false \
    /p:DebugType=none

# cz-dotnet-1040: Explicitly remove any residual PDB / source files from the
# publish output directory to guarantee a clean runtime image.
RUN find /app/publish -name "*.pdb" -delete && \
    find /app/publish -name "*.cs"  -delete && \
    find /app/publish -name "*.xml" -not -name "ContosoUniversity.xml" -delete || true

# ── Stage 2: Runtime ──────────────────────────────────────────────────────────
# Only the minimal ASP.NET runtime image is used – no SDK, no source code,
# no PDB files, no NuGet cache.  This is the core of the cz-dotnet-1040 fix.
FROM mcr.microsoft.com/dotnet/aspnet:6.0 AS runtime
WORKDIR /app

# Create a non-root user for security best practices
RUN addgroup --system appgroup && adduser --system --ingroup appgroup appuser

# Copy ONLY the published output from the build stage (no source, no PDB)
COPY --from=build /app/publish .

# Set ownership to non-root user
RUN chown -R appuser:appgroup /app

# Switch to non-root user
USER appuser

# Expose HTTP port
EXPOSE 80

# Environment variables – override at runtime via Kubernetes Secrets / ConfigMaps
# Database connection (injected via environment variable)
ENV ConnectionStrings__SchoolContext=""
ENV ASPNETCORE_ENVIRONMENT="Production"
ENV ASPNETCORE_URLS="http://+:80"

# Health-check: Kubernetes liveness/readiness probe target
# GET /health → 200 OK {"status":"Healthy","service":"ContosoUniversity"}
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD curl -f http://localhost:80/health || exit 1

ENTRYPOINT ["dotnet", "ContosoUniversity.dll"]
