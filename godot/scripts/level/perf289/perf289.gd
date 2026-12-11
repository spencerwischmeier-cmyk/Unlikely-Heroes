extends RefCounted
## perf289 (2026-12-11): CPU cost after the day's layers. Same outputs, less work per frame. `--no-perf289` turns every
## change off (for A/B); each layer's own flag still works. Measured with perf193's per-node profiler
## (`--perf193-prof`, report in /mnt/project-files/manager/perf289/).
##   clip231   the crowd-grid scene walk and the per-layer path-grid rebuilds run in ~1.5 ms slices (were one frame each)
##   mix233    the sound player list follows SceneTree.node_added instead of two whole-tree searches every 2 s
##   lights226 far lamps and settled window materials are looked at on the 0.5 s near pass, not every frame
static var ON := not OS.get_cmdline_user_args().has("--no-perf289")
## `--perf289-check`: mix233 compares its followed list with the old tree search at every refresh, lights226 checks that
## every skipped material would have been left alone; counts printed at exit by perf289_check.gd
static var CHECK := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--perf289-check"))
static var checks := 0
static var misses := 0
