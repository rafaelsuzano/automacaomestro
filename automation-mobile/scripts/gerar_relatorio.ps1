# Gera relatorio HTML de uma execucao (reports\run_<data_hora>).
# Uso: powershell -ExecutionPolicy Bypass -File scripts\gerar_relatorio.ps1 [-RunDir reports\run_xxx]
param([string]$RunDir)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path "$PSScriptRoot\..").Path
if (-not $RunDir) { $RunDir = (Get-ChildItem (Join-Path $root "reports") -Directory -Filter "run_*" | Sort-Object Name | Select-Object -Last 1).FullName }
$RunDir = (Resolve-Path $RunDir).Path
$runName = Split-Path $RunDir -Leaf

function HtmlEnc([string]$s) { return [System.Net.WebUtility]::HtmlEncode($s) }
function Format-Gherkin([string]$l) {
  $e = HtmlEnc $l
  $e = [regex]::Replace($e, '^(\s*)(Funcionalidade|Cenário|Esquema do Cenário|Contexto):', '$1<b class="kf">$2:</b>')
  $e = [regex]::Replace($e, '^(\s*)(Dado|Quando|Então|E|Mas)( )', '$1<b class="kw">$2</b>$3')
  $e = [regex]::Replace($e, '^(@\S+.*)$', '<span class="tg">$1</span>')
  $e = [regex]::Replace($e, '(&quot;[^&]*?&quot;)', '<span class="st">$1</span>')
  return $e
}

# ---------- Mascaras ----------
$masks = @()
$mf = Join-Path $root "config\mascaras.json"
if (Test-Path $mf) { $masks = Get-Content $mf -Raw -Encoding UTF8 | ConvertFrom-Json }
$plat = if (Test-Path (Join-Path $RunDir "plataforma.txt")) { (Get-Content (Join-Path $RunDir "plataforma.txt") -Raw).Trim().ToLower() } else { "android" }

function Find-Bounds($node, [string]$idSuffix) {
  if ($null -eq $node) { return $null }
  $a = $node.attributes
  if ($a -and $a.'resource-id' -and $a.'resource-id'.EndsWith($idSuffix) -and $a.bounds) {
    if ($a.bounds -match '\[(\d+),(\d+)\]\[(\d+),(\d+)\]') { return @([int]$matches[1],[int]$matches[2],[int]$matches[3],[int]$matches[4]) }
  }
  foreach ($c in @($node.children)) { $r = Find-Bounds $c $idSuffix; if ($r) { return $r } }
  return $null
}

function Get-ImgData([IO.FileInfo]$file) {
  $regions = New-Object System.Collections.ArrayList
  foreach ($m in $masks) {
    if ($m.plataforma -and $m.plataforma -ne $plat) { continue }
    if ($file.Name -match $m.padrao) { foreach ($r in $m.regioes) { [void]$regions.Add(@{ r = $r; l = $m.label }) } }
  }
  # Screenshots de falha do Maestro: usa a hierarquia da mesma etapa para achar o campo de CPF
  $hier = Join-Path (Split-Path $file.DirectoryName -Parent) ("screen-hierarchy\" + [IO.Path]::GetFileNameWithoutExtension($file.Name) + ".json")
  if ($plat -eq "android" -and (Test-Path $hier)) {
    try {
      $j = Get-Content $hier -Raw -Encoding UTF8 | ConvertFrom-Json
      $b = Find-Bounds $j "tie_first_step_login_cpf"
      if ($b) { [void]$regions.Add(@{ r = $b; l = "CPF mascarado" }) }
    } catch { }
  }
  $img = [System.Drawing.Image]::FromFile($file.FullName)
  try {
    $w = 300; $h = [int]($img.Height * $w / $img.Width); $k = $img.Width / 1080.0
    $bmp = New-Object System.Drawing.Bitmap $img.Width, $img.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.DrawImage($img, 0, 0, $img.Width, $img.Height)
    $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(40,40,48))
    $font = New-Object System.Drawing.Font "Segoe UI", ([float](28*$k))
    foreach ($x in $regions) {
      $r = $x.r
      $rect = New-Object System.Drawing.Rectangle ([int]($r[0]*$k)), ([int]($r[1]*$k)), ([int](($r[2]-$r[0])*$k)), ([int](($r[3]-$r[1])*$k))
      $g.FillRectangle($brush, $rect)
      $g.DrawString($x.l, $font, [System.Drawing.Brushes]::White, [float]($rect.X + 20*$k), [float]($rect.Y + 20*$k))
    }
    $g.Dispose()
    $small = New-Object System.Drawing.Bitmap $bmp, $w, $h
    $ms = New-Object IO.MemoryStream
    $small.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg)
    $data = "data:image/jpeg;base64," + [Convert]::ToBase64String($ms.ToArray())
    $small.Dispose(); $bmp.Dispose(); $ms.Dispose()
    return $data
  } finally { $img.Dispose() }
}

# ---------- Dados da execucao ----------
$summary = @{}
$sf = Join-Path $RunDir "summary.txt"
if (Test-Path $sf) {
  Get-Content $sf | Select-Object -Skip 1 | ForEach-Object {
    $p = $_ -split ';'
    if ($p.Count -ge 5) { $summary[$p[0]] = @{ tentativas = $p[3]; obs = $(if ($p.Count -ge 6) { $p[5] } else { "" }) } }
  }
}
$appVer = if (Test-Path "$RunDir\app_version.txt") { (Get-Content "$RunDir\app_version.txt" -Raw).Trim() } else { "" }
$maeVer = if (Test-Path "$RunDir\maestro_version.txt") { ((Get-Content "$RunDir\maestro_version.txt") | Where-Object { $_ -match '^\s*\d+\.\d+' } | Select-Object -Last 1) } else { "" }
$devLine = if (Test-Path "$RunDir\devices.txt") { ((Get-Content "$RunDir\devices.txt") | Where-Object { $_ -match 'device ' } | Select-Object -First 1) } else { "" }
$device = if ($devLine -match 'model:(\S+)') { $matches[1] } else { "" }

$results = @()
foreach ($x in (Get-ChildItem $RunDir -Filter "*.xml" | Sort-Object Name)) {
  $f = $x.BaseName
  [xml]$ju = Get-Content $x.FullName -Raw -Encoding UTF8
  $tc = $ju.SelectSingleNode("//testcase")
  if (-not $tc) { continue }
  $fail = $tc.SelectSingleNode("failure")
  $status = if ($fail) { "FAIL" } else { "PASS" }
  $erro = if ($fail) { ($fail.InnerText + " " + $fail.GetAttribute("message")).Trim() } else { "" }
  $etapa = ""
  $ml = Get-ChildItem (Join-Path $RunDir $f) -Recurse -Filter "maestro.log" -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($ml -and $status -eq "FAIL") {
    $lf = Select-String -Path $ml.FullName -Pattern 'onCommandFinished: (.*) FAILED' | ForEach-Object { $_.Matches[0].Groups[1].Value } | Where-Object { $_ -notmatch '^Run ' } | Select-Object -First 1
    if ($lf) { $etapa = $lf }
    if (-not $erro) { $erro = (Select-String -Path $ml.FullName -Pattern 'CommandFailed: (.*)' | Select-Object -First 1).Matches[0].Groups[1].Value }
  }
  $valida = @(); $desc = ""; $gherkin = @()
  $yf = Join-Path $root "flows\$f.yaml"
  if (Test-Path $yf) {
    $lines = Get-Content $yf -Encoding UTF8
    $desc = (($lines | Select-Object -First 1) -replace '^#\s*','')
    $valida = $lines | Where-Object { $_ -match '^# - ' } | ForEach-Object { $_ -replace '^# - ','' }
    $gi = [array]::IndexOf([string[]]$lines, '# Gherkin:')
    if ($gi -ge 0) { for ($j = $gi + 1; $j -lt $lines.Count -and $lines[$j] -match '^#'; $j++) { $gherkin += ($lines[$j] -replace '^# {1,3}','') } }
  }
  $shots = Get-ChildItem (Join-Path $RunDir $f) -Recurse -Filter *.png -ErrorAction SilentlyContinue | Sort-Object LastWriteTime
  # Item nao disponivel para o usuario de teste (card/hospital): N/A em vez de PASS/FAIL
  $naObs = ""
  $naShot = $shots | Where-Object { $_.Name -like "NAO_APLICAVEL_*" } | Select-Object -First 1
  if ($naShot -and $status -eq "PASS") { $status = "N/A"; $naObs = "Não aplicável: " + (($naShot.BaseName -replace '^NAO_APLICAVEL_','') -replace '_',' ') }
  $results += [pscustomobject]@{
    flow = $f; nome = $tc.GetAttribute("name"); tempo = [double]::Parse($tc.GetAttribute("time"), [Globalization.CultureInfo]::InvariantCulture)
    inicio = $tc.GetAttribute("timestamp"); status = $status; erro = $erro; etapa = $etapa; desc = $desc; valida = $valida; gherkin = $gherkin; shots = $shots
    tentativas = $(if ($summary[$f]) { $summary[$f].tentativas } else { "1" }); obs = $(if ($naObs) { $naObs } elseif ($summary[$f]) { $summary[$f].obs } else { "" })
  }
}
$pass = @($results | Where-Object { $_.status -eq "PASS" }).Count
$failN = @($results | Where-Object { $_.status -eq "FAIL" }).Count
$naN = @($results | Where-Object { $_.status -eq "N/A" }).Count
$aplic = $results.Count - $naN
$total = ($results | Measure-Object -Property tempo -Sum).Sum
$inv = [Globalization.CultureInfo]::GetCultureInfo("pt-BR")

# ---------- HTML ----------
$sb = New-Object System.Text.StringBuilder
$rows = ""
foreach ($r in $results) {
  $cls = $r.status.ToLower() -replace '[^a-z]',''
  $det = if ($r.status -eq "FAIL") { "<div class='err'><b>Etapa:</b> " + (HtmlEnc $r.etapa) + "<br><b>Erro:</b> " + (HtmlEnc $r.erro) + "</div>" } elseif ($r.obs) { "<div class='obs'>" + (HtmlEnc $r.obs) + "</div>" } else { "" }
  $rows += "<tr><td>" + (HtmlEnc $r.nome) + $det + "</td><td><code>flows/" + $r.flow + ".yaml</code></td><td>" + $r.tempo.ToString("N1",$inv) + "s</td><td>" + $r.tentativas + "</td><td><span class='$cls'>" + $r.status + "</span></td></tr>"
}
$secs = ""
foreach ($r in $results) {
  $cls = $r.status.ToLower() -replace '[^a-z]',''
  $li = ($r.valida | ForEach-Object { "<li>" + (HtmlEnc $_) + "</li>" }) -join ""
  $bdd = ""
  if ($r.gherkin.Count) {
    $gl = @("@" + $plat + " @" + $(if ($r.status -eq "N/A") { "nao_aplicavel" } else { $r.status.ToLower() })) + $r.gherkin
    $bdd = "<pre class='gk'>" + (($gl | ForEach-Object { Format-Gherkin $_ }) -join "`n") + "</pre>"
    $li = ""
  }
  $figs = ""
  foreach ($s in $r.shots) {
    $cap = ($s.BaseName -replace '^\d+_[a-z_]+?_(\d\d_)','$1') -replace '_',' '
    if ($s.FullName -match '\\screenshots\\') { $pref = if ($r.status -eq "FAIL") { "falha: " } elseif ($r.status -eq "N/A") { "busca sem resultado: " } else { "aviso (espera opcional): " }; $cap = $pref + ($s.BaseName -replace '^step-\d+-','') }
    try { $figs += "<figure><img src='" + (Get-ImgData $s) + "' alt='" + (HtmlEnc $cap) + "'><figcaption>" + (HtmlEnc $cap) + "</figcaption></figure>" } catch { }
  }
  $err = if ($r.status -eq "FAIL") { "<div class='err'><b>Etapa que falhou:</b> " + (HtmlEnc $r.etapa) + "<br><b>Mensagem:</b> " + (HtmlEnc $r.erro) + "</div>" } else { "" }
  $obs = if ($r.obs) { "<div class='obs'>Observação: " + (HtmlEnc $r.obs) + "</div>" } else { "" }
  $secs += "<section class='cen'><div class='ch'><h3>" + (HtmlEnc $r.nome) + "</h3><span class='$cls'>" + $r.status + "</span><span class='t'>" + $r.tempo.ToString("N1",$inv) + "s</span></div><p class='f'>" + (HtmlEnc $r.desc) + " · <code>flows/" + $r.flow + ".yaml</code></p>$err$obs$bdd<ul>$li</ul><div class='shots'>$figs</div></section>"
}
$achados = ""
$af = Join-Path $root "config\achados.md"
if (Test-Path $af) {
  foreach ($l in (Get-Content $af -Encoding UTF8 | Where-Object { $_ -match '^- \[(critico|alerta|info)\] ([^:]+):\s*(.*)$' })) {
    $null = $l -match '^- \[(critico|alerta|info)\] ([^:]+):\s*(.*)$'
    $tag = @{ critico = "Crítico"; alerta = "Alerta"; info = "Info" }[$matches[1]]
    $achados += "<div class='find " + $matches[1] + "'><span class='tag'>$tag</span><b>" + (HtmlEnc $matches[2]) + "</b><p>" + (HtmlEnc $matches[3]) + "</p></div>"
  }
}
$geral = if ($failN -eq 0) { "<span class='pass'>APROVADA</span>" } else { "<span class='fail'>REPROVADA</span>" }
$quando = if ($results.Count) { ([datetime]$results[0].inicio).ToString("dd/MM/yyyy HH:mm") } else { "" }
$css = @"
:root{--bg:#fafaf8;--fg:#1c1c1f;--mut:#6b6b72;--line:#e4e3de;--pass:#1f7a4d;--passbg:#e5f3ea;--fail:#a61b1b;--failbg:#fbe5e5;--warn:#8a5a00;--warnbg:#fbf0d9;--acc:#0b3ee0}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.55 "Segoe UI",system-ui,sans-serif}
main{max-width:1080px;margin:0 auto;padding:40px 24px 80px}h1{font-size:27px;margin:0 0 4px}h2{font-size:19px;margin:42px 0 14px;padding-bottom:8px;border-bottom:1px solid var(--line)}h3{font-size:16px;margin:0}
.sub{color:var(--mut);margin:0 0 26px}.kpis{display:grid;grid-template-columns:repeat(5,1fr);gap:12px}.k{background:#fff;border:1px solid var(--line);border-radius:10px;padding:14px 16px}.k b{display:block;font-size:24px}.k span{color:var(--mut);font-size:13px}
table{width:100%;border-collapse:collapse;background:#fff;border:1px solid var(--line)}th,td{text-align:left;padding:9px 12px;border-bottom:1px solid var(--line);font-size:14px;vertical-align:top}th{background:#f2f1ec}
code{font:12.5px Consolas,monospace;background:#f0efea;padding:1px 5px;border-radius:4px}
.pass,.fail,.na{display:inline-block;font-weight:700;font-size:12px;padding:2px 9px;border-radius:99px}.pass{background:var(--passbg);color:var(--pass)}.fail{background:var(--failbg);color:var(--fail)}.na{background:#ecebe6;color:var(--mut)}
.err{margin:8px 0;padding:8px 12px;background:var(--failbg);border-radius:6px;font-size:13.5px}.obs{margin:8px 0;padding:8px 12px;background:var(--warnbg);color:var(--warn);border-radius:6px;font-size:13.5px}
.cen{background:#fff;border:1px solid var(--line);border-radius:12px;padding:18px 20px;margin:0 0 16px}.ch{display:flex;gap:10px;align-items:center}.ch .t{margin-left:auto;color:var(--mut);font-size:13px}.f{margin:6px 0;color:var(--mut)}
.shots{display:flex;gap:14px;flex-wrap:wrap}figure{margin:0;width:170px}figure img{width:170px;border:1px solid var(--line);border-radius:8px;display:block}figcaption{font-size:12px;color:var(--mut);margin-top:4px;text-align:center}
.find{border-left:4px solid var(--acc);border-radius:8px;padding:12px 16px;margin:0 0 12px;background:#fff}.find.critico{border-color:var(--fail)}.find.alerta{border-color:#d49a1a}.find p{margin:6px 0 0}
.tag{font-size:11.5px;font-weight:700;padding:2px 8px;border-radius:99px;margin-right:8px;background:#eef1ff;color:var(--acc)}.critico .tag{background:var(--failbg);color:var(--fail)}.alerta .tag{background:var(--warnbg);color:var(--warn)}
dl{display:grid;grid-template-columns:180px 1fr;gap:6px 16px;background:#fff;border:1px solid var(--line);border-radius:10px;padding:14px 18px;margin:0}dt{color:var(--mut)}dd{margin:0}
pre{background:#1c1c1f;color:#eee;padding:14px 16px;border-radius:8px;font-size:13px}
.gk{background:#f7f6f2;color:#1c1c1f;border:1px solid var(--line);font:13.5px/1.6 Consolas,monospace;white-space:pre-wrap;margin:10px 0}.gk .kf{color:#0b3ee0}.gk .kw{color:#7a3fb8}.gk .st{color:#1f7a4d}.gk .tg{color:var(--mut)}
"@
[void]$sb.Append("<!DOCTYPE html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Relatório de testes NavPro · $runName</title><style>$css</style></head><body><main>")
[void]$sb.Append("<h1>Relatório de testes · NavPro</h1><p class='sub'>Automação mobile com Maestro · execução <code>$runName</code> · $quando · $geral</p>")
[void]$sb.Append("<div class='kpis'><div class='k'><span>Cenários</span><b>$($results.Count)</b></div><div class='k'><span>Aprovados</span><b style='color:var(--pass)'>$pass</b>$(if ($naN) { "<span>+ $naN não aplicável(is)</span>" })</div><div class='k'><span>Reprovados</span><b style='color:var(--fail)'>$failN</b></div><div class='k'><span>Taxa de sucesso</span><b>$(if ($aplic) { [int](100*$pass/$aplic) } else { 0 })%</b></div><div class='k'><span>Tempo total</span><b>$(($total/60).ToString('N1',$inv)) min</b></div></div>")
[void]$sb.Append("<h2>Resumo da execução</h2><table><thead><tr><th>Cenário</th><th>Fluxo</th><th>Tempo</th><th>Tentativas</th><th>Status</th></tr></thead><tbody>$rows</tbody></table>")
[void]$sb.Append("<h2>Ambiente</h2><dl><dt>Plataforma</dt><dd>" + (HtmlEnc $plat) + "</dd><dt>Aplicativo</dt><dd><code>" + (HtmlEnc $appVer) + "</code></dd><dt>Dispositivo</dt><dd>" + (HtmlEnc $device) + "</dd><dt>Maestro</dt><dd>" + (HtmlEnc $maeVer) + "</dd><dt>Credenciais</dt><dd>Variáveis de ambiente MAESTRO_USERNAME / MAESTRO_PASSWORD, mascaradas (***) nos artefatos; CPF/CRM mascarados nas imagens</dd></dl>")
[void]$sb.Append("<h2>Cenários e evidências</h2>$secs")
if ($achados) { [void]$sb.Append("<h2>Achados conhecidos</h2>$achados") }
[void]$sb.Append("<h2>Como reexecutar</h2><pre>cd $root`n.\run_tests.bat                 (todos)`n.\run_tests.bat 01_login        (um cenário)</pre><p class='sub'>Artefatos completos: <code>$RunDir</code></p></main></body></html>")

# ---------- Cenarios BDD (.feature) da execucao: um arquivo por Funcionalidade ----------
$bddDir = Join-Path $RunDir "bdd"; New-Item -ItemType Directory -Force $bddDir | Out-Null
$feats = [ordered]@{}
foreach ($r in $results) {
  if (-not $r.gherkin.Count) { continue }
  $fn = (($r.gherkin | Where-Object { $_ -match '^\s*Funcionalidade:' } | Select-Object -First 1) -replace '^\s*Funcionalidade:\s*','').Trim()
  if (-not $feats.Contains($fn)) { $feats[$fn] = New-Object System.Collections.ArrayList }
  [void]$feats[$fn].Add("")
  [void]$feats[$fn].Add("  @$plat @$($r.status.ToLower()) @$($r.flow)")
  foreach ($gl in $r.gherkin) { if ($gl -notmatch '^\s*Funcionalidade:') { [void]$feats[$fn].Add($gl) } }
}
foreach ($fn in $feats.Keys) {
  $slug = ($fn.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}','' -replace '[^A-Za-z0-9]+','_').Trim('_').ToLower()
  $txt = @("# language: pt", "# Execucao $runName ($plat) - gerado a partir dos fluxos Maestro", "Funcionalidade: $fn") + $feats[$fn]
  [IO.File]::WriteAllLines((Join-Path $bddDir "$slug.feature"), [string[]]$txt, (New-Object System.Text.UTF8Encoding $false))
}

$out = Join-Path $RunDir "relatorio.html"
[IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding $false))
Copy-Item $out (Join-Path $root "reports\relatorio_ultima_execucao.html") -Force
Write-Host "Relatorio gerado: $out"
