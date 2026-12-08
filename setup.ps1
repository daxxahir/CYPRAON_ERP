<#
.SYNOPSIS
    Builds and starts the unified Cypraon ERP (Phase 1 + Phase 2 combined in one image & stack)
    using native Docker Engine inside WSL2 Ubuntu (no Docker Desktop required).
#>
$ErrorActionPreference = "Stop"

$ErpDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$WslErpDir = "/mnt/f/CYPRAON_ERP"
$WslWhatsappDir = "/mnt/f/CYPRAON_ERP/apps/frappe_whatsapp"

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
$hasKeepAlive = Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" | Where-Object { $_.CommandLine -like "*sleep infinity*" }
if (-not $hasKeepAlive) {
    Start-Process -WindowStyle Hidden -FilePath "wsl.exe" -ArgumentList "-d", "Ubuntu", "-u", "root", "-e", "sleep", "infinity"
}
wsl -d Ubuntu -u root -e bash -c "systemctl start docker && docker info --format '{{.ServerVersion}}'"
if ($LASTEXITCODE -ne 0) {
    throw "Docker Engine inside WSL2 Ubuntu failed to start."
}

Write-Host "[2/4] Building unified Cypraon ERP image ($FullImage)..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "rm -rf /tmp/cypraon-erp-build && mkdir -p /tmp/cypraon-erp-build && cp $WslErpDir/Containerfile /tmp/cypraon-erp-build/Containerfile && cp -r $WslWhatsappDir /tmp/cypraon-erp-build/frappe_whatsapp && DOCKER_BUILDKIT=1 docker build --tag $FullImage --file /tmp/cypraon-erp-build/Containerfile /tmp/cypraon-erp-build"
if ($LASTEXITCODE -ne 0) {
    throw "Docker image build failed."
}

Write-Host "[3/4] Initializing database and site (avoiding worker deadlocks)..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose up -d create-site && docker compose logs -f create-site"
if ($LASTEXITCODE -ne 0) {
    throw "Site creation failed."
}

Write-Host "[4/4] Starting all Cypraon ERP services..." -ForegroundColor Cyan
wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose up -d && docker compose ps"
if ($LASTEXITCODE -ne 0) {
    throw "docker compose up failed."
}

Write-Host ""
Write-Host "Cypraon ERP (Phase 1 + Phase 2) is ready!" -ForegroundColor Green
Write-Host "URL      : http://cypraon.localhost:$HttpPort/desk" -ForegroundColor Green
Write-Host "CRM URL  : http://cypraon.localhost:$HttpPort/crm" -ForegroundColor Green
Write-Host "Username : Administrator" -ForegroundColor Green
Write-Host "Password : $($EnvVars['ADMIN_PASSWORD'])" -ForegroundColor Green
