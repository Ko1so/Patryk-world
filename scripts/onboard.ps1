#Requires -Version 5.1
<#
.SYNOPSIS
    Yhden komennon käyttöönotto tiimiläisille (Windows PowerShell).
    Asentaa ja varmistaa Roblox-työkaluketjun (Rokit), Antigravity MCP-palvelimet,
    Discord TeamSync -yhteyden sekä Luau-laatuportin (Selene + StyLua).
#>

$ErrorActionPreference = "Stop"

# Varmista UTF-8-tulostus Windows PowerShellissä
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {
    # Ohita jos konsolia ei ole kiinnitetty
}

$repoRoot = Split-Path -Parent $PSScriptRoot

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "  [OK]   $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "  [HUOM] $Message" -ForegroundColor Yellow
}

function Write-Fail {
    param([string]$Message)
    Write-Host "  [VIRHE] $Message" -ForegroundColor Red
}

function Write-Info {
    param([string]$Message)
    Write-Host "  [INFO] $Message" -ForegroundColor Gray
}

function Test-CommandWorks {
    param(
        [string]$CommandName,
        [string[]]$VersionArgs = @("--version")
    )
    $cmd = Get-Command $CommandName -ErrorAction SilentlyContinue
    if (-not $cmd) {
        return $null
    }
    try {
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $output = & $cmd.Source @VersionArgs 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prevPref
        if ($code -eq 0) {
            $firstLine = ($output | Select-Object -First 1)
            return [PSCustomObject]@{
                Name    = $CommandName
                Source  = $cmd.Source
                Version = if ($firstLine) { $firstLine.ToString().Trim() } else { "ok" }
            }
        }
    } catch {
        return $null
    }
    return $null
}

function Add-PathEntryIfExists {
    param([string]$DirPath)
    if (-not (Test-Path $DirPath)) {
        return
    }
    $parts = $env:PATH -split ";"
    if ($parts -notcontains $DirPath) {
        $env:PATH = "$DirPath;$env:PATH"
    }
}

Write-Host "============================================================" -ForegroundColor Magenta
Write-Host "  Roblox Studio + Antigravity + TeamSync — Tiimiasennus" -ForegroundColor Magenta
Write-Host "============================================================" -ForegroundColor Magenta
Write-Info "Projektikansio: $repoRoot"

Push-Location $repoRoot
$exitCode = 0
$scultaMissing = $false
$teamSyncWarning = $false

try {
    # ------------------------------------------------------------------
    # 1. Esivaatimusten tarkistus
    # ------------------------------------------------------------------
    Write-Step "1/6 Tarkistetaan esivaatimukset (git, node, npx, python, blender)"

    $missingCritical = @()

    $gitInfo = Test-CommandWorks -CommandName "git"
    if ($gitInfo) {
        Write-Ok "git löytyi ($($gitInfo.Version))"
    } else {
        Write-Fail "git puuttuu -> https://git-scm.com/downloads"
        $missingCritical += "git (https://git-scm.com/downloads)"
    }

    $nodeInfo = Test-CommandWorks -CommandName "node"
    if ($nodeInfo) {
        Write-Ok "node löytyi ($($nodeInfo.Version))"
    } else {
        Write-Fail "node puuttuu -> https://nodejs.org/ (asenna LTS-versio)"
        $missingCritical += "Node.js LTS (https://nodejs.org/)"
    }

    $npxInfo = Test-CommandWorks -CommandName "npx"
    if ($npxInfo) {
        Write-Ok "npx löytyi ($($npxInfo.Version))"
    } else {
        Write-Fail "npx puuttuu (tulee Node.js LTS -asennuksen mukana) -> https://nodejs.org/"
        $missingCritical += "npx / Node.js LTS (https://nodejs.org/)"
    }

    $pythonInfo = $null
    foreach ($candidate in @("python", "python3")) {
        $found = Test-CommandWorks -CommandName $candidate
        if ($found) {
            $pythonInfo = $found
            break
        }
    }
    if ($pythonInfo) {
        Write-Ok "$($pythonInfo.Name) löytyi ($($pythonInfo.Version))"
    } else {
        Write-Fail "python puuttuu -> https://www.python.org/downloads/ (valitse 'Add Python to PATH')"
        $missingCritical += "Python 3 (https://www.python.org/downloads/)"
    }

    # Valinnainen Blender
    $blenderInfo = Test-CommandWorks -CommandName "blender"
    if (-not $blenderInfo) {
        $blenderExe = Get-ChildItem -Path "C:\Program Files\Blender Foundation\*\blender.exe" -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending |
            Select-Object -First 1
        if ($blenderExe) {
            Write-Ok "blender löytyi ($($blenderExe.FullName))"
        } else {
            Write-Warn "blender puuttuu (valinnainen, tarvitaan vain 3D-mallien UV/PBR-viimeistelyyn) -> https://www.blender.org/download/"
        }
    } else {
        Write-Ok "blender löytyi ($($blenderInfo.Version))"
    }

    if ($missingCritical.Count -gt 0) {
        Write-Host ""
        Write-Fail "Asennus pysäytettiin, koska seuraavat kriittiset työkalut puuttuvat:"
        foreach ($item in $missingCritical) {
            Write-Host "    - $item" -ForegroundColor Red
        }
        Write-Host "  Asenna puuttuvat työkalut, avaa uusi terminaali ja aja tämä skripti uudelleen." -ForegroundColor Yellow
        exit 1
    }

    # ------------------------------------------------------------------
    # 2. Roblox-työkaluketju (Rokit)
    # ------------------------------------------------------------------
    Write-Step "2/6 Asennetaan / tarkistetaan Roblox-työkaluketju (Rokit)"

    $rokitBinDir = Join-Path $env:USERPROFILE ".rokit\bin"
    Add-PathEntryIfExists -DirPath $rokitBinDir

    $rokitInfo = Test-CommandWorks -CommandName "rokit"
    if (-not $rokitInfo) {
        Write-Warn "rokit puuttuu — asennetaan virallisella asennusskriptillä..."
        $installScript = Invoke-RestMethod -Uri "https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1"
        Invoke-Expression $installScript
        Add-PathEntryIfExists -DirPath $rokitBinDir

        $rokitInfo = Test-CommandWorks -CommandName "rokit"
        if (-not $rokitInfo) {
            Write-Fail "rokit-asennus ei tullut näkyviin PATHiin. Avaa uusi terminaali ja aja skripti uudelleen."
            exit 1
        }
        Write-Ok "rokit asennettu ($($rokitInfo.Version))"
    } else {
        Write-Ok "rokit löytyi ($($rokitInfo.Version))"
    }

    # Luota rokit.toml-tiedoston työkaluihin ja asenna lukitut versiot
    $rokitToml = Join-Path $repoRoot "rokit.toml"
    if (Test-Path $rokitToml) {
        $toolMatches = Select-String -Path $rokitToml -Pattern '^\s*[A-Za-z0-9_-]+\s*=\s*"([^"@]+)@'
        foreach ($m in $toolMatches) {
            $repoSlug = $m.Matches[0].Groups[1].Value
            if ($repoSlug) {
                $prevPref = $ErrorActionPreference
                $ErrorActionPreference = "Continue"
                & rokit trust $repoSlug 2>$null | Out-Null
                $ErrorActionPreference = $prevPref
            }
        }
    }

    Write-Info "Ajetaan 'rokit install' (rokit.toml-versiot)..."
    & rokit install
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "'rokit install' epäonnistui (exit code $LASTEXITCODE)."
        exit $LASTEXITCODE
    }
    Add-PathEntryIfExists -DirPath $rokitBinDir
    Write-Ok "Rokit-työkalut asennettu (Rojo, Selene, StyLua, Luau-LSP, Asphalt, Pesde)."

    # ------------------------------------------------------------------
    # 3. Antigravity MCP-palvelimet & Sculta
    # ------------------------------------------------------------------
    Write-Step "3/6 Tarkistetaan Antigravity MCP-palvelimet ja Sculta"

    $agyCmd = Get-Command "agy" -ErrorAction SilentlyContinue
    $geminiDir = Join-Path $env:USERPROFILE ".gemini"
    $mcpConfigPath = Join-Path $geminiDir "config\mcp_config.json"

    if ($agyCmd) {
        Write-Ok "agy CLI löytyi ($($agyCmd.Source))"
    } else {
        Write-Warn "agy-komentoa ei löytynyt PATHista (normaalia, jos käytät vain Antigravity IDE/Appia)."
    }

    if ($agyCmd -or (Test-Path $geminiDir)) {
        $mergeScript = @'
import json
import pathlib
import sys

config_path = pathlib.Path(sys.argv[1])
config_path.parent.mkdir(parents=True, exist_ok=True)

if config_path.is_file():
    raw = config_path.read_text(encoding="utf-8").strip()
    if raw:
        try:
            data = json.loads(raw)
        except json.JSONDecodeError as exc:
            print(f"INVALID_JSON:{exc}", file=sys.stderr)
            sys.exit(2)
    else:
        data = {}
else:
    data = {}

if not isinstance(data, dict):
    print("INVALID_ROOT", file=sys.stderr)
    sys.exit(2)

servers = data.setdefault("mcpServers", {})
if not isinstance(servers, dict):
    print("INVALID_MCPSERVERS", file=sys.stderr)
    sys.exit(2)

desired = {
    "context7": {
        "url": "https://mcp.context7.com/mcp",
    },
    "robloxstudio-pro": {
        "command": "npx.cmd",
        "args": ["-y", "@chrrxs/robloxstudio-mcp@latest", "--auto-install-plugin"],
    },
}

added = []
kept = []
for name, cfg in desired.items():
    if name in servers:
        kept.append(name)
    else:
        servers[name] = cfg
        added.append(name)

if added or not config_path.is_file():
    config_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

print(json.dumps({"added": added, "kept": kept, "path": str(config_path)}))
'@
        $mergeOutput = $mergeScript | & $pythonInfo.Source - $mcpConfigPath
        if ($LASTEXITCODE -eq 0) {
            $mergeResult = $mergeOutput | ConvertFrom-Json
            if ($mergeResult.added.Count -gt 0) {
                Write-Ok "Lisätty MCP-palvelimet tiedostoon $($mergeResult.path): $($mergeResult.added -join ', ')"
            }
            if ($mergeResult.kept.Count -gt 0) {
                Write-Ok "Olemassa olevat MCP-palvelimet säilytetty koskemattomina: $($mergeResult.kept -join ', ')"
            }
        } else {
            Write-Warn "MCP-konfiguraatiota ($mcpConfigPath) ei voitu yhdistää automaattisesti (tarkista tiedoston JSON-syntaksi)."
        }
    } else {
        Write-Info "Antigravityn ~/.gemini-kansiota ei vielä löytynyt — avaa Antigravity kerran ja aja skripti tai jatkoprompti."
    }

    # Tarkista Sculta (PATH tai ~/.local/bin)
    $localBinDir = Join-Path $env:USERPROFILE ".local\bin"
    Add-PathEntryIfExists -DirPath $localBinDir
    $scultaInfo = Test-CommandWorks -CommandName "sculta"
    $scultaMcpCmd = Get-Command "sculta-mcp" -ErrorAction SilentlyContinue
    if ($scultaInfo -and $scultaMcpCmd) {
        Write-Ok "Sculta löytyi ($($scultaInfo.Version)) + sculta-mcp ($($scultaMcpCmd.Source))"
    } else {
        $scultaMissing = $true
        Write-Warn "sculta / sculta-mcp puuttuu — Antigravityn 1-rivin jatkoprompti asentaa Scultan automaattisesti (katso loppuohje)."
    }

    # ------------------------------------------------------------------
    # 4. Discord TeamSync -kytkentä
    # ------------------------------------------------------------------
    Write-Step "4/6 Tarkistetaan Discord TeamSync -yhteys"

    $teamSyncScript = Join-Path $repoRoot ".agents\skills\team-sync\scripts\team_sync.py"
    $envLocalPath = Join-Path $repoRoot ".env.local"

    if (-not (Test-Path $teamSyncScript)) {
        Write-Warn "TeamSync-skriptiä ei löytynyt polusta $teamSyncScript."
        $teamSyncWarning = $true
    } elseif (-not (Test-Path $envLocalPath)) {
        Write-Info ".env.local puuttuu — käynnistetään interaktiivinen käyttöönotto (setup)..."
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & $pythonInfo.Source $teamSyncScript setup
        $tsCode = $LASTEXITCODE
        $ErrorActionPreference = $prevPref
        if ($tsCode -eq 0) {
            Write-Ok "Discord TeamSync -käyttöönotto ja yhteystesti onnistuivat."
        } else {
            $teamSyncWarning = $true
            Write-Warn "TeamSync setup/testi ei mennyt läpi (exit $tsCode). Voit ajaa myöhemmin: python .agents/skills/team-sync/scripts/team_sync.py setup"
        }
    } else {
        Write-Info ".env.local löytyi — ajetaan live-yhteystesti (test)..."
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & $pythonInfo.Source $teamSyncScript test
        $tsCode = $LASTEXITCODE
        $ErrorActionPreference = $prevPref
        if ($tsCode -eq 0) {
            Write-Ok "Discord TeamSync -yhteystesti läpäisty."
        } else {
            $teamSyncWarning = $true
            Write-Warn "TeamSync-yhteystesti epäonnistui (exit $tsCode). Tarkista asetukset komennolla: python .agents/skills/team-sync/scripts/team_sync.py setup"
        }
    }

    # ------------------------------------------------------------------
    # 5. Kuntotarkistus (Selene + StyLua)
    # ------------------------------------------------------------------
    Write-Step "5/6 Ajetaan Luau-laatuportti (scripts/check.ps1)"

    $checkScript = Join-Path $repoRoot "scripts\check.ps1"
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & $checkScript
    $checkCode = $LASTEXITCODE
    $ErrorActionPreference = $prevPref

    if ($checkCode -eq 0) {
        Write-Ok "Selene ja StyLua toimivat ja koodikanta on puhdas."
    } else {
        Write-Fail "scripts/check.ps1 raportoi virheitä (exit code $checkCode)."
        $exitCode = $checkCode
    }

    # ------------------------------------------------------------------
    # 6. Loppuohje tiimiläiselle
    # ------------------------------------------------------------------
    Write-Step "6/6 Valmis! Klikkaa vielä nämä 3 asiaa käsin"

    Write-Host ""
    Write-Host "  1) Roblox Studio MCP päälle:" -ForegroundColor White
    Write-Host "     Assistant -> '...' -> Manage MCP Servers -> Enable Studio as MCP server -> Quick connect: Antigravity" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  2) Käynnistä Antigravity uudelleen:" -ForegroundColor White
    if ($scultaMissing) {
        Write-Host "     Sculta puuttui vielä — liimaa uudelleenkäynnistyksen jälkeen tämä 1-rivin prompti Antigravityn chattiin:" -ForegroundColor Yellow
        Write-Host '     "Asenna Sculta https://raw.githubusercontent.com/wrong-nebula/sculta/main/docs/agent-setup.md -ohjeen mukaan ja varmista että Context7, robloxstudio-pro ja team_sync.py test toimivat."' -ForegroundColor Green
    } else {
        Write-Host "     Sculta löytyi jo koneelta. Käynnistä Antigravity uudelleen, jotta kaikki MCP-palvelimet latautuvat." -ForegroundColor Gray
    }
    Write-Host ""
    Write-Host "  3) Käynnistä Rojo-synkka:" -ForegroundColor White
    Write-Host "     Aja terminaalissa 'rojo serve' ja yhdistä Rojo-plugin Roblox Studiossa." -ForegroundColor Cyan
    Write-Host ""

    if ($teamSyncWarning) {
        Write-Warn "Huom: viimeistele Discord TeamSync ennen tehtävien aloittamista komennolla:"
        Write-Host "     python .agents/skills/team-sync/scripts/team_sync.py setup" -ForegroundColor Yellow
        Write-Host ""
    }

    exit $exitCode
} finally {
    Pop-Location
}
