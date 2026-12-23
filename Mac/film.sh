#!/bin/bash
set -euo pipefail
app="$1"
mkdir -p .build/film
"$app" --film .build/film | ffmpeg -loglevel error -y -f rawvideo -pixel_format rgba \
    -video_size 1080x710 -framerate 30 -i - -c:v libx264 -threads 4 -crf 17 -pix_fmt yuv420p .build/film/silent.mp4

# Apply a single gain per excerpt. Leave all within-take dynamics intact.
cd .build/film
inputs=()
for i in 0 1 2 3 4 5; do
    end=2.46
    if [[ $i -lt 2 ]]; then end=5.96; fi
    gain=$(ffmpeg -hide_banner -i "part$i.wav" -af ebur128=peak=true -f null - 2>&1 |
        awk '/^    I:/{lufs=$2} /^    Peak:/{pk=$2} END {if (!lufs || !pk) exit 1; print (-22-lufs < -2-pk ? -22-lufs : -2-pk)}')
    echo "Part $i gain $gain dB"
    ffmpeg -loglevel error -y -i "part$i.wav" -af "volume=${gain}dB,afade=t=out:st=$end:d=0.04" -c:a pcm_s24le "take$i.wav"
    inputs+=(-i "take$i.wav")
done
ffmpeg -loglevel error -y "${inputs[@]}" -filter_complex 'concat=n=6:v=0:a=1' -c:a pcm_s24le comparison.wav
ffmpeg -loglevel error -y -i silent.mp4 -i comparison.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart ../../demo/Resonant.mp4
