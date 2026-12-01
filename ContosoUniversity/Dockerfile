# =============================================================================
# Dockerfile – ContosoUniversity ASP.NET Core 6.0 (Linux container)
# =============================================================================
# Multi-stage build strategy:
#   Stage 1 (build)   – SDK image compiles and publishes in Release mode.
#                        Release PropertyGroup in .csproj sets DebugSymbols=false
#                        and DebugType=none, so NO *.pdb files are emitted.
#   Stage 2 (runtime) – Explicit base image: mcr.microsoft.com/dotnet/framework/aspnet:4.7.2
#                        Only published output is copied (no source code, no PDB files, no SDK tools).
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
COPY ["ContosoUniversity/ContosoUniversity.csproj", "ContosoUniversity/"]
RUN dotnet restore "ContosoUniversity/ContosoUniversity.csproj"

# Copy remaining source files and publish in Release mode.
COPY . .
RUN dotnet publish "ContosoUniversity/ContosoUniversity.csproj" \
    -c Release \
    -o /app/publish \
    --no-restore \
    /p:DebugSymbols=false \
    /p:DebugType=none

# Remove any residual PDB / source files from the publish output directory
RUN find /app/publish -name "*.pdb" -delete && \
    find /app/publish -name "*.cs"  -delete || true

# ── Stage 2: Runtime ──────────────────────────────────────────────────────────
# Explicit base image as specified: mcr.microsoft.com/dotnet/framework/aspnet:4.7.2
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS runtime
WORKDIR /app

# Copy ONLY the published output from the build stage (no source, no PDB)
COPY --from=build /app/publish .

# Expose HTTP port
EXPOSE 80

# Environment variables – override at runtime via Kubernetes Secrets / ConfigMaps
ENV ConnectionStrings__SchoolContext=""
ENV ASPNETCORE_ENVIRONMENT="Production"
ENV ASPNETCORE_URLS="http://+:80"

ENTRYPOINT ["dotnet", "ContosoUniversity.dll"]
