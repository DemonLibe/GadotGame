"""Bundle the project's asset credits and license notices with each desktop build."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


def build_credits() -> str:
    credits = (ROOT / "CREDITS.md").read_text(encoding="utf-8").removeprefix("# Ассеты и лицензии\n")
    parts = [
        "HOPE LIGHT    /    CREDITS AND LICENSES    /    АВТОРЫ И ЛИЦЕНЗИИ",
        "Made with Godot Engine 4.3    https://godotengine.org/license/",
        credits.strip(),
    ]
    notices = [
        "assets/fonts/OFL-Caveat.txt",
        "assets/fonts/OFL-Oswald.txt",
        "assets/fonts/OFL-PTMono.txt",
        "models/other/LICENSE.txt",
        "models/worker/LICENSE-Quaternius.txt",
        "sounds/LICENSES-500-game-sfx.txt",
    ]
    for name in notices:
        parts.append(f"{'=' * 60}\n{name}\n\n" + (ROOT / name).read_text(encoding="utf-8-sig").strip())
    return "\n\n".join(parts) + "\n"


if __name__ == "__main__":
    Path(sys.argv[1]).write_text(build_credits(), encoding="utf-8")
