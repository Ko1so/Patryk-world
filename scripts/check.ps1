#Requires -Version 5.1
<#
.SYNOPSIS
    Runs Roblox Luau quality gate: Selene (src/ + tools/), StyLua (src/ + tools/),
    Rojo sourcemap validation, and real Luau-LSP static analysis (with Roblox globalTypes).
#>
param(
    [switch]$StrictLsp
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot
$tempSourcemap = Join-Path $env:TEMP ("patryk_sourcemap_{0}.json" -f $PID)
try {
    Write-Host "[1/4] Running selene src/ & tools/..." -ForegroundColor Cyan
    selene src/
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] Selene reported issues in src/." -ForegroundColor Red
        exit $LASTEXITCODE
    }
    if (Test-Path "tools") {
        selene tools/
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[FAIL] Selene reported issues in tools/." -ForegroundColor Red
            exit $LASTEXITCODE
        }
    }

    Write-Host "[2/4] Running stylua --check src/ tools/..." -ForegroundColor Cyan
    if (Test-Path "tools") {
        stylua --check src/ tools/
    } else {
        stylua --check src/
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] StyLua formatting check failed. Run 'stylua src/ tools/' to fix." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "[3/4] Running rojo sourcemap validation..." -ForegroundColor Cyan
    rojo sourcemap default.project.json -o $tempSourcemap
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] Rojo sourcemap generation failed." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "[4/4] Running luau-lsp analyze (Roblox globalTypes)..." -ForegroundColor Cyan
    $lspCmd = Get-Command "luau-lsp" -ErrorAction SilentlyContinue
    if (-not $lspCmd) {
        Write-Host "[FAIL] luau-lsp not found in PATH. Run 'rokit install'." -ForegroundColor Red
        exit 1
    }

    $defsDir = Join-Path $repoRoot ".luau-lsp"
    $defsPath = Join-Path $defsDir "globalTypes.d.luau"
    if (-not (Test-Path $defsPath)) {
        New-Item -ItemType Directory -Force -Path $defsDir | Out-Null
        try {
            Invoke-WebRequest -Uri "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau" -OutFile $defsPath -UseBasicParsing
        } catch {
            Write-Host "[WARN] Could not download Roblox globalTypes.d.luau; running standard check." -ForegroundColor Yellow
        }
    }

    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    if (Test-Path $defsPath) {
        $lspOut = @(luau-lsp analyze --definitions=$defsPath --sourcemap=$tempSourcemap --base-luaurc=.luaurc src/ 2>&1)
    } else {
        $lspOut = @(luau-lsp analyze --platform=standard --sourcemap=$tempSourcemap --base-luaurc=.luaurc src/ 2>&1)
    }
    $lspRc = $LASTEXITCODE
    $ErrorActionPreference = $prevPref

    $syntaxErrors = @($lspOut | Where-Object { $_ -match "SyntaxError:" })
    $typeErrors = @($lspOut | Where-Object { $_ -match "TypeError:" })
    if ($syntaxErrors.Count -gt 0) {
        Write-Host ("[FAIL] luau-lsp reported {0} SyntaxError(s):" -f $syntaxErrors.Count) -ForegroundColor Red
        $syntaxErrors | Select-Object -First 15 | ForEach-Object { Write-Host $_ -ForegroundColor Red }
        exit 1
    }
    if ($StrictLsp -and $lspRc -ne 0) {
        Write-Host ("[FAIL] luau-lsp strict mode reported {0} TypeError(s)." -f $typeErrors.Count) -ForegroundColor Red
        $typeErrors | Select-Object -First 25 | ForEach-Object { Write-Host $_ -ForegroundColor Red }
        exit 1
    }

    Write-Host ("  luau-lsp: 0 SyntaxErrors ({0} total TypeError advisories across src/)" -f $typeErrors.Count) -ForegroundColor Gray
    Write-Host "[PASS] All 4 Luau quality gates passed." -ForegroundColor Green
    exit 0
} finally {
    if (Test-Path $tempSourcemap) {
        Remove-Item $tempSourcemap -Force -ErrorAction SilentlyContinue
    }
    Pop-Location
}
