#!/usr/bin/env bash
set -euo pipefail

# Burn translated SRT or VTT subtitles cleanly into an MP4 video while
# stream-copying the existing audio track untouched (-c:a copy).
#
# Usage:
#   ./scripts/burn-subtitles.sh input.mp4 translated.srt output-subbed.mp4

if [[ $# -ne 3 ]]; then
  echo "Usage: $0 <input.mp4> <subtitles.srt|vtt> <output.mp4>" >&2
  exit 1
fi

INPUT_VIDEO="$1"
SUBTITLE_FILE="$2"
OUTPUT_VIDEO="$3"

for f in "$INPUT_VIDEO" "$SUBTITLE_FILE"; do
  if [[ ! -f "$f" ]]; then
    echo "Error: file not found: $f" >&2
    exit 1
  fi
done

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "Error: ffmpeg is required on PATH." >&2
  exit 1
fi

# Escape colons and single quotes for FFmpeg's subtitles filter syntax.
ESCAPED_SUB=$(printf '%s' "$SUBTITLE_FILE" | sed "s/\\\\/\\\\\\\\/g; s/:/\\\\:/g; s/'/\\\\'/g")

STYLE="FontName=Arial,FontSize=20,PrimaryColour=&H00FFFFFF,OutlineColour=&H00000000,BackColour=&H80000000,BorderStyle=1,Outline=2,Shadow=1,MarginV=28"

ffmpeg -nostdin -y -v error \
  -i "$INPUT_VIDEO" \
  -vf "subtitles='${ESCAPED_SUB}':force_style='${STYLE}'" \
  -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p \
  -c:a copy \
  -movflags +faststart \
  "$OUTPUT_VIDEO"

echo "Done: $OUTPUT_VIDEO (burned subtitles, audio stream-copied)"
