<#
.SYNOPSIS
    Bench wrapper for Cypraon ERP (Docker in WSL2).
    Running `bench` or `bench start` runs the whole project; other subcommands manage containers or forward to Frappe bench inside the backend container.
#>
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$BenchArgs
)

$ErrorActionPreference = "Stop"
$ErpDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$WslErpDir = "/mnt/f/CYPRAON_ERP"

$cmd = if ($BenchArgs -and $BenchArgs.Count -gt 0) { $BenchArgs[0] } else { "start" }

switch ($cmd) {
    "start" {
        & (Join-Path $ErpDir "start.ps1")
        exit $LASTEXITCODE
    }
    "stop" {
        & (Join-Path $ErpDir "stop.ps1")
        exit $LASTEXITCODE
    }
    "restart" {
        & (Join-Path $ErpDir "stop.ps1")
        & (Join-Path $ErpDir "start.ps1")
        exit $LASTEXITCODE
    }
    "status" {
        wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose ps --format 'table {{.Name}}\t{{.Status}}\t{{.Ports}}' && docker exec cypraon-erp-backend-1 bench flow-server status"
        exit $LASTEXITCODE
    }
    "logs" {
        $rest = if ($BenchArgs.Count -gt 1) { ($BenchArgs[1..($BenchArgs.Count - 1)] -join " ") } else { "" }
        wsl -d Ubuntu -u root -e bash -c "cd $WslErpDir && docker compose logs -f --tail 50 $rest"
        exit $LASTEXITCODE
    }
    default {
        $joined = ($BenchArgs | ForEach-Object { if ($_ -match '\s') { "'$_'" } else { $_ } }) -join " "
        $tty = if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) { "-it" } else { "-i" }
        wsl -d Ubuntu -u root -e bash -c "docker exec $tty cypraon-erp-backend-1 bench $joined"
        exit $LASTEXITCODE
    }
}
