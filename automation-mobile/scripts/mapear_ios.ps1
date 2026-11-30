# Inspecao do NavPro iOS para preencher flows/seletores/ios.js. Sem credenciais.
# Requer macOS com Xcode + PowerShell 7 (pwsh) + Maestro.
# Abra o app no simulador na tela desejada (onboarding, login, home) e rode:
#   pwsh ./scripts/mapear_ios.ps1 login
param([string]$Tela = "tela")
$ErrorActionPreference = "Stop"
$root = (Resolve-Path "$PSScriptRoot/..").Path
Set-Location $root
New-Item -ItemType Directory -Force (Join-Path $root "logs") | Out-Null

if (-not $IsMacOS) { Write-Host "[ERRO] Inspecao iOS exige macOS com Xcode (simulador)."; exit 5 }
if (-not (Get-Command xcrun -ErrorAction SilentlyContinue)) { Write-Host "[ERRO] Xcode/xcrun nao encontrado."; exit 5 }
$maestro = (Get-Command maestro -ErrorAction SilentlyContinue).Source
if (-not $maestro) { $maestro = Join-Path $HOME ".maestro/bin/maestro" }
if (-not (Test-Path $maestro)) { Write-Host "[ERRO] Maestro nao encontrado."; exit 3 }

# ---------- Configuracao iOS (config/ios.env.local, sem segredos) ----------
$cfg = @{}
$envFile = Join-Path $root "config/ios.env.local"
if (Test-Path $envFile) {
  foreach ($l in Get-Content $envFile) {
    if ($l -match '^\s*(IOS_[A-Z_]+)\s*=\s*(.*)$') { $cfg[$matches[1]] = $matches[2].Trim().Trim('"') }
  }
}
$sim = if ($env:IOS_SIMULATOR) { $env:IOS_SIMULATOR } elseif ($cfg.IOS_SIMULATOR) { $cfg.IOS_SIMULATOR } else { "iPhone 15" }

# ---------- Simulador ligado ----------
$devs = (& xcrun simctl list devices booted -j | Out-String | ConvertFrom-Json).devices
$udid = $null
foreach ($rt in $devs.PSObject.Properties) {
  foreach ($d in $rt.Value) { if (-not $udid -and $d.name -eq $sim -and $d.state -eq "Booted") { $udid = $d.udid } }
}
if (-not $udid) { Write-Host "[ERRO] Simulador '$sim' nao esta ligado."; exit 4 }

# ---------- Captura ----------
$hier = Join-Path $root "logs/ios_hierarchy_$Tela.json"
$shot = Join-Path $root "logs/ios_screen_$Tela.png"
& $maestro --device $udid hierarchy *> $hier
& xcrun simctl io $udid screenshot $shot *> $null
Write-Host "Gerados: logs/ios_hierarchy_$Tela.json e logs/ios_screen_$Tela.png"

Write-Host "Identificadores encontrados (accessibilityIdentifier / texto):"
Select-String -Path $hier -Pattern '"(resource-id|accessibilityText|text)"\s*:\s*"[^"]+"' -AllMatches |
  ForEach-Object { $_.Matches.Value } | Sort-Object -Unique | Select-Object -First 80
