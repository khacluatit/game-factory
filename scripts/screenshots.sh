#!/usr/bin/env bash
# Chụp screenshot App Store (6.9" bắt buộc) bằng simulator, app tự chơi ở -screenshotMode.
# Dùng: scripts/screenshots.sh OrbitDodge
set -euo pipefail
source "$(dirname "$0")/_common.sh"
load_game "${1:?Tên game}"

DEVICE="${SHOT_DEVICE:-iPhone 16 Pro Max}"
OUT="$GAME_DIR/screenshots/en-US"
mkdir -p "$OUT"
rm -f "$OUT"/*.png

"$ROOT/scripts/gen.sh" "$GAME_NAME"
cd "$GAME_DIR"

# SHOT_DEVICE đặt trong game.env mà máy CI chưa có (vd iPhone SE) → tạo mới
if [[ -n "${SHOT_DEVICE:-}" ]] && ! xcrun simctl list devices available | grep -qF "$SHOT_DEVICE ("; then
  xcrun simctl create "$SHOT_DEVICE" "$SHOT_DEVICE" || true
fi
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
for rt,devs in d.items():
    for x in devs:
        if x['name']=='$DEVICE': print(x['udid']); sys.exit()
# fallback: bất kỳ iPhone Pro Max nào (màn 6.9\")
for rt,devs in sorted(d.items(), reverse=True):
    for x in devs:
        if 'iOS' in rt and 'Pro Max' in x['name']: print(x['udid']); sys.exit()
")
[[ -n "$UDID" ]] || { echo "❌ Không thấy simulator '$DEVICE'"; exit 1; }

xcrun simctl boot "$UDID" 2>/dev/null || true
perl -e 'alarm shift; exec @ARGV' 400 xcrun simctl bootstatus "$UDID" -b || true
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 || true

xcodebuild -project "$GAME_NAME.xcodeproj" -scheme "$GAME_NAME" -configuration Release \
  -destination "id=$UDID" -derivedDataPath build CODE_SIGNING_ALLOWED=NO -quiet build > shot-build.log 2>&1 || {
    # Đẩy lỗi thành annotation để đọc được từ Checks API
    grep -E "error: " shot-build.log | sort -u | head -20 | while IFS= read -r l; do echo "::error::${l#$ROOT/}"; done; exit 65; }
APP=$(find build/Build/Products -name "$GAME_NAME.app" -maxdepth 3 | head -1)

xcrun simctl install "$UDID" "$APP"
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true

# Lệnh simctl có lúc treo trên máy CI: quá giờ thì bỏ qua để còn chụp màn khác
lim() { perl -e 'alarm shift; exec @ARGV' "$@"; }

# App tự định nghĩa danh sách ảnh (SHOT_LIST trong game.env): mở app với -shot <tên> rồi chụp
if [[ -n "${SHOT_LIST:-}" ]]; then
  # SHOT_LANGS="en-US:en vi:vi" → thư mục metadata : mã ngôn ngữ cho app
  for pair in ${SHOT_LANGS:-en-US:en}; do
    dir="${pair%%:*}"; lang="${pair##*:}"
    LOUT="$GAME_DIR/screenshots/$dir"; mkdir -p "$LOUT"; rm -f "$LOUT"/*.png
    i=1
    for s in $SHOT_LIST; do
      echo "$(date +%T) $s"
      lim 90 xcrun simctl launch "$UDID" "$BUNDLE_ID" -shot "$s" ${SHOT_ARGS:-} -AppleLanguages "($lang)" -AppleLocale "$lang" >/dev/null || { echo "::warning::không mở được $s"; i=$((i+1)); continue; }
      sleep "${SHOT_WAIT:-10}"
      lim 90 xcrun simctl io "$UDID" screenshot "$LOUT/$(printf %02d $i)_${s}.png" || echo "::warning::không chụp được $s"
      lim 30 xcrun simctl terminate "$UDID" "$BUNDLE_ID" || true
      i=$((i+1))
    done
  done
  # SHOT_DEMO="60": mở app với -demo 1 (tự chơi từ đầu), chụp đều 60 ảnh nhỏ để soi mạch chuyển cảnh
  if [[ -n "${SHOT_DEMO:-}" ]]; then
    DOUT="$GAME_DIR/screenshots/demo"; mkdir -p "$DOUT"; rm -f "$DOUT"/*
    lim 90 xcrun simctl launch "$UDID" "$BUNDLE_ID" -demo 1 ${SHOT_DEMO_ARGS:-} -AppleLanguages "(vi)" -AppleLocale vi >/dev/null || true
    T0=$(date +%s)
    for i in $(seq 1 "$SHOT_DEMO"); do
      (( $(date +%s) - T0 > ${SHOT_DEMO_MAX:-420} )) && break
      sleep "${SHOT_DEMO_GAP:-2}"
      lim 40 xcrun simctl io "$UDID" screenshot --type=jpeg "$DOUT/$(printf %03d $i)_$(( $(date +%s) - T0 ))s.jpg" >/dev/null || true
    done
    # SHOT_DEMO_LOOP="6": mở lại app từng ấy lần, mỗi lần 70 giây, để bắt lỗi hiếm
    for i in $(seq 1 "${SHOT_DEMO_LOOP:-0}"); do
      lim 30 xcrun simctl terminate "$UDID" "$BUNDLE_ID" || true
      lim 90 xcrun simctl launch "$UDID" "$BUNDLE_ID" -demo 1 -AppleLanguages "(vi)" >/dev/null || true
      sleep 70
      lim 40 xcrun simctl io "$UDID" screenshot --type=jpeg "$DOUT/loop_$i.jpg" >/dev/null || true
    done
    sips -Z 640 "$DOUT"/*.jpg >/dev/null 2>&1 || true
    ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep "$GAME_NAME" | tail -3 || true
    # App văng thì in lý do và các hàm đang chạy thành annotation
    CR=$(ls -t ~/Library/Logs/DiagnosticReports/"$GAME_NAME"*.ips 2>/dev/null | head -1 || true)
    if [[ -n "$CR" ]]; then python3 - "$CR" <<'PY' || true
import json,sys
t=open(sys.argv[1]).read().split("\n",1)[1];d=json.loads(t)
im=[i.get("name","?") for i in d["usedImages"]]
th=[x for x in d["threads"] if x.get("triggered")][0]
fr=" < ".join(f'{im[f["imageIndex"]]}:{f.get("symbol","?")}:{f.get("sourceFile","")}:{f.get("sourceLine","")}' for f in th["frames"][:28])
print("::error title=APP VANG::"+str(d.get("exception"))+" "+str(d.get("asi"))[:500]+" || "+fr[:3000])
PY
    fi
  fi
  # SHOT_VIDEO="wave": quay 14 giây để soi hoạt ảnh (chỉ để kiểm tra, không nộp App Store)
  if [[ -n "${SHOT_VIDEO:-}" ]]; then
    for v in $SHOT_VIDEO; do
      lim 30 xcrun simctl terminate "$UDID" "$BUNDLE_ID" || true
      sleep 3
      lim 90 xcrun simctl launch "$UDID" "$BUNDLE_ID" -shot "$v" ${SHOT_ARGS:-} -ink3DStat 1 -AppleLanguages "(vi)" -AppleLocale vi >/dev/null || true
      sleep "${SHOT_VIDEO_LEAD:-4}"
      xcrun simctl io "$UDID" recordVideo --codec h264 --force "$LOUT/clip_$v.mp4" & REC=$!
      sleep "${SHOT_VIDEO_LEN:-16}"; kill -INT $REC; wait $REC || true
      echo "::notice title=$v::$(defaults read "$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)/Library/Preferences/$BUNDLE_ID" ink3DNote 2>/dev/null || echo 'không có số đo')"
    done
    ls -la "$LOUT"
  fi
  echo "✅ Screenshots: $GAME_DIR/screenshots"
  exit 0
fi

# Ảnh 1: menu
xcrun simctl launch "$UDID" "$BUNDLE_ID" -screenshotModeMenu >/dev/null
sleep 3; xcrun simctl io "$UDID" screenshot "$OUT/01_menu.png"
xcrun simctl terminate "$UDID" "$BUNDLE_ID"

# Ảnh 2-4: đang chơi (tự chơi)
xcrun simctl launch "$UDID" "$BUNDLE_ID" -screenshotMode >/dev/null
for i in 2 3 4; do
  sleep 4; xcrun simctl io "$UDID" screenshot "$OUT/0${i}_play.png"
done
xcrun simctl terminate "$UDID" "$BUNDLE_ID"
echo "✅ Screenshots: $OUT"
