#!/usr/bin/env bash
set -euo pipefail
R=$(cd -- "$(dirname -- "$0")" && pwd)
SRC=${1:?frozen source}; OUT=$(realpath -m "${2:?new output directory}")
ISLAND_PREVIEW_LOCALE=en_US.UTF-8 ISLAND_PREVIEW_WIDTH="${ISLAND_PREVIEW_WIDTH:-640}" ISLAND_PREVIEW_HEIGHT="${ISLAND_PREVIEW_HEIGHT:-690}" ISLAND_CAPTURE_EXT="${ISLAND_CAPTURE_EXT:-bmp}" ISLAND_PREVIEW_QML=rich-picker-motion.qml "$R/render-preview.sh" "$SRC" "$OUT"
"$R/high-cadence-encode.py" "$OUT" > "$OUT/native-metrics.log"
# Only real frame timestamps; no fps filter/interpolation and passthrough VFR.
ffmpeg -v error -y -f concat -safe 0 -i "$OUT/native.ffconcat" -fps_mode passthrough -enc_time_base 1:1000 -an -c:v libx264 -preset fast -tune zerolatency -bf 0 -crf 19 -pix_fmt yuv420p -video_track_timescale 1000 -movflags +faststart "$OUT/tide-island-native-motion.mp4"
ffprobe -v error -show_entries stream=width,height,codec_name,nb_frames,avg_frame_rate,r_frame_rate,time_base,duration -of default=nw=1 "$OUT/tide-island-native-motion.mp4" > "$OUT/encoded-metrics.txt"
"$R/validate-video-timestamps.py" "$OUT" > "$OUT/timestamp-verification.txt"
"$R/analyze-active-frame-cadence.py" "$OUT" > "$OUT/active-cadence.log"
cat "$OUT/native-metrics.log" "$OUT/encoded-metrics.txt" "$OUT/timestamp-verification.txt"
