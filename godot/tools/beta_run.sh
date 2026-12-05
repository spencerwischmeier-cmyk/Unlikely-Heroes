#!/bin/bash
# Beta-tester runner: one headless game run with its own save file and log.
#   godot/tools/beta_run.sh <name> <timeout_s> <game args...>
# Logs to $BT_LOGS (default /tmp/bt/logs)/<name>.log and appends "[bt] <name> rc=.. secs=.." to ../summary.txt.
# SAVE=<name> shares a save between runs (e.g. --liberation-test=1 then =2).
# Monkey examples (scripts/systems/zz_beta_monkey.gd):
#   beta_run.sh mk_tour 1800 --beta-monkey --no-cutscenes --mk-tour --mk-hop=30 --mk-secs=1500 --mk-god
#   beta_run.sh mkz_plaza 600 --enemy-test=zone --story-from=plaza --beta-monkey --no-cutscenes --mk-secs=300 --et-secs=310
name=$1; to=$2; shift 2
logs=${BT_LOGS:-/tmp/bt/logs}; mkdir -p "$logs"
cd "$(dirname "$0")/.."
start=$(date +%s)
timeout "$to" godot --headless --path . -- --no-title --save="${SAVE:-bt_$name}" "$@" > "$logs/$name.log" 2>&1
rc=$?
line="[bt] $name rc=$rc secs=$(( $(date +%s) - start ))"
echo "$line" >> "$logs/$name.log"; echo "$line" >> "$logs/../summary.txt"
