<#
.SYNOPSIS
    Starts Cypraon ERP containers (like `bench start`) using native Docker inside WSL2.
#>
$ErrorActionPreference = "Stop"

$ErpDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$WslErpDir = "/mnt/f/CYPRAON_ERP"

$EnvVars = @{}
if (Test-Path (Join-Path $ErpDir ".env")) {
    Get-Content (Join-Path $ErpDir ".env") | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
            $EnvVars[$matches[1].Trim()] = $matches[2].Trim()
        }
    }
}
$HttpPort = if ($EnvVars["HTTP_PORT"]) { $EnvVars["HTTP_PORT"] } else { "8081" }

Write-Host "Starting Cypraon ERP..." -ForegroundColor Cyan

# Keep WSL2 alive in background so Windows does not auto-stop containers
$hasKeepAlive = Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" | Where-Object { $_.CommandLine -like "*sleep infinity*" }
if (-not $hasKeepAlive) {
    Start-Process -WindowStyle Hidden -FilePath "wsl.exe" -ArgumentList "-d", "Ubuntu", "-u", "root", "-e", "sleep", "infinity"
}

wsl -d Ubuntu -u root -e bash -c "systemctl start docker && cd $WslErpDir && docker compose up -d && docker compose ps --format 'table {{.Name}}\t{{.Status}}'"
if ($LASTEXITCODE -ne 0) {
    throw "Failed to start Cypraon ERP containers."
}

Write-Host "Waiting for web server (http://cypraon.localhost:$HttpPort) to be ready..." -ForegroundColor Cyan
for ($i = 0; $i -lt 20; $i++) {
    try {
        $resp = Invoke-WebRequest -UseBasicParsing -Uri "http://localhost:$HttpPort/login" -TimeoutSec 3
        if ($resp.StatusCode -eq 200) { break }
    } catch {}
    Start-Sleep -Seconds 2
}

Write-Host ""
Write-Host "Cypraon ERP is running!" -ForegroundColor Green
Write-Host "Desk / ERPNext : http://cypraon.localhost:$HttpPort/desk" -ForegroundColor Green
Write-Host "Frappe CRM     : http://cypraon.localhost:$HttpPort/crm" -ForegroundColor Green
