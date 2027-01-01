# mp3-to-sheet

Turns a solo piano recording into a sheet music PDF.

Audio goes through a local, CPU-only pipeline:

1. **Audio → notes:** ffmpeg decodes to mono, and a pre-trained transcription model (Transkun V2) produces a performance MIDI with velocity and pedal.
2. **Music analysis:** tempo, beats, downbeats, meter and key, each with a confidence value.
3. **Quantization → score model:** rhythm, voices, hand split and accidentals are turned into MusicXML.
4. **Dynamics, pedal and rendering:** the score is rendered to PDF (Verovio, or MuseScore CLI as an alternative).

A Python backend does the work, with a minimal frontend served on localhost. The project is for private use: recordings stay on the local machine.

## Repository layout

- [backend/](backend/): Python 3.12 project managed with `uv`. See [backend/CLAUDE.md](backend/CLAUDE.md) for commands and architecture notes.
- [frontend/](frontend/): minimal UI (work in progress).
- [backend/docs/skills/PROJECT_BRIEF.md](backend/docs/skills/PROJECT_BRIEF.md): goals, scope, technical choices and roadmap.

## Getting started

```sh
cd backend
uv sync               # install dependencies
uv run poe check      # lint, format check and tests
```

The ffmpeg binary must be installed separately on the system; the `ffmpeg` Python package is only a wrapper.
