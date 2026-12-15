extends RefCounted
## perf420 (H220, 2026-12-15): CPU cost audit after the 3xx/4xx layers. `--no-perf420` turns all its fixes off.
## Measured with perf193's per-node profiler plus perf420_frames.gd (per-frame script time, frame-time percentiles),
## paired runs with and without this flag; report: /mnt/project-files/manager/perf420/ (or the thread).
## Fixes (each in the system's own script, behind ON):
##   fly339    its occupancy-map build kept to its own 2.5 ms slice: a big mesh's triangles are now marked over
##             several frames (same cells, same order) instead of all in the frame that picked the piece up. The
##             triangle pass is cheaper too (world-space triangles in one engine call, _key/_put inlined, a sample in
##             the cell before not written again). The build now takes longer in wall time (it used to run 6-9 ms a
##             frame past its slice). `--perf420-check` marks every triangle both ways and counts differences.
##   uisnd374  its live part found new HSliders with a whole-tree search (~29,000 nodes) every 0.5 s; it now
##             follows SceneTree.node_added and connects the sliders it saw on the same 0.5 s tick.
##   cam187    its unit list is rebuilt every 2 s (~9-13 ms each time on the cloud box, a hitch every 2 s); the
##             cam146 block units are kept per block between rebuilds instead of made new (they keep perf193's cached box)
##   cam331    the breakable crates' units are kept while the crate lives (same node, same child count) instead of a
##             mesh search per crate on every rebuild
static var ON := not OS.get_cmdline_user_args().has("--no-perf420")
