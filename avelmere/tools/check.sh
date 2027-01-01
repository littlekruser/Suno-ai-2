#!/bin/sh
# Runs every automatic check. Fails on a failed check OR on any script error in the log.
cd "$(dirname "$0")/.."
log=$(mktemp)
godot --headless --path . --fixed-fps 60 -s tests/run_tests.gd > "$log" 2>&1; code=$?
cat "$log"
if grep -q "ERROR" "$log"; then echo "Errors were logged - treat this as a failure."; code=1; fi
rm "$log"; exit $code
