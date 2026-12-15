#!/bin/sh
# Builds dist/nuke-pack.zip (deterministic) and prints its SHA-1 for config.yml
set -e
cd "$(dirname "$0")/.."
python3 tools/gen_pack.py
mkdir -p dist
rm -f dist/nuke-pack.zip
find resourcepack -exec touch -t 198002010000 {} +
(cd resourcepack && find . -type f ! -name .DS_Store | sed 's|^\./||' | LC_ALL=C sort | zip -X -q -@ ../dist/nuke-pack.zip)
shasum -a 1 dist/nuke-pack.zip | tee dist/nuke-pack.zip.sha1
