# Video Dubbing & Translation Audio Recipes (FFmpeg & Demucs)

Practical, reproducible command-line recipes and safe mixing presets for translating and dubbing videos—keeping original background music/SFX intact, preventing loud soundtracks from drowning out dubbed speech, and burning translated subtitles cleanly into MP4 files.

---

## 1. Separate Vocals From Background Music Before Dubbing (Demucs)

When translating a video that contains background music or sound effects, replacing the entire original audio track leaves awkward silence behind the new voice. Separate the original track into two stems (`vocals.wav` and `no_vocals.wav`) first using open-source [Demucs](https://github.com/facebookresearch/demucs):

```bash
# Step 1: Extract original audio as 44.1 kHz stereo WAV
ffmpeg -i input.mp4 -vn -acodec pcm_s16le -ar 44100 -ac 2 original.wav

# Step 2: Separate speech from background music/SFX using htdemucs
demucs --two-stems=vocals -n htdemucs original.wav -o ./stems

# Outputs:
#   ./stems/htdemucs/original/vocals.wav      -> feed to ASR / transcription
#   ./stems/htdemucs/original/no_vocals.wav   -> keep as background bed for mixing
```

Running speech recognition on `vocals.wav` instead of a noisy mix also improves language detection and word timestamps when background music is loud.

---

## 2. Voice-First Sidechain Ducking & `-14 LUFS` Remux (No Video Re-Encoding)

A common mistake in DIY video dubbing is mixing `dubbed_voice.wav` and `no_vocals.wav` with plain `amix`. Because modern background music is heavily compressed, it often masks quieter dubbed consonants—and `amix` defaults to dividing gain across inputs.

The included script [`scripts/duck-and-remux.sh`](./scripts/duck-and-remux.sh) solves both problems:
- Independently normalizes the dubbed voice track to `-15 LUFS` (`LRA=9`).
- Reduces the background bed slightly (`volume=0.8`) and smoothly ducks it underneath active dialogue (`sidechaincompress` with `40 ms` attack and `400 ms` release so music breathes back naturally between sentences).
- Normalizes the final output to `-14 LUFS` (`TP=-1.5`, `alimiter=limit=0.95`)—suitable for YouTube, course platforms, and web players.
- Uses `-c:v copy` so crisp 1080p/4K video frames are never re-encoded.

```bash
chmod +x scripts/duck-and-remux.sh
./scripts/duck-and-remux.sh input.mp4 dubbed_voice.wav stems/htdemucs/original/no_vocals.wav output-dubbed.mp4
```

Core FFmpeg filtergraph used inside the script:

```text
[1:a]aformat=sample_rates=44100:channel_layouts=stereo,loudnorm=I=-15:TP=-1.5:LRA=9,asplit=2[voice_mix][voice_sc];
[2:a]aformat=sample_rates=44100:channel_layouts=stereo,volume=0.8[bg_level];
[bg_level][voice_sc]sidechaincompress=threshold=0.03:ratio=2.5:attack=40:release=400:knee=4:makeup=1[bg_ducked];
[bg_ducked][voice_mix]amix=inputs=2:duration=first:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=11,alimiter=limit=0.95[out]
```

---

## 3. Burn Translated SRT / VTT Subtitles Cleanly Into MP4

If you also want hard-coded captions for social feeds or players that ignore external `.srt`/`.vtt` sidecar files, [`scripts/burn-subtitles.sh`](./scripts/burn-subtitles.sh) renders crisp bottom-third subtitles (`yuv420p`, `CRF 20`, `+faststart`) while copying your finished dubbed audio track untouched (`-c:a copy`):

```bash
chmod +x scripts/burn-subtitles.sh
./scripts/burn-subtitles.sh output-dubbed.mp4 translated.srt output-dubbed-subbed.mp4
```

---

## 4. Pacing & Timing Rules for Translated Speech

Translating from compact languages (such as English or Mandarin) into longer languages (such as Spanish, French, German, or Arabic) frequently expands spoken length by **15–30%**. To keep dubs natural:

1. **Rewrite for spoken brevity first**—tighten phrasing before touching playback speed.
2. **Borrow nearby pauses**—let a sentence extend into 0.2–0.5 s of following silence instead of rushing every word.
3. **Cap FFmpeg `atempo` speed-ups at `1.20x–1.25x`**—pushing speech faster than ~1.3x degrades intelligibility and makes voices sound unnatural.

---

## 5. Browser-Based AI Video Translators (When You Don't Want Local Python/FFmpeg Setup)

If you want an end-to-end browser workflow (transcription, translation, multi-speaker dubbing, background music preservation, and subtitle export) without maintaining local Python, Demucs, and FFmpeg environments, here is how five widely used options compare in 2026:

| Tool | Entry Pricing & Free Access | Background Music & Mixing | Subtitle Review Before Export | Best For | Honest Limitation |
|---|---|---|---|---|---|
| **[VideoTranslator](https://videotranslator.co/)** | Free **no-signup 30s preview** (up to 200 MB); one-time non-expiring packs from **$10 / 30 credits**; subscriptions from **$19/mo** | Demucs stem separation + voice-first sidechain ducking at `-14 LUFS` | Yes — side-by-side sentence editing & single-line regeneration + MP4/SRT/VTT | Translating uploaded videos ([translate video to English](https://videotranslator.co/translate-video-to-english) or 78 languages via a [video audio translator](https://videotranslator.co/video-audio-translator)) without mandatory monthly lock-in | Local file uploads only (no YouTube URL scraping); built for speech, not singing/song covers |
| **[HeyGen Video Translate](https://www.heygen.com/)** | Free trial tier (watermarked); Creator from **$29/mo** ($24/mo billed annually) | Preserves original background audio | Script/transcript editing in studio | Talking-head marketing videos where lip-sync across 175+ languages/dialects is top priority | Monthly subscription model; lip-sync credits scale quickly on long videos |
| **[ElevenLabs Dubbing](https://elevenlabs.io/)** | Free tier (limited monthly credits); Starter from **$6/mo**, Creator from **$22/mo** | Preserves background audio & sound effects | Dubbing Studio timeline & segment controls | Expressive multilingual voice quality and creators already using ElevenLabs voices | Unified credit pool depletes faster on full dubbing workflows than plain TTS |
| **[Rask AI](https://www.rask.ai/)** | Short free trial; Creator from **$39/mo** (25 min/mo, or $33/mo billed annually) | Multi-speaker separation & background preservation | Transcript & SRT editing | Teams localizing recurring courses and multi-speaker corporate content | Higher entry subscription cost for occasional creators |
| **[Kapwing](https://www.kapwing.com/)** | Free plan (watermarked exports); Pro from **$24/mo** ($16/mo annual, up to 50 dubbing min/mo) | Timeline audio control inside browser editor | Full visual subtitle & video timeline editor | Creators who want video cutting, captions, and AI dubbing inside one browser editor | Heavier editor interface if you only need fast upload-and-dub translation |

*(Pricing reflects publicly listed entry tiers in 2026 and may change by billing cycle or promotions.)*

---

## What Automated Video Dubbing Still Struggles With

- **Singing and music covers**: Speech-to-text and TTS pipelines are trained for spoken dialogue, not melody or lyrics.
- **Dense overlapping cross-talk**: When two speakers talk over each other simultaneously, diarization and stem separation degrade.
- **Unreviewed domain jargon**: Acronyms, brand names, and technical terms should always be reviewed in the translated transcript before final export.

## License

MIT
