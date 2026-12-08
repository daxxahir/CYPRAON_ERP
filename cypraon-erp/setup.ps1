<#
.SYNOPSIS
    Builds and starts the unified Cypraon ERP (Phase 1 + Phase 2 combined in one image & stack)
    using native Docker Engine inside WSL2 Ubuntu (no Docker Desktop required).
#>
$ErrorActionPreference = "Stop"

$ErpDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$WslErpDir = "/mnt/f/CYPRAON_ERP/cypraon-erp"
$WslWhatsappDir = "/mnt/f/CYPRAON_ERP/frappe_whatsapp-master/frappe_whatsapp-master"

# Load .env values
$EnvVars = @{}
Get-Content (Join-Path $ErpDir ".env") | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
        $EnvVars[$matches[1].Trim()] = $matches[2].Trim()
    }
}

$ImageName = if ($EnvVars["CUSTOM_IMAGE"]) { $EnvVars["CUSTOM_IMAGE"] } else { "cypraon-erp" }
$ImageTag = if ($EnvVars["CUSTOM_TAG"]) { $EnvVars["CUSTOM_TAG"] } else { "latest" }
$HttpPort = if ($EnvVars["HTTP_PORT"]) { $EnvVars["HTTP_PORT"] } else { "8081" }
$FullImage = "${ImageName}:${ImageTag}"

Write-Host "[1/4] Ensuring native Docker Engine is running in WSL2 (Ubuntu)..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "systemctl start docker && docker info --format '{{.ServerVersion}}'"
if ($LASTEXITCODE -ne 0) {
    throw "Docker Engine inside WSL2 Ubuntu failed to start."
}

Write-Host "[2/4] Building unified Cypraon ERP image ($FullImage)..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "rm -rf /tmp/cypraon-erp-build && mkdir -p /tmp/cypraon-erp-build && cp $WslErpDir/Containerfile /tmp/cypraon-erp-build/Containerfile && cp -r $WslWhatsappDir /tmp/cypraon-erp-build/frappe_whatsapp && DOCKER_BUILDKIT=1 docker build --tag $FullImage --file /tmp/cypraon-erp-build/Containerfile /tmp/cypraon-erp-build"
if ($LASTEXITCODE -ne 0) {
    throw "Docker image build failed."
}

Write-Host "[3/4] Starting unified Cypraon ERP containers..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose up -d"
if ($LASTEXITCODE -ne 0) {
    throw "docker compose up failed."
}

Write-Host "[4/4] Waiting for site creation..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose logs -f create-site"

Write-Host ""
Write-Host "Cypraon ERP (Phase 1 + Phase 2) is ready!" -ForegroundColor Green
Write-Host "URL      : http://localhost:$HttpPort" -ForegroundColor Green
Write-Host "Username : Administrator" -ForegroundColor Green
Write-Host "Password : $($EnvVars['ADMIN_PASSWORD'])" -ForegroundColor Green
