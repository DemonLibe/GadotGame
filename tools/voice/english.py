"""Generate English speech with Piper, en_US-libritts_r-medium and FFmpeg.
Usage: python tools/voice/english.py /path/to/en_US-libritts_r-medium.onnx
"""
import json
import re
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from piper import PiperVoice, SynthesisConfig
from generate import SPEAKERS, prepare

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "voice" / "en"
VOICES = {"dispatcher": 3, "player": 6, "masha": 9}


def main():
    voice = PiperVoice.load(sys.argv[1])
    pairs = re.findall(r'^msgid (".*")\nmsgstr (".*")', (ROOT / "locale/en.po").read_text(), re.M)
    script = {json.loads(a): json.loads(b) for a, b in pairs}
    data = json.loads((ROOT / "voice/lines.json").read_text())["lines"]
    DEST.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / "line.wav"
        for key, entry in data.items():
            text = script[entry["text"]]
            speaker = SPEAKERS[entry["speaker"]]
            settings = SynthesisConfig(speaker_id=VOICES[speaker["model"]],
                                       length_scale=float(speaker["length_scale"]) * .98)
            with wave.open(str(raw), "wb") as file:
                voice.synthesize_wav(prepare(text), file, settings)
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(raw), "-filter_complex",
                            speaker["filter"], "-ac", "1", "-c:a", "libvorbis", "-q:a", "4",
                            str(DEST / (key + ".ogg"))], check=True)
            print(key, flush=True)


if __name__ == "__main__":
    main()
