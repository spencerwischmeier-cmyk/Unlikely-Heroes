#!/usr/bin/env bash
# perf51/perf62 phone performance gate. Usage: tools/perf_gate.sh [--update] [area ...]
# Runs the game per main area at --quality=phone under xvfb (gl_compatibility) with --perf-gate, prints a table
# of draws / nodes / visible instances / lights against tools/perf_budget.txt and exits 1 if any area is over.
# ~1-2 min per area (software rendering, needs ~2 GB RAM each, run alone). --update rewrites the budget file
# as measured + 15%. Run it after each merge; compare against the committed table before shipping.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GODOT="${GODOT:-/home/user/gslot godot}"   # gslot: shared run slots (the box is crowded); GODOT=godot to bypass
BUDGET="$HERE/perf_budget.txt"
AREAS_ALL="plaza_fountain plaza_gate canyon berth yard_row yard_arena terrace_bazaar terrace_market gd_gardens gd_crown mast_catwalk mast_top"
update=0; areas=()
for a in "$@"; do if [ "$a" = "--update" ]; then update=1; else areas+=("$a"); fi; done
[ ${#areas[@]} -eq 0 ] && areas=($AREAS_ALL)
EXTRA="${PERF_GATE_ARGS:---perf-gate-wait=10}"
declare -A got
fail=0
printf "%-16s %6s %6s %6s %6s %6s %6s  %s\n" area draws dmax objs nodes inst lights result
for a in "${areas[@]}"; do
  out=""
  for try in 1 2 3 4 5 6; do   # the box is shared: a run killed by the memory cgroup (rc 137) is retried
    out=$(cd "$HERE/../godot" && timeout 2700 xvfb-run -a $GODOT --path . --rendering-method gl_compatibility -- --no-title --no-cutscenes --no-capture --no-bots --save=perf51gate --quality=phone --at="$a" --perf-gate $EXTRA 2>&1 | grep '^\[gate')
    [ -n "$out" ] && break; sleep 30
  done
  [ -n "${PERF_GATE_LOG:-}" ] && { echo "== $a ${PERF_GATE_ARGS:-}"; echo "$out"; } >> "$PERF_GATE_LOG"
  out=$(echo "$out" | grep '^\[gate\]')
  if [ -z "$out" ]; then printf "%-16s  NO RESULT (crash/timeout)\n" "$a"; fail=1; continue; fi
  eval "$(echo "$out" | sed 's/^\[gate\] //; s/ /\n/g' | sed 's/^/g_/')"
  line="$a $g_draws_avg $g_draws_max $g_nodes ${g_eff_inst:-$g_vis_inst} $g_lights $g_objs_avg"
  got[$a]="$line"
  res=OK
  b=$(grep -E "^$a " "$BUDGET" | head -1)
  if [ -n "$b" ]; then
    set -- $b
    [ "$g_draws_avg" -gt "$2" ] 2>/dev/null && res="OVER(draws)"
    [ "$g_draws_max" -gt "$3" ] 2>/dev/null && res="OVER(dmax)"
    [ "$g_nodes" -gt "$4" ] 2>/dev/null && res="OVER(nodes)"
    [ "${g_eff_inst:-$g_vis_inst}" -gt "$5" ] 2>/dev/null && res="OVER(inst)"
    [ "$g_lights" -gt "$6" ] 2>/dev/null && res="OVER(lights)"
  else res="no budget"; fi
  [ "$res" != OK ] && [ "$res" != "no budget" ] && fail=1
  printf "%-16s %6s %6s %6s %6s %6s %6s  %s\n" "$a" "$g_draws_avg" "$g_draws_max" "$g_objs_avg" "$g_nodes" "${g_eff_inst:-$g_vis_inst}" "$g_lights" "$res"
done
if [ $update -eq 1 ]; then
  { grep '^#' "$BUDGET"; for a in "${areas[@]}"; do l="${got[$a]:-}"; [ -z "$l" ] && continue; set -- $l
      echo "$1 $(( $2 * 115 / 100 + 1 )) $(( $3 * 115 / 100 + 1 )) $(( $4 * 115 / 100 + 1 )) $(( $5 * 115 / 100 + 1 )) $(( $6 + 2 ))"; done; } > "$BUDGET.new"
  mv "$BUDGET.new" "$BUDGET"; echo "budget rewritten: $BUDGET"
fi
exit $fail
