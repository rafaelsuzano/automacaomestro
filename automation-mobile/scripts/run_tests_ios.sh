#!/usr/bin/env bash
# Executor dos cenarios Maestro - NavPro iOS (macOS + Xcode). Nao imprime credenciais.
# Uso:  ./scripts/run_tests_ios.sh              -> todos os cenarios
#       ./scripts/run_tests_ios.sh 01_login     -> um cenario
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p logs
STATUS="logs/last_run_ios.txt"

[ "$(uname)" = "Darwin" ] || { echo "[ERRO] iOS exige macOS com Xcode."; echo "ERRO_SO" > "$STATUS"; exit 5; }
command -v xcrun >/dev/null || { echo "[ERRO] Xcode/xcrun nao encontrado."; echo "ERRO_XCODE" > "$STATUS"; exit 5; }
MAESTRO="$(command -v maestro || echo "$HOME/.maestro/bin/maestro")"
[ -x "$MAESTRO" ] || { echo "[ERRO] Maestro nao encontrado."; echo "ERRO_MAESTRO" > "$STATUS"; exit 3; }

# ---------- Configuracao iOS (sem segredos) ----------
[ -f config/ios.env.local ] && set -a && . config/ios.env.local && set +a
IOS_BUNDLE_ID="${IOS_BUNDLE_ID:-}"; IOS_APP_PATH="${IOS_APP_PATH:-}"; IOS_SIMULATOR="${IOS_SIMULATOR:-iPhone 15}"
if [ -z "$IOS_BUNDLE_ID" ] || [ "$IOS_BUNDLE_ID" = "PREENCHER" ]; then
  echo "[ERRO] IOS_BUNDLE_ID nao definido (config/ios.env.local)."; echo "ERRO_SEM_BUNDLE" > "$STATUS"; exit 2
fi

# ---------- Credenciais: ambiente -> config/.env.local ----------
for v in MAESTRO_USERNAME MAESTRO_PASSWORD; do
  if [ -z "${!v:-}" ] && [ -f config/.env.local ]; then
    val="$(grep -E "^\s*$v\s*=" config/.env.local | head -1 | sed -E 's/^[^=]*=\s*//; s/^"//; s/"\s*$//')"
    [ -n "$val" ] && export "$v=$val"
  fi
  [ -n "${!v:-}" ] || { echo "[ERRO] $v nao definida."; echo "ERRO_SEM_$v" > "$STATUS"; exit 2; }
  export "$v"
done
echo "Credenciais: carregadas do ambiente (valores ocultos)"
export MAESTRO_PLATFORM=ios MAESTRO_APP_ID="$IOS_BUNDLE_ID"

# ---------- Simulador ----------
UDID="$(xcrun simctl list devices available | grep -F "    $IOS_SIMULATOR (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')"
[ -n "$UDID" ] || { echo "[ERRO] Simulador '$IOS_SIMULATOR' nao encontrado."; echo "ERRO_SIMULADOR" > "$STATUS"; exit 4; }
xcrun simctl boot "$UDID" 2>/dev/null || true
open -a Simulator --args -CurrentDeviceUDID "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null || { echo "[ERRO] Simulador nao concluiu o boot"; echo "ERRO_SIMULADOR" > "$STATUS"; exit 4; }
echo "Simulador pronto: $IOS_SIMULATOR ($UDID)"

# ---------- App ----------
if [ -n "$IOS_APP_PATH" ]; then
  APP="$IOS_APP_PATH"
  if [[ "$APP" == *.zip ]]; then TMPD="$(mktemp -d)"; unzip -q "$APP" -d "$TMPD"; APP="$(find "$TMPD" -maxdepth 3 -name '*.app' | head -1)"; fi
  [[ "$APP" == *.ipa ]] && { echo "[ERRO] .ipa e build de dispositivo fisico; o simulador precisa de um .app de simulador."; exit 6; }
  echo "Instalando $(basename "$APP") ..."
  xcrun simctl install "$UDID" "$APP" || { echo "[ERRO] Falha ao instalar o app"; echo "ERRO_INSTALL" > "$STATUS"; exit 6; }
fi
APPVER="$(xcrun simctl appinfo "$UDID" "$IOS_BUNDLE_ID" 2>/dev/null | grep -E 'CFBundleShortVersionString' | head -1 | sed -E 's/.*= "?([^";]*)"?;.*/\1/')"
[ -n "$APPVER" ] || { echo "[ERRO] App $IOS_BUNDLE_ID nao instalado no simulador."; echo "ERRO_APP" > "$STATUS"; exit 6; }
echo "App em teste: $IOS_BUNDLE_ID versao $APPVER"

# ---------- Execucao ----------
TS="$(date +%Y%m%d_%H%M%S)"
RUN="$ROOT/reports/run_ios_$TS"; EVD="$ROOT/evidencias/run_ios_$TS"
mkdir -p "$RUN" "$EVD"
printf "EM_EXECUCAO\n%s\n" "$RUN" > "$STATUS"
"$MAESTRO" --version > "$RUN/maestro_version.txt" 2>&1
echo "$UDID device model:${IOS_SIMULATOR// /_}" > "$RUN/devices.txt"
echo "$IOS_BUNDLE_ID $APPVER" > "$RUN/app_version.txt"
echo "ios" > "$RUN/plataforma.txt"

sanitize() {  # substitui CPF e senha por *** nos artefatos de texto (valores lidos do ambiente)
  find "$1" -type f \( -name '*.json' -o -name '*.txt' -o -name '*.log' -o -name '*.xml' -o -name '*.html' \) -print0 |
    xargs -0 perl -pi -e 'BEGIN{@s=grep{length}($ENV{MAESTRO_USERNAME},$ENV{MAESTRO_PASSWORD}); $u=$ENV{MAESTRO_USERNAME}; $u=~s/\D//g; push @s, sprintf("%s.%s.%s-%s",substr($u,0,3),substr($u,3,3),substr($u,6,3),substr($u,9,2)) if length($u)==11;} for $x (@s){ s/\Q$x\E/***/g }' 2>/dev/null
}

if [ $# -gt 0 ]; then FLOWS=("$@"); else FLOWS=(); for f in flows/*.yaml; do FLOWS+=("$(basename "$f" .yaml)"); done; fi
echo "cenario;status;tempo;tentativas;exit;observacao" > "$RUN/summary.txt"
for f in "${FLOWS[@]}"; do
  echo; echo "===== Executando $f (iOS) ====="
  attempt=0
  while :; do
    attempt=$((attempt+1))
    start=$(date +%s)
    # Maestro le automaticamente as variaveis MAESTRO_* do ambiente
    "$MAESTRO" --device "$UDID" test "flows/$f.yaml" --format junit --output "$RUN/$f.xml" --test-output-dir "$RUN/$f" > "$RUN/$f.log" 2>&1
    code=$?
    secs=$(( $(date +%s) - start ))
    if [ $code -ne 0 ] && [ $attempt -lt 2 ] && grep -qE "Connection refused|UNAVAILABLE|XCTestDriver|timed out" "$RUN/$f.log"; then
      echo "Falha de infraestrutura (driver). Repetindo..."; sleep 5; continue
    fi
    break
  done
  sanitize "$RUN"
  find "$RUN/$f" -name '*.png' 2>/dev/null | while read -r p; do cp "$p" "$EVD/${f}__$(basename "$p")"; done
  st=$([ $code -eq 0 ] && echo PASS || echo FAIL)
  obs=""
  grep -q "Seletores iOS pendentes" -r "$RUN/$f" "$RUN/$f.log" 2>/dev/null && obs="seletores iOS pendentes de inspecao (flows/seletores/ios.js)"
  find "$RUN/$f" -name 'DEFEITO_home_sem_cards*.png' 2>/dev/null | grep -q . && obs="home sem cards (recuperado com reabertura)"
  line="$f;$st;${secs}.0s;$attempt;$code;$obs"
  echo "$line" >> "$RUN/summary.txt"
  grep -E "Passed|Failed|Assertion|not found|Error|pendentes" "$RUN/$f.log" | tail -15
  echo "$line"
done
printf "FINALIZADO\n%s\n" "$RUN" > "$STATUS"
echo; echo "Resultados em $RUN"; echo "Evidencias em $EVD"; cat "$RUN/summary.txt"
echo "Relatorio HTML: copie $RUN para o Windows e rode gerar_relatorio.bat reports\\$(basename "$RUN")"
