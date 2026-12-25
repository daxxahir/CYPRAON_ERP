<#
.SYNOPSIS
    Stops Cypraon ERP containers.
#>
$ErrorActionPreference = "Stop"

Write-Host "Stopping Cypraon ERP..." -ForegroundColor Yellow
wsl -d Ubuntu -u root -e bash -c "cd /mnt/f/CYPRAON_ERP && docker compose down"
Write-Host "Cypraon ERP stopped." -ForegroundColor Green
