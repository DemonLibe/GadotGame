#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
game_exe="$(realpath -e -- "${1:-build/windows/HopeLight.exe}")"
output_dir="${2:-build/installer}"
test -s "$game_exe"
mkdir -p "$output_dir"
output_dir="$(realpath -- "$output_dir")"

version="$(sed -n 's/^config\/version="\([^"]*\)"$/\1/p' project.godot)"
if [[ ! "$version" =~ ^([0-9]+\.[0-9]+\.[0-9]+)([-+][A-Za-z0-9.+-]+)?$ ]]; then
  printf 'Invalid project.godot version: %s\n' "$version" >&2
  exit 1
fi
resource_version="${BASH_REMATCH[1]}.0"

art_dir="$(mktemp -d)"
trap 'rm -rf -- "$art_dir"' EXIT

python3 tools/installer/credits.py "$art_dir/CREDITS.txt"

# Brand the wizard with the game's pixel art at the native NSIS image sizes.
convert icon.png -filter Point -define icon:auto-resize=256,64,48,32,16 "$art_dir/HopeLight.ico"
convert -size 164x314 gradient:'#141310-#292015' \
  \( icon.png -filter Point -resize 164x164 \) -gravity center -composite \
  -depth 8 "BMP3:$art_dir/wizard.bmp"
convert -size 150x57 canvas:white \
  \( icon.png -filter Point -resize 55x55 \) -gravity east -geometry +3+0 -composite \
  -depth 8 "BMP3:$art_dir/header.bmp"

installer="$output_dir/HopeLight-${version}-Windows-x64-Setup.exe"
"${MAKENSIS:-makensis}" -INPUTCHARSET UTF8 "-DVERSION=$version" \
  "-DVERSION_RESOURCE=$resource_version" "-DGAME_EXE=$game_exe" \
  "-DART_DIR=$art_dir" "-DINSTALLER_EXE=$installer" tools/installer/HopeLight.nsi
test -s "$installer"
printf '\n%s\n' "$installer"
