#!/usr/bin/env bash
# Records the demo tour on the booted iOS simulator and turns it into the
# README's screenshots, video and GIF. Needs the backend running with clean
# demo data (sail artisan demo:reset) and ffmpeg.
#   ./scripts/record-demo.sh [simulator-id]
set -euo pipefail
cd "$(dirname "$0")/.."

device="${1:-$(xcrun simctl list devices booted | grep -Eo '[0-9A-F-]{36}' | head -1)}"
[ -n "$device" ] || { echo "Boot an iOS simulator first."; exit 1; }
out=docs/demo
shots="$out/screens"
tmp="$(mktemp -d)"
mkdir -p "$shots"

# Clean status bar for the recording.
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 || true

# Job control on: otherwise a script's background jobs ignore Ctrl-C (SIGINT),
# which is how the recorder is told to finish the file.
set -m
xcrun simctl io "$device" recordVideo --codec=h264 --force "$tmp/raw.mp4" &
rec=$!
now() { perl -MTime::HiRes=time -e 'printf "%.2f\n", time'; }
start=$(now)
sleep 2

status=0
(cd mobile && flutter test integration_test/demo_tour_test.dart -d "$device") 2>&1 | tee "$tmp/test.log" |
  while IFS= read -r line; do
    case "$line" in
      *SNAP:*)
        name="${line#*SNAP:}"
        echo "$name $(echo "$(now) - $start" | bc)" >> "$tmp/marks"
        xcrun simctl io "$device" screenshot "$tmp/$name.png" >/dev/null 2>&1
        echo "📸 $name" ;;
      *"+"*|*Error*|*Expected*) echo "$line" ;;
    esac
  done

grep -q "All tests passed" "$tmp/test.log" || status=1
kill -INT "$rec"; wait "$rec" 2>/dev/null || true
if [ "$status" -ne 0 ]; then
  cp "$tmp/test.log" "$out/last-run.log"
  echo "The tour failed; see $out/last-run.log"; exit 1
fi
xcrun simctl status_bar "$device" clear || true

# Screenshots at a README-friendly size.
for f in "$tmp"/*.png; do
  [ "$(basename "$f")" = raw.png ] && continue
  sips -Z 1000 "$f" --out "$shots/$(basename "$f")" >/dev/null
done

# When each screen was on: the video starts a few seconds before the first
# one (skipping the app build), the GIF spans connecting → live reply.
mark() { awk -v n="$1" '$1==n {print $2}' "$tmp/marks"; }
from=$(echo "$(mark home) - 6" | bc)
gif_from=$(echo "$(mark trainer_connect) - $from - 4" | bc)
gif_len=$(echo "$(mark trainer_chat) - $(mark trainer_connect) + 6" | bc)

ffmpeg -loglevel error -y -ss "$from" -i "$tmp/raw.mp4" -vf "scale=390:-2,fps=30" -c:v libx264 -crf 30 -preset slow -an -movflags +faststart "$out/tour.mp4"
ffmpeg -loglevel error -y -ss "$gif_from" -t "$gif_len" -i "$out/tour.mp4" -vf "fps=12,scale=300:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer" "$out/trainer-chat.gif"

rm -rf "$tmp"
ls -la "$out" "$shots"
