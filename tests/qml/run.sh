#!/usr/bin/env bash
# Installs into a temporary fake environment and runs the QML harness offscreen.
# Needs PySide6 (pip install PySide6-Essentials). Run as a normal user.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
FAKE_ROOT=$(mktemp -d)
trap 'rm -rf "$FAKE_ROOT"' EXIT
export FAKE_ROOT XDG_DATA_HOME="$FAKE_ROOT/data" PATH="$here/../fakebin:$PATH" XDG_SESSION_TYPE=wayland LANG=C.UTF-8
bash "$here/../../kwin-swipe-gesture.sh" install >/dev/null
mkdir -p "${SCREENSHOTS:=$FAKE_ROOT/screenshots}"
python3 "$here/harness.py" "$XDG_DATA_HOME/kwin/scripts/appkarussell" "$FAKE_ROOT/cfg/kwinrc" "$SCREENSHOTS"
