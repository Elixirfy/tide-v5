#!/usr/bin/env bash
set -euo pipefail
R=$(cd -- "$(dirname -- "$0")" && pwd)
SRC=${1:?Provide actual project directory}; OUT=$(realpath -m "${2:?Provide empty/new frame output directory}")
ISLAND_PREVIEW_QML=motion.qml "$R/render-preview.sh" "$SRC" "$OUT"
# Respect actual elapsed timestamp captured with each Qt frame. Generate a native-pixel crop.
python - "$OUT" <<'PY'
import sys,pathlib
out=pathlib.Path(sys.argv[1]); files=sorted(out.glob('motion-*.png'))
assert len(files)>30, f'Insufficient frames: {len(files)}'
with (out/'motion.ffconcat').open('w') as fp:
    print('ffconcat version 1.0',file=fp)
    for n,path in enumerate(files):
        ms=int(path.stem.split('-')[-1]); next_ms=int(files[n+1].stem.split('-')[-1]) if n+1<len(files) else 18250
        print(f"file '{path.name}'",file=fp)
        print(f'duration {max(1,next_ms-ms)/1000:.4f}',file=fp)
    print(f"file '{files[-1].name}'",file=fp)
print('Captured',len(files),'distinct actual frame timestamps')
PY
ffmpeg -v error -y -f concat -safe 1 -i "$OUT/motion.ffconcat" -vf 'fps=24,crop=940:710:170:0' -an -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart "$OUT/tide-island-morph.mp4"
ffmpeg -v error -y -f concat -safe 1 -i "$OUT/motion.ffconcat" -vf 'fps=20,crop=940:710:170:0,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle' -loop 0 "$OUT/tide-island-morph.gif"
ffprobe -v error -show_entries stream=width,height,codec_name,nb_frames:format=duration,size -of default=nw=1 "$OUT/tide-island-morph.gif"
