#!/usr/bin/env bash
# Builds a vertical 0.4.0 theme walkthrough for YouTube Shorts and Instagram.
set -euo pipefail
cd "$(dirname "$0")/../.."

out=build/launch_video/theme-reel
music="${OPENDASH_VIDEO_MUSIC:-$HOME/Downloads/bensound-dontgoaway.mp3}"
final="${OPENDASH_VIDEO_OUT:-$HOME/Movies/OpenDash-launch/theme-update}"
voice_source="${OPENDASH_VIDEO_VOICE_DIR:-$final/voice}"

[[ -f "$music" ]] || { echo "no music at $music" >&2; exit 1; }
flutter test tool/launch_video/render_test.dart \
  --dart-define=OPENDASH_NO_DEV_PANEL=true \
  --dart-define=OPENDASH_VIDEO_FULL=true \
  --dart-define=OPENDASH_VIDEO_REEL=true \
  --dart-define=OPENDASH_THEME_UPDATE_REEL=true

frames=$(find "$out/frames" -name '*.png' | wc -l | tr -d ' ')
seconds=$(python3 -c "print($frames / 60)")
/bin/mkdir -p "$final"
ffmpeg -y -v error -stats \
  -framerate 60 -i "$out/frames/%05d.png" \
  -ss 13 -t "$seconds" -i "$music" \
  -c:v libx264 -preset slow -crf 16 -pix_fmt yuv420p -r 60 \
  -af "volume=-11dB,afade=t=in:d=0.5,afade=t=out:st=$(python3 -c "print($seconds - 3)"):d=3" \
  -c:a aac -b:a 256k -movflags +faststart -shortest "$out/opendash-theme-update-reel-music.mp4"

complete_voice=true
for i in 01 02 03 04 05 06 07 08 09 10; do
  [[ -f "$voice_source/theme-$i.mp3" ]] || complete_voice=false
done
if [[ "$complete_voice" == true ]]; then
  voice="$out/voice"
  /bin/mkdir -p "$voice"
  for i in 01 02 03 04 05 06 07 08 09 10; do
    /bin/cp "$voice_source/theme-$i.mp3" "$voice/theme-$i.mp3"
  done
  python3 -I tool/launch_video/voiceover.py \
    "$out/opendash-theme-update-reel-music.mp4" "$music" "$voice" theme \
    "$final/opendash-theme-update-reel.mp4" 13 0.2 3.4 7.3 13.0 17.5 21.3 24.4 29.5 33.85 37.39
else
  /bin/cp "$out/opendash-theme-update-reel-music.mp4" "$final/opendash-theme-update-reel.mp4"
fi

ffprobe -v error -show_entries stream=codec_type,width,height,r_frame_rate,duration -of compact \
  "$final/opendash-theme-update-reel.mp4"
echo "$frames frames, $seconds s -> $final/opendash-theme-update-reel.mp4"
