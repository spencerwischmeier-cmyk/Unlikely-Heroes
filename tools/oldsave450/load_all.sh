#!/bin/bash
# oldsave450: load every old save here on the current build (godot/) and print one RESULT line each.
# Saves: <build date>/snap_<zones done>.json, made on main at 12-08 f89a457, 12-10 db76c83, 12-12 d2f9d72 and
# 12-14 05f0c0a by os450_maker.gd (added as an autoload in a temporary worktree only) during --story-auto, with that
# build's own settings.cfg (non-default values, settings_expected.json). Each run gets its own XDG_DATA_HOME, so the
# real user:// save and settings are never touched. Usage: tools/oldsave450/load_all.sh [out dir]
# (set GODOT="/home/user/gslot godot" to go through the slot lock)
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(cd "$HERE/../.." && pwd); OUT=${1:-/tmp/oldsave450}; G=${GODOT:-godot}
mkdir -p "$OUT"
for d in "$HERE"/12*; do
  t=$(basename "$d")
  for s in "$d"/snap_*.json; do
    n=$(basename "$s" .json); X="$OUT/xdg_${t}_$n"; U="$X/godot/app_userdata/Unlikely Heroes"
    rm -rf "$X"; mkdir -p "$U"; cp "$s" "$U/os450.json"; cp "$d/settings.cfg" "$U/settings.cfg"
    (cd "$ROOT/godot" && XDG_DATA_HOME="$X" timeout 900 $G --headless --path . -- --no-capture --save=os450 --oldsave450-probe \
      --oldsave450-orig="$s" --oldsave450-set="$d/settings_expected.json" --oldsave450-tag="${t}_$n" --gate421-log) > "$OUT/${t}_$n.log" 2>&1
    echo "${t}_$n exit $? script errors $(grep -c 'SCRIPT ERROR' "$OUT/${t}_$n.log") gate BAD $(grep -c ' BAD ' "$OUT/${t}_$n.log") $(grep -h 'RESULT' "$OUT/${t}_$n.log")"
  done
done
