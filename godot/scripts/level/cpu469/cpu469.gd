extends RefCounted
## cpu469 (H269, 2026-12-16): the CPU cost of the layers added since PR 311, cut without changing what they do.
## Measured with perf193's per-node profiler (`--perf193-prof`), paired runs with and without the flag, story-auto
## (logs and the paired table: /mnt/project-files/manager/cpu469/). `--no-cpu469` turns every cut off.
## `--cpu469-check` runs the old way next to the new one and prints "[cpu469-check] N checks, M differences" at exit.
## Cuts (each described where it is):
##   FAR    craft452._far: per far airship lane, the boxes that can ever lift it (kept once from its fixed path),
##          and the path segment found from the last tick's (the same segment as the scan from the start).
##          craft452 was the costliest new layer (~2.0 ms/frame in story-auto with its car pre pass; ~1.6 of it this
##          physics pass, every far lane against every box near any lane): ~1.1 ms after, 0 differences in 290k checks.
## Looked at and left: fly339's map build (a 2.5 ms slice a frame until built; its cost is the triangle sampling, and
## a one-cell shortcut that set the same cells was no faster), craft452's car sort (the sort is not its cost; an
## engine sort broke ties differently from sort_custom), birds377 / farlife360 (their cost is their per-bird and
## per-person work and AnimationPlayer.advance at a quarter rate).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cpu469")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--cpu469-check")
static var checks := {}            # cut -> [checks, differences]
static var _hooked := false

static func count(cut: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(_print)
	var c: Array = checks.get(cut, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	checks[cut] = c

static func _print() -> void:
	var n := 0; var d := 0
	for k in checks: n += int(checks[k][0]); d += int(checks[k][1])
	print("[cpu469-check] %d checks, %d differences %s" % [n, d, str(checks)])

# ------------------------------------------------------------------ FAR (craft452._far)
## The boxes of `boxes` that can give a far airship on this path any lift. craft452 lifts a ship over a box by
## top + 3 + r/2 - y - (xz distance outside the box grown by r) / 3, and only while y is within r of the box's height
## range; that is never above 0 when even the path's nearest xz point (its bounding rectangle, which is never further)
## is 3 x (top + 3 + r/2 - the path's lowest y + bob) away, or when the path's height range (+- bob) misses the box's.
## Those boxes add only lifts <= 0, which craft452's max(lift, 0) drops, so leaving them out changes nothing.
static func lane_boxes(pts: PackedVector3Array, boxes: Array, r: float, bob: float) -> Array:
	if pts.is_empty(): return []
	var lo := pts[0]; var hi := pts[0]
	for p in pts: lo = lo.min(p); hi = hi.max(p)
	lo.y -= bob; hi.y += bob
	var out := []
	for bx in boxes:
		var bb := bx as AABB
		if hi.y < bb.position.y - r or lo.y > bb.end.y + r: continue
		var reach := 3.0 * (bb.end.y + 3.0 + r * 0.5 - lo.y)
		if reach <= 0.0: continue
		var dx := maxf(maxf(bb.position.x - r - hi.x, lo.x - bb.end.x - r), 0.0)
		var dz := maxf(maxf(bb.position.z - r - hi.z, lo.z - bb.end.z - r), 0.0)
		if Vector2(dx, dz).length() >= reach: continue
		out.append(bb)
	return out

## The first i >= 1 with cum[i] >= sd (or the last index), walked from `from` instead of from 1. cum never falls,
## so it is the same index the scan from 1 finds.
static func seg(cum: PackedFloat32Array, sd: float, from: int) -> int:
	var last := cum.size() - 1
	var i := clampi(from, 1, maxi(last, 1))
	while i > 1 and cum[i - 1] >= sd: i -= 1
	while i < last and cum[i] < sd: i += 1
	return i

