"""Measure dialogue with FFmpeg EBU R128. Save playback gains, leaving the Ogg files intact."""
import json
import math
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2] / "voice"
TARGET_LUFS = -18.0
HEADROOM_DB = 1.0
MAX_BOOST_DB = 4.0


def measure(path):
    process = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-threads", "1", "-i", str(path),
         "-af", "ebur128=peak=true:framelog=verbose", "-f", "null", "-"],
        check=True, capture_output=True, text=True,
    )
    loudness = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", process.stderr)[-1])
    peak = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", process.stderr)[-1])
    if not math.isfinite(loudness) or not math.isfinite(peak) or loudness < -60:
        raise ValueError(f"No usable dialogue in {path}")
    return loudness, peak


def gains(pair):
    # The quieter recording limits the pair so neither has to be compressed.
    target = min(TARGET_LUFS, *(loud + min(MAX_BOOST_DB, -HEADROOM_DB - peak)
                                for loud, peak in pair.values()))
    return {name: round(target - loud, 1) for name, (loud, _) in pair.items()}


def main():
    lines = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))["lines"]
    levels = {}
    for key in sorted(lines):
        names = [f"{key}.ogg", f"en/{key}.ogg"]
        levels.update(gains({name: measure(ROOT / name) for name in names}))
    (ROOT / "levels.json").write_text(json.dumps(levels, indent=2) + "\n", encoding="utf-8")
    print(f"Measured {len(levels)} clips")


if __name__ == "__main__":
    main()
