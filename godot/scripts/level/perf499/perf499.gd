extends RefCounted
## perf499 (2026-12-22): the always-on scripts after perf496's three, with the same results. `--no-perf499` = as before.
##   GRID   clip231's crowd grid (1.5 ms of every frame for minutes after a load): each crowd layer went through all 37,000
##          pieces to find its own, and built shapes for pieces that touch no cell people can walk on. The scene walk keeps
##          each layer's pieces now (Reach), and a piece with no walkable cell under its box is left out (Tiles).
##   PROPS  react44 / react73: a bolt or a running Vesk is tried only against the props by its path.
##   BIRDS  birds377: what scares a bird, looked up in packed arrays.
##   MIX    mix233: sounds with no mix rule are left out before their place in the file is read.
## `--perf499-check` does the old work next to the new and prints "[perf499-check] {what: [checks, differences]}" at exit;
## `--perf499-log` prints the main-thread time of each part.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf499")
static var LOG: bool = OS.get_cmdline_user_args().has("--perf499-log")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--perf499-check")
static var checks := {}    # what -> [checks, differences]
static func check(what: String, same: bool) -> void:
	_hook()
	var c: Array = checks.get(what, [0, 0]); c[0] += 1; if not same: c[1] += 1
	checks[what] = c
static var _sec := {}      # section -> [us, calls, first frame, last frame, worst us]
static var _hooked := false
static func spent(what: String, t0: int) -> void:
	var us := Time.get_ticks_usec() - t0; var f := Engine.get_process_frames()
	_hook()
	var s: Array = _sec.get(what, [0, 0, f, f, 0])
	s[0] += us; s[1] += 1; s[3] = f; s[4] = maxi(s[4], us); _sec[what] = s
static func _hook() -> void:
	if _hooked: return
	_hooked = true
	(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(_print)
static func _print() -> void:
	if CHECK: print("[perf499-check] %s" % [checks])
	for k in _sec: print("[perf499] %-16s total %.1f ms, %d calls, %.0f us each, worst %.1f ms, frames %d-%d" % [k, _sec[k][0] / 1000.0, _sec[k][1], float(_sec[k][0]) / _sec[k][1], _sec[k][4] / 1000.0, _sec[k][2], _sec[k][3]])

## GRID: one crowd layer's walkable floor in 8 m tiles (lowest and highest walkable cell of each), so a piece that no
## walkable cell's box can reach is known without asking physics. Errs towards keeping a piece.
class Tiles:
	const T := 8
	const PAD := 0.1        # wider than the box query's own tolerance
	var lo := PackedFloat32Array(); var hi := PackedFloat32Array()
	var tw := 0; var th := 0; var w := 0; var h := 0
	var ox := 0.0; var oz := 0.0
	var band_lo := 0.0; var band_hi := 0.0
	var _walk: PackedByteArray; var _hgt: PackedFloat32Array
	var _z := 0
	func _init(ly: Dictionary, blo: float, bhi: float) -> void:
		w = ly.w; h = ly.h; ox = (ly.rect as Rect2).position.x; oz = (ly.rect as Rect2).position.y
		band_lo = blo; band_hi = bhi
		_walk = ly.walk; _hgt = ly.hgt
		tw = (w + T - 1) / T; th = (h + T - 1) / T
		lo.resize(tw * th); lo.fill(INF); hi.resize(tw * th); hi.fill(-INF)
	## a slice of rows; true once every cell is in
	func step(until: int) -> bool:
		while _z < h:
			var a := _z * w; var ta := (_z / T) * tw
			for x in w:
				if _walk[a + x] == 0: continue
				var y := _hgt[a + x]; var k := ta + x / T
				if y < lo[k]: lo[k] = y
				if y > hi[k]: hi[k] = y
			_z += 1
			if Time.get_ticks_usec() >= until: break
		return _z >= h
	## can anything in this box touch a walkable cell's query box?
	func touches(b: AABB) -> bool:
		var x0 := maxi(0, floori(b.position.x - ox - PAD)); var x1 := mini(w - 1, floori(b.end.x - ox + PAD))
		var z0 := maxi(0, floori(b.position.z - oz - PAD)); var z1 := mini(h - 1, floori(b.end.z - oz + PAD))
		if x1 < x0 or z1 < z0: return false
		var top := b.end.y - band_lo + PAD; var bot := b.position.y - band_hi - PAD    # the cell heights it can reach: bot..top
		if (x1 - x0 + 1) * (z1 - z0 + 1) <= 48:
			for z in range(z0, z1 + 1):
				for x in range(x0, x1 + 1):
					var i := z * w + x
					if _walk[i] != 0 and _hgt[i] <= top and _hgt[i] >= bot: return true
			return false
		for z in range(z0 / T, z1 / T + 1):
			for x in range(x0 / T, x1 / T + 1):
				var k := z * tw + x
				if lo[k] <= top and hi[k] >= bot: return true
		return false
