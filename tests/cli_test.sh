#!/usr/bin/env bash
# shellcheck disable=SC2016 # conditions are single-quoted on purpose and evaluated by check()
# CLI tests against test doubles for kreadconfig6, kwriteconfig6 and busctl.
# Run as a normal user (the script refuses root): bash tests/cli_test.sh
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../kwin-swipe-gesture.sh"
legacy="$here/../legacy/install-v0.5.0.sh"
FAKE_ROOT=$(mktemp -d)
trap 'rm -rf "$FAKE_ROOT"' EXIT
export FAKE_ROOT XDG_DATA_HOME="$FAKE_ROOT/data" PATH="$here/fakebin:$PATH" XDG_SESSION_TYPE=wayland LANG=C.UTF-8
unset LC_ALL LC_MESSAGES
failures=0

run() { bash "$script" "$@" 2>&1; }

check() {
  local name=$1 condition=$2
  if eval "$condition"; then echo "PASS $name"; else echo "FAIL $name"; failures=$((failures + 1)); fi
}

status_of() { run "$@" >/dev/null; echo $?; }

check "help exits 0" '[[ $(status_of --help) == 0 ]]'
check "unknown command exits 2" '[[ $(status_of bogus) == 2 ]]'
check "German help with --lang de" '[[ $(run --lang de --help) == *"Aufruf:"* ]]'
check "language from LANG" '[[ $(LANG=de_DE.UTF-8 run --help) == *"Befehle:"* ]]'
check "English fallback" '[[ $(LANG=fr_FR.UTF-8 run --help) == *"Commands:"* ]]'

check "install loads the script" '[[ $(run install) == *"running"* ]]'
check "status shows installed" '[[ $(run status) == *"installed (1.0.0)"* ]]'
check "presets created" '[[ $(run get activities.Fingers) == 4 && $(run get windows.Fingers) == 3 ]]'
check "valid value stored" 'run set GlowStrength 60 >/dev/null && [[ $(run get GlowStrength) == 60 ]]'
check "out of range rejected" '[[ $(status_of set GlowStrength 160) == 2 ]]'
check "unknown key rejected" '[[ $(status_of set Foo 1) == 2 ]]'
check "real value with three decimals" '[[ $(status_of set windows.Sensitivity 1.55) == 0 ]]'
check "bool normalised" 'run set windows.Invert TRUE >/dev/null && [[ $(run get windows.Invert) == true ]]'
check "colour validated" '[[ $(status_of set GlowColor "#12ab34") == 0 && $(status_of set GlowColor red) == 2 ]]'
check "duplicate gesture rejected" '[[ $(status_of set activities.Fingers 3) == 2 ]]'
check "gesture add picks a free combination" '[[ $(run gesture add extra) == *"3 ↕"* ]]'
check "invalid gesture id rejected" '[[ $(status_of gesture add Bad_ID) == 2 ]]'
check "gesture disable" 'run gesture disable extra >/dev/null && [[ $(run get extra.Enabled) == false ]]'
check "gesture remove" 'run gesture remove extra >/dev/null && [[ $(run list gestures) != *"extra "* ]]'
check "v0.5 syntax --set" '[[ $(status_of --set windows.Wrap false) == 0 ]]'
check "reset one key" 'run reset windows.Wrap >/dev/null && [[ $(run get windows.Wrap) == true ]]'
check "help for a setting" '[[ $(run help GlowSize) == *"Range: 100–300 %"* ]]'
check "doctor warns about desktop gesture" '[[ $(FAKE_DESKTOPS=3 run doctor) == *"switches virtual desktops"* ]]'
check "uninstall --purge empties kwinrc" 'run uninstall --purge >/dev/null && [[ ! -s $FAKE_ROOT/cfg/kwinrc ]]'

bash "$legacy" >/dev/null 2>&1
bash "$legacy" --set Sensitivity 1.5 >/dev/null 2>&1
check "v0.5 settings migrated" 'run install >/dev/null && [[ $(run get windows.Sensitivity) == 1.5 ]]'
check "legacy keys removed" '! grep -qP "\tSensitivity\t" "$FAKE_ROOT/cfg/kwinrc"'

echo "FAILURES: $failures"
((failures == 0))
