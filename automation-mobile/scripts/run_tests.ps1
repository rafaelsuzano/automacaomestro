# Executor dos cenarios Maestro - NavPro ANDROID (Windows). Nao imprime credenciais.
# Para iOS use scripts/run_tests_ios.sh em um macOS com Xcode.
param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Flows)
$ErrorActionPreference = "Continue"
$root = (Resolve-Path "$PSScriptRoot\..").Path
Set-Location $root
New-Item -ItemType Directory -Force (Join-Path $root "logs") | Out-Null
$status = Join-Path $root "logs\last_run.txt"

$appId    = "br.com.dasa.hospitais.patientmonitor"
$appVer   = "5.0.4"
$apk      = "C:\APP\APK\NavPro-5.0.4-5040000-prod-migracao-apim.apk"
$avd      = "NavPro_API34"

$adb      = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$emu      = "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe"
# ---------- config\.env.local (opcional): APK, app, versao e usuarios ----------
# Ordem de prioridade de cada valor: processo -> usuario -> maquina -> config\.env.local
$fileVals = @{}
$envFile = Join-Path $root "config\.env.local"
if (Test-Path $envFile) {
  foreach ($l in Get-Content $envFile) {
    if ($l -match '^\s*([A-Z][A-Z0-9_]*)\s*=\s*(.*)$') { $fileVals[$matches[1]] = $matches[2].Trim().Trim('"') }
  }
}
function Get-Cfg([string]$name) {
  foreach ($scope in "Process","User","Machine") {
    $v = [Environment]::GetEnvironmentVariable($name,$scope)
    if ($v) { return $v }
  }
  if ($fileVals.ContainsKey($name) -and $fileVals[$name]) { return $fileVals[$name] }
  return $null
}
if (Get-Cfg "APK_PATH")       { $apk    = Get-Cfg "APK_PATH" }
if (Get-Cfg "APP_VERSION")    { $appVer = Get-Cfg "APP_VERSION" }
if (Get-Cfg "MAESTRO_APP_ID") { $appId  = Get-Cfg "MAESTRO_APP_ID" }
# Argumento terminado em .apk = APK desta execucao (os demais argumentos sao cenarios)
$apkArg = @($Flows) | Where-Object { $_ -and $_ -match '\.apk$' } | Select-Object -First 1
if ($apkArg) {
  $cand = @($apkArg, (Join-Path (Split-Path $apk -Parent) $apkArg)) | Where-Object { Test-Path $_ } | Select-Object -First 1
  if (-not $cand) { Write-Host "[ERRO] APK informado nao encontrado: $apkArg"; Set-Content $status "ERRO_APK"; exit 5 }
  $apk = (Resolve-Path $cand).Path
  Write-Host "APK informado por argumento: $apk"
}
$Flows = @($Flows) | Where-Object { $_ -and $_ -notmatch '\.apk$' }

# Plataforma e app em teste (lidos pelos fluxos como ${MAESTRO_APP_ID})
$env:MAESTRO_PLATFORM = "android"
$env:MAESTRO_APP_ID   = $appId

# ---------- Usuarios: MAESTRO_USERS (lista) ou MAESTRO_USERNAME + MAESTRO_PASSWORD ----------
$users = @()
$lista = Get-Cfg "MAESTRO_USERS"
if ($lista) {
  foreach ($par in ($lista -split ";")) {
    if (-not $par.Trim()) { continue }
    $p = $par -split "\|", 2
    if ($p.Count -ne 2 -or -not $p[0].Trim() -or -not $p[1]) {
      Write-Host "[ERRO] MAESTRO_USERS invalido. Formato: usuario|senha;usuario2|senha2"
      Set-Content $status "ERRO_MAESTRO_USERS"; exit 2
    }
    $users += ,@($p[0].Trim(), $p[1])
  }
} else {
  foreach ($v in "MAESTRO_USERNAME","MAESTRO_PASSWORD") {
    if (-not (Get-Cfg $v)) { Write-Host "[ERRO] $v nao definida (nem MAESTRO_USERS)."; Set-Content $status "ERRO_SEM_$v"; exit 2 }
  }
  $users += ,@((Get-Cfg "MAESTRO_USERNAME"), (Get-Cfg "MAESTRO_PASSWORD"))
}
$secrets = @()
foreach ($c in $users) {
  $secrets += $c[0]; $secrets += $c[1]
  # Formato mascarado do CPF (como o app exibe/loga)
  $d = $c[0] -replace '\D',''
  if ($d.Length -eq 11) { $secrets += ("{0}.{1}.{2}-{3}" -f $d.Substring(0,3),$d.Substring(3,3),$d.Substring(6,3),$d.Substring(9,2)) }
}
Write-Host ("Credenciais: {0} usuario(s) carregado(s) (valores ocultos)" -f $users.Count)

$maestro = @("C:\maestro\bin\maestro.bat","C:\maestro\maestro\bin\maestro.bat","$env:USERPROFILE\.maestro\bin\maestro.bat","$env:USERPROFILE\.maestro\maestro\bin\maestro.bat") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $maestro) { $maestro = (Get-Command maestro.bat,maestro -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $maestro) { Write-Host "[ERRO] Maestro nao encontrado"; Set-Content $status "ERRO_MAESTRO"; exit 3 }

# ---------- Encerra Maestro Studio / processos Maestro abertos ----------
# O Studio e execucoes anteriores travam %USERPROFILE%\.maestro\sessions e o CLI falha com
# "outro processo bloqueou parte do arquivo". Desative com: $env:MAESTRO_KEEP_STUDIO = "1"
if ($env:MAESTRO_KEEP_STUDIO -ne "1") {
  $protegidos = @($PID)
  $pp = (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
  while ($pp -and $protegidos -notcontains $pp) {
    $protegidos += $pp
    $pp = (Get-CimInstance Win32_Process -Filter "ProcessId=$pp" -ErrorAction SilentlyContinue).ParentProcessId
  }
  $alvos = Get-CimInstance Win32_Process | Where-Object {
    $protegidos -notcontains $_.ProcessId -and (
      $_.Name -match 'maestro' -or "$($_.ExecutablePath)" -match 'maestro' -or
      ($_.Name -match '^java(w)?\.exe$' -and "$($_.CommandLine)" -match 'maestro'))
  }
  if ($alvos) {
    Write-Host "Encerrando processos Maestro abertos:"
    foreach ($p in $alvos) {
      Write-Host ("  - {0} (PID {1})" -f $p.Name, $p.ProcessId)
      Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 3
  }
  $sess = Join-Path $env:USERPROFILE ".maestro\sessions"
  if (Test-Path $sess) {
    try { Remove-Item $sess -Force -ErrorAction Stop; Write-Host "Sessoes do Maestro liberadas." }
    catch { Write-Host "[ERRO] $sess continua bloqueado por outro processo. Feche o Maestro Studio e tente de novo."; Set-Content $status "ERRO_MAESTRO_BLOQUEADO"; exit 7 }
  }
}

# ---------- Emulador ----------
$devs = (& $adb devices) -match "emulator-\d+\s+device"
if (-not $devs) {
  Write-Host "Nenhum dispositivo conectado. Iniciando emulador $avd ..."
  # Intel Iris Xe: Vulkan 1.2 < 1.3.240 exigido pelo emulador -> desliga Vulkan (sobrescreva com $env:EMU_ARGS)
  $emuArgs = if ($env:EMU_ARGS) { $env:EMU_ARGS -split " " } else { @("-feature","-Vulkan") }
  Start-Process -FilePath $emu -ArgumentList (@("-avd",$avd) + $emuArgs)
  & $adb wait-for-device
  $ok = $false
  for ($i=0; $i -lt 120; $i++) {
    $b = (& $adb shell getprop sys.boot_completed 2>$null) -join ""
    if ($b.Trim() -eq "1") { $ok = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $ok) { Write-Host "[ERRO] Emulador nao concluiu o boot"; Set-Content $status "ERRO_EMULADOR"; exit 4 }
  Start-Sleep -Seconds 5
  Write-Host "Emulador pronto."
}

# ---------- Garante a versao correta do app (5.0.3) ----------
$installed = ((& $adb shell dumpsys package $appId) | Select-String "versionName=" | Select-Object -First 1) -replace '.*versionName=',''
$installed = "$installed".Trim()
if ($installed -ne $appVer) {
  Write-Host "Versao instalada: '$installed'. Reinstalando APK $appVer ..."
  if (-not (Test-Path $apk)) { Write-Host "[ERRO] APK nao encontrado: $apk (ajuste APK_PATH em config\.env.local)"; Set-Content $status "ERRO_APK"; exit 5 }
  if ($installed) { & $adb uninstall $appId | Out-Null }
  & $adb install -g $apk
}
$installed = ((& $adb shell dumpsys package $appId) | Select-String "versionName=" | Select-Object -First 1) -replace '.*versionName=',''
Write-Host "App em teste: $appId versao $("$installed".Trim())"
& $adb shell am force-stop $appId 2>$null
Write-Host "App $appId encerrado no dispositivo antes dos testes."

# ---------- Execucao (uma rodada completa por usuario) ----------
$tsBase = Get-Date -Format yyyyMMdd_HHmmss
$ui = 0
foreach ($cred in $users) {
  $ui++
  $env:MAESTRO_USERNAME = $cred[0]
  $env:MAESTRO_PASSWORD = $cred[1]
  $ts = if ($users.Count -gt 1) { "{0}_u{1}" -f $tsBase,$ui } else { $tsBase }
  if ($users.Count -gt 1) { Write-Host "`n########## Usuario $ui de $($users.Count) ##########" }
  # ---------- Execucao ----------
  $run = Join-Path $root "reports\run_$ts"
  $evd = Join-Path $root "evidencias\run_$ts"
  New-Item -ItemType Directory -Force $run,$evd | Out-Null
  Set-Content $status "EM_EXECUCAO`r`n$run"
  & cmd /c "`"$maestro`" --version" *> (Join-Path $run "maestro_version.txt")
  & $adb devices -l *> (Join-Path $run "devices.txt")
  "$appId $("$installed".Trim())" | Set-Content (Join-Path $run "app_version.txt")
  "android" | Set-Content (Join-Path $run "plataforma.txt")

  function Sanitize($dir) {
    Get-ChildItem $dir -Recurse -File -Include *.json,*.txt,*.log,*.xml | ForEach-Object {
      $c = [IO.File]::ReadAllText($_.FullName); $n = $c
      foreach ($s in $secrets) { if ($s) { $n = $n.Replace($s,"***") } }
      if ($n -ne $c) { [IO.File]::WriteAllText($_.FullName,$n) }
    }
  }

  if (-not $Flows -or $Flows.Count -eq 0) {
    $Flows = Get-ChildItem (Join-Path $root "flows") -Filter "*.yaml" | Sort-Object Name | ForEach-Object { $_.BaseName }
  }
  $Flows = @($Flows | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) } | Where-Object {
    if (Test-Path (Join-Path $root "flows\$_.yaml")) { $true } else { Write-Host "[AVISO] Cenario nao encontrado, ignorado: $_"; $false }
  })
  if ($Flows.Count -eq 0) { Write-Host "[ERRO] Nenhum cenario valido para executar."; Set-Content $status "ERRO_SEM_CENARIO"; exit 6 }
  $summary = @("cenario;status;tempo;tentativas;exit;observacao")
  foreach ($f in $Flows) {
    Write-Host "`n===== Executando $f ====="
    $attempt = 0
    do {
      $attempt++
      $log = Join-Path $run "$f.log"
      $sw = [Diagnostics.Stopwatch]::StartNew()
      # Maestro le automaticamente variaveis MAESTRO_* do ambiente do processo
      & cmd /c "`"$maestro`" test `"flows\$f.yaml`" --format junit --output `"$run\$f.xml`" --test-output-dir `"$run\$f`" > `"$log`" 2>&1"
      $code = $LASTEXITCODE
      $sw.Stop()
      $infra = Select-String -Path $log,"$run\$f\*\*\logs\maestro.log" -Pattern "Connection timed out|UNAVAILABLE|Connection refused" -Quiet -ErrorAction SilentlyContinue
      if ($code -ne 0 -and $infra -and $attempt -lt 2) { Write-Host "Falha de infraestrutura (driver). Repetindo..."; Start-Sleep -Seconds 5 }
    } while ($code -ne 0 -and $infra -and $attempt -lt 2)
    Sanitize $run
    Get-ChildItem "$run\$f" -Recurse -Filter *.png -ErrorAction SilentlyContinue | ForEach-Object { Copy-Item $_.FullName (Join-Path $evd ("{0}__{1}" -f $f,$_.Name)) -Force }
    $st = if ($code -eq 0) { "PASS" } else { "FAIL" }
    $obs = ""
    if (Get-ChildItem "$run\$f" -Recurse -Filter "DEFEITO_home_sem_cards*.png" -ErrorAction SilentlyContinue) { $obs = "home sem cards (recuperado com reabertura)" }
    $na = Get-ChildItem "$run\$f" -Recurse -Filter "NAO_APLICAVEL_*.png" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($na -and $code -eq 0) { $st = "N/A"; $obs = "nao aplicavel: " + (($na.BaseName -replace '^NAO_APLICAVEL_','') -replace '_',' ') }
    $line = "{0};{1};{2:N1}s;{3};{4};{5}" -f $f,$st,$sw.Elapsed.TotalSeconds,$attempt,$code,$obs
    $summary += $line
    Get-Content $log | Where-Object { $_ -match "Passed|Failed|Assertion|not found|Error" } | Select-Object -Last 15 | Write-Host
    Write-Host $line
  }
  $summary | Set-Content (Join-Path $run "summary.txt")
  Set-Content $status ("FINALIZADO`r`n$run")
  Write-Host "`nResultados em $run"
  Write-Host "Evidencias em $evd"
  $summary | Write-Host

  # ---------- Relatorio HTML ----------
  try {
    & (Join-Path $PSScriptRoot "gerar_relatorio.ps1") -RunDir $run
    Write-Host "Relatorio: $run\relatorio.html"
    Start-Process (Join-Path $run "relatorio.html")
  } catch { Write-Host "[AVISO] Falha ao gerar relatorio: $($_.Exception.Message)" }
}
