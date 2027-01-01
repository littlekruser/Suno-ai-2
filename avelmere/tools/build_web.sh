#!/bin/sh
# Builds the browser version into build/web. Serve that folder with any web server.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web; mkdir -p build/web
godot --headless --path . --export-release Web
cd build/web
split -b 19100000 -a 1 index.wasm part-
mv part-a engine-a.wasm; mv part-b engine-b.wasm; rm index.wasm
{ printf '{"pck":"'; base64 -w 0 index.pck; printf '"}'; } > game-data.json
rm index.pck index.png
