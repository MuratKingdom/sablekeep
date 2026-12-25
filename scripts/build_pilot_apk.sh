#!/usr/bin/env bash
# TokenGate — Faz 6.11 gerçek-host pilot APK build (bash / CI).
# Host'lar secret DEĞİL ama loglarda MASKELENİR. Cleartext (http/ws) reddedilir.
#
# Kullanım:
#   bash scripts/build_pilot_apk.sh https://<REAL_API_HOST> wss://<REAL_GATEWAY_HOST>/ws
#
# Önkoşul: backend smoke (R-23) PASS; android/key.properties hazır (yoksa debug fallback).
set -euo pipefail

API_BASE_URL="${1:-}"
GATEWAY_WS_URL="${2:-}"

if [[ -z "$API_BASE_URL" || -z "$GATEWAY_WS_URL" ]]; then
  echo "Kullanım: $0 <https://API_HOST> <wss://GATEWAY_HOST/ws>" >&2
  exit 2
fi
[[ "$API_BASE_URL"   =~ ^https:// ]] || { echo "API_BASE_URL https:// ile başlamalı." >&2; exit 2; }
[[ "$GATEWAY_WS_URL" =~ ^wss://   ]] || { echo "GATEWAY_WS_URL wss:// ile başlamalı." >&2; exit 2; }

# Host maskeleme: ab***yz
mask_host() {
  local url="$1"; local h
  h="$(printf '%s' "$url" | sed -E 's#^[a-z]+://([^/:]+).*#\1#')"
  if [[ ${#h} -le 4 ]]; then echo "***"; else echo "${h:0:2}***${h: -2}"; fi
}
MASKED_API="$(mask_host "$API_BASE_URL")"
MASKED_GW="$(mask_host "$GATEWAY_WS_URL")"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE="$ROOT/apps/mobile"
APK="$MOBILE/build/app/outputs/flutter-apk/app-release.apk"

echo "[build] API host (maskeli)     : $MASKED_API"
echo "[build] Gateway host (maskeli) : $MASKED_GW"

if [[ ! -f "$MOBILE/android/key.properties" ]]; then
  echo "[UYARI] android/key.properties yok → release DEBUG anahtarıyla imzalanır." >&2
fi

( cd "$MOBILE" && flutter build apk --release \
    --dart-define=TG_API_BASE_URL="$API_BASE_URL" \
    --dart-define=TG_GATEWAY_WS_URL="$GATEWAY_WS_URL" )

[[ -f "$APK" ]] || { echo "APK üretilmedi: $APK" >&2; exit 1; }
echo "[ok] APK: $APK"

# aapt / apksigner (build-tools en yeni sürüm)
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Android/Sdk}}"
BT="$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1 || true)"
echo ""
echo "==================== BUILD ÖZET ===================="
if [[ -n "$BT" && -x "$BT/aapt" ]]; then
  "$BT/aapt" dump badging "$APK" | grep -E "^package:|application-label:|sdkVersion|targetSdk" || true
fi
if [[ -n "$BT" && -x "$BT/apksigner" ]]; then
  CERTS="$("$BT/apksigner" verify --print-certs "$APK")"
  echo "$CERTS" | grep -E "certificate DN:|SHA-256 digest:" || true
  if echo "$CERTS" | grep -q "CN=Android Debug"; then
    echo "[HATA] DEBUG anahtarı tespit edildi — key.properties eksik!" >&2
  else
    echo "[ok] Debug anahtarı DEĞİL."
  fi
else
  echo "[uyarı] apksigner bulunamadı — imza doğrulaması atlandı."
fi
echo "API host  : $MASKED_API"
echo "GW  host  : $MASKED_GW"
echo "===================================================="
echo "Rapora yalnız MASKELİ host yazın."
