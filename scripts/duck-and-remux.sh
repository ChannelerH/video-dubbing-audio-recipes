#!/usr/bin/env bash
set -euo pipefail

# Mix a translated/dubbed voice track over separated background music/SFX
# with voice-first sidechain ducking and -14 LUFS output loudness, while
# stream-copying the original video frames untouched (-c:v copy).
#
# Usage:
#   ./scripts/duck-and-remux.sh input.mp4 dubbed_voice.wav bg_music.wav output.mp4

if [[ $# -ne 4 ]]; then
  echo "Usage: $0 <input.mp4> <dubbed_voice.wav> <bg_music.wav> <output.mp4>" >&2
  exit 1
fi

INPUT_VIDEO="$1"
DUBBED_VOICE="$2"
BG_MUSIC="$3"
OUTPUT_VIDEO="$4"

for f in "$INPUT_VIDEO" "$DUBBED_VOICE" "$BG_MUSIC"; do
  if [[ ! -f "$f" ]]; then
    echo "Error: file not found: $f" >&2
    exit 1
  fi
done

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "Error: ffmpeg is required on PATH." >&2
  exit 1
fi

# 1. Normalize dubbed speech to -15 LUFS and split it into mix + sidechain key.
# 2. Trim background bed slightly (0.8) and duck smoothly when speech is active.
# 3. Mix voice + ducked background, normalize final mix to -14 LUFS with true-peak limiter.
# 4. Copy original video stream (-c:v copy) so 1080p/4K frames are never re-encoded.
FILTER_COMPLEX="[1:a]aformat=sample_rates=44100:channel_layouts=stereo,loudnorm=I=-15:TP=-1.5:LRA=9,asplit=2[voice_mix][voice_sc];\
[2:a]aformat=sample_rates=44100:channel_layouts=stereo,volume=0.8[bg_level];\
[bg_level][voice_sc]sidechaincompress=threshold=0.03:ratio=2.5:attack=40:release=400:knee=4:makeup=1[bg_ducked];\
[bg_ducked][voice_mix]amix=inputs=2:duration=first:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=11,alimiter=limit=0.95[out]"

ffmpeg -nostdin -y -v error \
  -i "$INPUT_VIDEO" \
  -i "$DUBBED_VOICE" \
  -i "$BG_MUSIC" \
  -filter_complex "$FILTER_COMPLEX" \
  -map 0:v:0 -map "[out]" \
  -c:v copy \
  -c:a aac -b:a 192k \
  -movflags +faststart \
  "$OUTPUT_VIDEO"

echo "Done: $OUTPUT_VIDEO (video stream-copied, voice-first ducked mix at -14 LUFS)"
