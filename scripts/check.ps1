#Requires -Version 5.1
<#
.SYNOPSIS
    Runs Roblox Luau static analysis (Selene) and formatting checks (StyLua).
#>
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot
try {
    Write-Host "[1/2] Running selene src/..." -ForegroundColor Cyan
    selene src/
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] Selene reported issues." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "[2/2] Running stylua --check src/..." -ForegroundColor Cyan
    stylua --check src/
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] StyLua formatting check failed. Run 'stylua src/' to fix." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "[PASS] All Luau quality checks passed." -ForegroundColor Green
    exit 0
} finally {
    Pop-Location
}
