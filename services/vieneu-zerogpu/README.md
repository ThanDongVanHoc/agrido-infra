---
title: AgriDo VieNeu TTS
sdk: gradio
sdk_version: 5.49.1
python_version: '3.12'
app_file: app.py
models:
  - pnnbao-ump/VieNeu-TTS-v3-Turbo
---

Generates Vietnamese narration for AgriDo using three regional presets from
VieNeu-TTS v3 Turbo. The private Space exposes the queued `/synthesize` Gradio
endpoint. Requests take up to 2,000 characters and a region
(`north`, `central`, or `south`) and return mono 48 kHz WAV audio.
