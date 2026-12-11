import gradio as gr
import numpy as np
import spaces
from vieneu import Vieneu
from vieneu._v3_turbo_engine import hub_load_v3_turbo


# ZeroGPU defers transfers to CUDA. Read the safetensors on CPU before the SDK
# moves the model, as in VieNeu's official ZeroGPU Space.
load_model = hub_load_v3_turbo.load_model


def load_weights(model, filename, *args, **kwargs):
    kwargs.pop("device", None)
    return load_model(model, filename, *args, **kwargs)


hub_load_v3_turbo.load_model = load_weights
model = Vieneu(mode="v3turbo", device="cuda", backend="pytorch")
presets = {
    "north": model.get_preset_voice("Mai Anh"),
    "central": model.get_preset_voice("Ngọc Trân"),
    "south": model.get_preset_voice("Thùy Dung"),
}


def gpu_duration(text, *_args, **_kwargs):
    return min(110, 20 + len(text or "") // 22)


@spaces.GPU(duration=gpu_duration)
def render(text: str, voice: str):
    audio = model.infer(text, voice=presets[voice])
    if audio.ndim != 1 or not audio.size or not np.isfinite(audio).all():
        raise gr.Error("VieNeu returned invalid audio.")
    peak = np.max(np.abs(audio))
    if peak == 0:
        raise gr.Error("VieNeu returned silent audio.")
    return audio * (29_490 / peak)


def synthesize(text: str, voice: str):
    text = text.strip()
    if not 1 <= len(text) <= 2000 or voice not in presets:
        raise gr.Error("Provide 1–2,000 characters and a supported voice.")
    audio = render(text, voice)
    return model.sample_rate, audio.astype(np.int16)


with gr.Blocks(delete_cache=(300, 300)) as demo:
    gr.Markdown("# AgriDo VieNeu TTS")
    text = gr.Textbox(label="Text", lines=5)
    voice = gr.Dropdown(
        [("Mai Anh · Bắc", "north"), ("Ngọc Trân · Trung", "central"), ("Thùy Dung · Nam", "south")],
        label="Voice",
        value="north",
    )
    audio = gr.Audio(label="Audio", format="wav", interactive=False)
    gr.Button("Generate").click(synthesize, inputs=[text, voice], outputs=audio, api_name="synthesize")

demo.queue(max_size=8).launch()
