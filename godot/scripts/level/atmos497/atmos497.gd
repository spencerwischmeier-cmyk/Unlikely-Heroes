extends Node
## atmos497 (2026-12-22, environment and atmosphere round 10): the city answers the Crane Bot's defeat. Before the boss
## nothing here does anything (every hook it drives sits at 0 = as before). Once the Crane Bot is down the far and
## mid view recover over a few minutes (`k` 0..1, eased over RAMP s from the defeat), and a Continue on a finished save
## (or free roam reached any other way) shows the recovered city at once (k = 1 snapped, nothing easing in):
##   smoke    atmos495's far chimney columns thin: six of the nine go out one by one (the column already up drifts off), and
##            the rest fade to a lighter column (alpha in their own ramps).
##   windows  atmos496's facade windows: rooms stay lit longer and dark for less, so more come on (about 60 % -> 85 % lit).
##   figures  atmos496's balcony figures come out more often (waits to a third) and stay longer.
##   laundry  new washing lines go up on flat district roofs that had none (or on a roof's other edge), one by one as the
##            city recovers: posts and line grow in, then the sheets are hung one after another; they swing in the shared
##            wind like atmos496's (its sheet_xf).
##   traffic  the exodus stops being an exodus: panic/traffic.gd's take-off ships launch less and less (to ~15 % of the
##            rate), and some come home: a held-back shuttle or airship flies the launch climb in reverse, from ~1 km up
##            and out down onto a district deck (on the roof craft452 would use), and sits there. The sky cars' jams
##            ease: each car's own cruising speed (craft452's per-car `_base`, the speed it eases back to) is drawn
##            toward its lane's mean, so fast cars stop running up behind slow ones. craft452's code is not changed;
##            with it off, the speeds are set on the cars themselves.
##   gulls    two small flocks of gulls come back over the docks: they glide in from open air and wheel over the piers
##            (SkyWorld's gull mesh and flapping shader, in a lighter copy of its material).
## No grade / glow / fog / tonemap / signs. No lights, colliders, new shaders or additive particles. Seeded (497xxx).
## Distance-gated (the gulls past GULL_GATE from the lens are hidden and not moved; the laundry lives under atmos496's
## gated host). PC only: phones build nothing.
## `--no-atmos497` = off; `--no-atmos497-<smoke|city|laundry|traffic|gulls>`; `--atmos497-log` = census;
## (dev) `--atmos497-k=<0..1>` holds k there from the start, `--atmos497-ramp=<s>` shortens the ramp.
const Device := preload("res://scripts/device.gd")
const L764 := preload("res://scripts/level/l764/l764.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const A496 := preload("res://scripts/level/atmos496/atmos496.gd")
const TR := preload("res://scripts/level/panic/traffic.gd")
const RAMP := 240.0
const GULL_GATE := 420.0
## atmos498 (`--no-atmos498` = as atmos497 shipped): the gulls over the docks were a few pale pixels against the bright sky
## (0.78 grey on a pale sky reads as nothing). A mid grey (a gull's shaded underside seen from below) and 1.3x the size
## (a big gull's ~2 m span instead of SkyWorld's 1.5 m) so they read as birds from the piers. Nothing else changes.
static var A498: bool = not OS.get_cmdline_user_args().has("--no-atmos498")
const GULL_COL_498 := Color(0.46, 0.47, 0.5)
const GULL_SCALE_498 := 1.3

var L
var log_on := OS.get_cmdline_user_args().has("--atmos497-log")
var stats := { k = 0.0, mode = "", plumes_live = 0, lit = 0, lines = 0, sheets = 0, held = 0, landed = 0, launches = 0, launches_held = 0, gulls = 0, cars = 0 }
var k := 0.0
var _mode := ""                  # "" before the boss, "ramp" from a live defeat, "snap" recovered at once
var _since := 0.0                # s since the defeat (ramp)
var _ramp := RAMP
var _force := -1.0
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _snapped := {}               # part -> true once the snap has reached it
var shown := true                # (dev) atmos495_shots.gd's pair: false shows the city as before (k 0), true as recovered

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos497") and not Device.phone()

static func part(p: String) -> bool:
	return on() and not OS.get_cmdline_user_args().has("--no-atmos497-" + p)

## the level is over: the Crane Bot is down (live, or from the save)
static func level_done() -> bool:
	return Game.story != null and (bool(Game.story.get("finished")) or Game.is_complete("yard"))

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 232          # after traffic.gd (0), craft452 (20), atmos495 (230) and atmos496 (231)
	_rng.seed = 497000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--atmos497-k="): _force = clampf(float(a.get_slice("=", 1)), 0.0, 1.0)
		if a.begins_with("--atmos497-ramp="): _ramp = maxf(1.0, float(a.get_slice("=", 1)))
	Game.boss_defeated.connect(func(n: String): if n == "CRANE BOT" and _mode == "" and _force < 0.0: _start_ramp())
	_pre = Pre.new(); _pre.a = self; _pre.process_priority = -15; _pre.name = "Atmos497Pre"   # after craft452's pre pass (-20)
	add_child(_pre)

func _start_ramp() -> void:
	_mode = "ramp"; _since = 0.0
	if log_on: print("[atmos497] the Crane Bot is down: the city recovers over %.0f s" % _ramp)

func _snap(v: float) -> void:
	_mode = "snap"; k = v; _snapped.clear()
	if log_on: print("[atmos497] recovered at once (k %.2f)" % v)

## (dev) paired stills: off = the city as before, on = as recovered
func set_shown(v: bool) -> void:
	shown = v
	_snap((_force if _force >= 0.0 else 1.0) if v else 0.0)
	_apply()

# ------------------------------------------------------------------ the recovery clock
func _process(dt: float) -> void:
	if _mode == "ramp":
		_since += dt * preload("res://scripts/level/a672/a672.gd").recovery_rate()     # a672: waits out the outro
		k = smoothstep(0.0, _ramp, _since)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5
		if _mode == "" and _force >= 0.0: _snap(_force)
		elif _mode == "" and level_done(): _snap(1.0)        # Continue on a finished save (or any free roam): at once
		if _mode != "": _apply()
	if _mode != "" and part("traffic"): _ships_post(dt)
	if _mode != "" and part("laundry") and _lmm: _laundry_step(dt)
	if part("gulls") and not _gulls.is_empty(): _gulls_step(dt)

## push k to the pieces that exist (a snap reaches each piece once, the first tick it is there)
func _apply() -> void:
	var snap := _mode == "snap"
	var a495: Node = L.get_node_or_null("Atmos495") if L else null
	if part("smoke") and a495 and not (a495.get("_plumes") as Array).is_empty():
		if snap and not _snapped.has("smoke"): a495.call("snap_thin", k); _snapped["smoke"] = true
		else: a495.set("thin", k)
		var live := 0
		for i in (a495.get("_plumes") as Array).size(): if a495.call("plume_live", i): live += 1
		stats.plumes_live = live
	var a496: Node = L.get_node_or_null("Atmos496") if L else null
	if a496 and a496.get("_host") != null:
		if part("city"):
			if snap and not _snapped.has("city"): a496.call("snap_rec", k); _snapped["city"] = true
			else: a496.set("rec", k)
			var lit := 0
			for w in (a496.get("_win") as Array): if w.on: lit += 1
			stats.lit = lit
		if part("laundry"):
			if _lmm == null and not _laundry_tried: _build_laundry(a496)
			if snap and not _snapped.has("laundry"): _laundry_snap(); _snapped["laundry"] = true
	if part("traffic"): _traffic_apply(snap)
	if part("gulls"):
		if _gulls.is_empty() and not _gulls_tried: _build_gulls()
		if snap and not _snapped.has("gulls") and not _gulls.is_empty():
			for f in _gulls: f.arrive = 1.0 if k >= float(f.thr) else 0.0
			_snapped["gulls"] = true
	stats.k = snappedf(k, 0.01); stats.mode = _mode
	_log_t -= 0.5
	if log_on and _log_t <= 0.0: _log_t = 10.0; print("[atmos497] ", stats)
var _log_t := 0.0

# ------------------------------------------------------------------ laundry: new lines go up
var _lmm: MultiMesh               # sheets
var _pmm: MultiMesh               # posts and line (unit cylinders, colour per instance)
var _lines: Array = []            # { thr: float, g: float 0..1 (posts and line up), a0, a1, n, sheets: [int], hung: float }
var _xsheets: Array = []          # atmos496 sheet dicts (top, axis, n, s, ph)
var _laundry_tried := false
var _lt := 0.0
var _a496: Node
const POST_COL := Color(0.36, 0.3, 0.24)
const LINE_COL := Color(0.82, 0.8, 0.74)
const SHEET_COLS := [Color(0.95, 0.92, 0.86), Color(0.34, 0.55, 0.78), Color(0.9, 0.42, 0.36), Color(0.95, 0.8, 0.32), Color(0.55, 0.75, 0.55), Color(0.86, 0.56, 0.7)]

func _build_laundry(a496: Node) -> void:
	_laundry_tried = true
	_a496 = a496
	var host: Node3D = a496.get("_host")
	var rng := RandomNumberGenerator.new(); rng.seed = 497002
	var picks: Array = []
	for r in (a496.get("roofs") as Array):
		var side: float = r.line
		if side == 0.0:
			if rng.randf() < 0.8: picks.append([r.hs, 1.0 if rng.randf() < 0.5 else -1.0])
		elif rng.randf() < 0.35: picks.append([r.hs, -side])        # a second line on the roof's other edge
	if picks.is_empty(): return
	var sheet_cols: Array = []
	for pk in picks:
		var hs: Dictionary = pk[0]
		var x: Transform3D = hs.xf
		var top: float = float(hs.top) + 0.4
		var bx := x.basis.x; var bz := x.basis.z
		var along := bx if bx.length() >= bz.length() else bz
		var across := bz if along == bx else bx
		var half := along.length() * 0.5 - 0.5
		var c := Vector3(x.origin.x, top, x.origin.z) + across * 0.3 * float(pk[1])
		var u := along.normalized()
		var a0 := c - u * half + Vector3.UP * 1.75; var a1 := c + u * half + Vector3.UP * 1.75
		var n := across.normalized()
		var ln := { thr = 0.0, g = 0.0, a0 = a0, a1 = a1, n = n, sheets = [], hung = 0.0 }
		var d := a1 - a0
		var s := 0.4
		while s < d.length() - 0.5:
			var w := rng.randf_range(0.7, 1.3); var hh := rng.randf_range(0.8, 1.3)
			(ln.sheets as Array).append(_xsheets.size())
			_xsheets.append({ top = a0 + u * (s + w * 0.5), axis = u, n = n, s = Vector2(w, hh), ph = rng.randf() * TAU })
			sheet_cols.append(SHEET_COLS[rng.randi() % SHEET_COLS.size()])
			s += w + rng.randf_range(0.2, 0.5)
		_lines.append(ln)
	# the order they go up in: spread over the recovery (k 0.1 .. 0.9), seeded
	var order := range(_lines.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1); var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	for r in order.size():
		_lines[order[r]].thr = lerpf(0.1, 0.9, float(r) / maxf(1.0, order.size() - 1.0))
	_lmm = MultiMesh.new(); _lmm.transform_format = MultiMesh.TRANSFORM_3D; _lmm.use_colors = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); _lmm.mesh = q
	_lmm.instance_count = _xsheets.size()
	for i in _xsheets.size(): _lmm.set_instance_color(i, sheet_cols[i]); _lmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), (_xsheets[i].top as Vector3)))
	var sm := A496._lit_mat(); sm.cull_mode = BaseMaterial3D.CULL_DISABLED; sm.roughness = 0.92
	_mi(host, _lmm, sm, "Atmos497Laundry")
	_pmm = MultiMesh.new(); _pmm.transform_format = MultiMesh.TRANSFORM_3D; _pmm.use_colors = true
	var cy := CylinderMesh.new(); cy.top_radius = 0.5; cy.bottom_radius = 0.5; cy.height = 1.0; cy.radial_segments = 6; cy.rings = 1
	_pmm.mesh = cy
	_pmm.instance_count = _lines.size() * 3
	for i in _lines.size():
		for j in 3: _pmm.set_instance_color(i * 3 + j, LINE_COL if j == 2 else POST_COL)
		_place_line(i)
	_mi(host, _pmm, A496._lit_mat(), "Atmos497Lines")
	stats.lines = _lines.size(); stats.sheets = _xsheets.size()

func _mi(host: Node3D, mm: MultiMesh, mat: Material, nm: String) -> void:
	var mi := MultiMeshInstance3D.new(); mi.name = nm; mi.multimesh = mm; mi.material_override = mat
	if preload("res://scripts/level/f755/f755.gd").ON: preload("res://scripts/level/fix499/fix499.gd").drawn(mi)     # f755: the washing and its posts are placed in _process
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)

## line i's two posts (growing up from the roof) and its line (strung once the posts are up)
func _place_line(i: int) -> void:
	var ln: Dictionary = _lines[i]
	var g: float = ln.g
	var gp := smoothstep(0.0, 0.6, g); var gl := smoothstep(0.6, 1.0, g)
	var a0: Vector3 = ln.a0; var a1: Vector3 = ln.a1
	var j := 0
	for q in [a0, a1]:
		var h := 1.8 * maxf(gp, 0.001)
		_pmm.set_instance_transform(i * 3 + j, Transform3D(Basis().scaled(Vector3(0.08, h, 0.08) if gp > 0.0 else Vector3.ONE * 0.001), (q as Vector3) - Vector3.UP * (1.75 - h * 0.5)))
		j += 1
	var d := a1 - a0; var u := d.normalized(); var n: Vector3 = ln.n
	var b := Basis(n * 0.03, u * d.length() * maxf(gl, 0.001), u.cross(n) * 0.03) if gl > 0.0 else Basis().scaled(Vector3.ONE * 0.001)
	_pmm.set_instance_transform(i * 3 + 2, Transform3D(b, a0 + d * 0.5 * gl))

func _laundry_snap() -> void:
	for i in _lines.size():
		var ln: Dictionary = _lines[i]
		var up := k >= float(ln.thr)
		ln.g = 1.0 if up else 0.0
		ln.hung = float((ln.sheets as Array).size()) if up else 0.0
		_place_line(i)
	_place_xsheets(Time.get_ticks_msec() * 0.001)

## 8 Hz, while atmos496's host is shown (it is distance-gated): lines whose turn has come go up (posts, then the line,
## over 4 s), then a sheet is hung every 1.5 s; the hung sheets swing
func _laundry_step(dt: float) -> void:
	_lt += dt
	if _lt < 0.125: return
	var step := _lt; _lt = 0.0
	if not is_instance_valid(_a496) or not bool(_a496.get("_near")) or not bool(_a496.get("shown")): return
	for i in _lines.size():
		var ln: Dictionary = _lines[i]
		var goal := 1.0 if k >= float(ln.thr) else 0.0
		if float(ln.g) != goal:
			ln.g = move_toward(float(ln.g), goal, step / 4.0)
			_place_line(i)
		elif goal > 0.0:
			ln.hung = minf(float((ln.sheets as Array).size()), float(ln.hung) + step / 1.5)
		else:
			ln.hung = 0.0
	_place_xsheets(Time.get_ticks_msec() * 0.001)

func _place_xsheets(t: float) -> void:
	var calm := Game.calm()
	var sw: Node3D = _a496.get("_sw") if is_instance_valid(_a496) else null
	var wdir := (sw.global_transform.basis.inverse() * Vector3(W225.dir().x, 0, W225.dir().y)) if sw else Vector3.FORWARD
	var hung := 0
	for ln in _lines:
		var sh: Array = ln.sheets
		for r in sh.size():
			var grow := clampf(float(ln.hung) - r, 0.0, 1.0) * (1.0 if float(ln.g) >= 1.0 else 0.0)
			if grow > 0.0: hung += 1
			_lmm.set_instance_transform(sh[r], A496.sheet_xf(_xsheets[sh[r]], t, calm, wdir, sw, smoothstep(0.0, 1.0, grow)))
	stats.sheets_hung = hung

# ------------------------------------------------------------------ traffic: the exodus eases, ships come home, jams clear
class Pre extends Node:
	var a
	func _process(dt: float) -> void: a._traffic_pre(dt)
var _pre: Node
var _traffic: Node
var _c452: Node
var _orig := {}                   # car index -> its own cruising speed before the recovery
var _ship_ok := false
var _held := {}                   # ship index -> { p0, p1, p2, dur, u, sit, phase }
var _next_in := 0.0
const MAX_HOME := 3

func _find_traffic() -> void:
	if L == null: return
	var P: Node = L.get_node_or_null("Panic")
	_traffic = P.get_node_or_null("Traffic") if P else null
	_c452 = L.get_node_or_null("Craft452")

## before traffic.gd's step: the launch gate and the cars' cruising speeds
func _traffic_pre(_dt: float) -> void:
	if _mode == "" or not part("traffic") or k <= 0.0: return
	if _traffic == null or not is_instance_valid(_traffic): _find_traffic()
	if _traffic == null or not _traffic.is_visible_in_tree(): return
	# a launch is due when traffic.gd's ship_t runs out: let it through at the recovering rate, else push it back
	var st: float = _traffic.get("ship_t")
	if st <= 0.0:
		if not _ship_ok:
			if _rng.randf() < lerpf(1.0, 0.15, k): _ship_ok = true; stats.launches += 1
			else: _traffic.set("ship_t", _rng.randf_range(2.5, 6.0)); stats.launches_held += 1
	else:
		_ship_ok = false

func _traffic_apply(snap: bool) -> void:
	if _traffic == null or not is_instance_valid(_traffic): _find_traffic()
	if _traffic == null: return
	var cars: Array = _traffic.get("cars")
	if cars.is_empty(): return
	var base = _c452.get("_base") if _c452 and is_instance_valid(_c452) else null
	if _orig.is_empty():
		for i in cars.size(): _orig[i] = float(base[i]) if (base is Dictionary and (base as Dictionary).has(i)) else absf(float(cars[i].speed))
	var sum := {}; var cnt := {}
	for i in cars.size():
		var li: int = cars[i].lane
		sum[li] = float(sum.get(li, 0.0)) + float(_orig[i]); cnt[li] = int(cnt.get(li, 0)) + 1
	for i in cars.size():
		var c: Dictionary = cars[i]
		var li: int = c.lane
		var want := lerpf(float(_orig[i]), float(sum[li]) / float(cnt[li]), 0.85 * k)
		# NOTE for craft452 (scripts/level/craft452/craft452.gd): atmos497 writes craft452's per-car `_base` (the cruising
		# speed craft452 eases each car back to) here, after the boss only (`--no-atmos497-traffic` = off). If craft452
		# renames or rebuilds `_base`, keep this in step.
		if base is Dictionary and (base as Dictionary).has(i): base[i] = want
		elif c.mode == "lane": c.speed = signf(float(c.speed)) * want
	stats.cars = cars.size()
	if snap and not _snapped.has("traffic"):
		_snapped["traffic"] = true
		_release_all()
		if k >= 0.25 and L764.ON and _c452 and is_instance_valid(_c452): _come_home = true      # l764: once the city's towers are known (_ships_post)
		elif k >= 0.25:
			# a Continue: two already home on their decks, one on its way in
			for j in 3:
				var i := _hold()
				if i < 0: break
				_fly_home(i, 1.0 if j < 2 else 0.45)
		_next_in = _rng.randf_range(20.0, 50.0)

## l764: a way home onto a free deck that is out of view and clear of every tower; empty when 60 tries found none
var _come_home := false
func _clear_home(s: Dictionary, used: Dictionary) -> Dictionary:
	for t in 60:
		var di := _rng.randi() % TR.DISTRICTS.size()
		if used.has(di): continue
		var d: Array = TR.DISTRICTS[di]
		var a := _rng.randf() * TAU
		var p0: Vector3 = (d[0] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(d[1]) * 0.45 + Vector3(0, 2, 0)
		var out := Vector3(p0.x - 30, 0, p0.z + 15).normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
		var w := { d = di, node = s.node, kind = s.kind, len = s.len, u = 0.0, p0 = p0, p1 = p0 + Vector3(0, _rng.randf_range(50, 80), 0),
			p2 = p0 + out * _rng.randf_range(400, 700) + Vector3(0, _rng.randf_range(550, 800), 0) }
		if not _c452._seen(p0, 900.0) and _c452._pads.stand(_traffic, w, true): return w
	return {}

## a shuttle or airship that is not flying: held back from traffic.gd's launches (its wait never runs out)
func _hold() -> int:
	var ships: Array = _traffic.get("ships")
	var cands: Array = []
	for i in ships.size():
		var s: Dictionary = ships[i]
		if _held.has(i) or s.kind == "freighter" or float(s.u) < 1.0: continue
		cands.append(i)
	if cands.is_empty(): return -1
	var i: int = cands[_rng.randi() % cands.size()]
	ships[i].wait = 1e9
	return i

func _release_all() -> void:
	if _traffic == null: return
	var ships: Array = _traffic.get("ships")
	for i in _held:
		var s: Dictionary = ships[i]
		s.wait = _rng.randf_range(2.0, 8.0)
		var n: Node3D = s.node
		n.visible = false; n.scale = Vector3.ONE
		(s.glow as Node3D).visible = true
	_held.clear()

## ship i flies the launch climb in reverse down onto a free district deck, starting at u0 (1 = already down)
func _fly_home(i: int, u0: float) -> void:
	var ships: Array = _traffic.get("ships")
	var s: Dictionary = ships[i]
	var D: Array = TR.DISTRICTS
	if D.is_empty(): ships[i].wait = 0.0; return
	var used := {}
	for h in _held.values(): used[int(h.d)] = true
	var di := _rng.randi() % D.size()
	for t in D.size():
		if not used.has((di + t) % D.size()): di = (di + t) % D.size(); break
	var d: Array = D[di]
	var a := _rng.randf() * TAU
	var p0: Vector3 = (d[0] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(d[1]) * 0.45 + Vector3(0, 2, 0)
	if _c452 and is_instance_valid(_c452):
		var bx: Array = _c452.call("_boxes")
		if not bx.is_empty(): p0.y = float(_c452.call("_roof", p0, bx))
	var out := Vector3(p0.x - 30, 0, p0.z + 15).normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
	var way := {}
	if L764.ON and _c452 and is_instance_valid(_c452) and _c452._pads:
		way = _clear_home(s, used)
		if way.is_empty(): s.wait = 5.0; return
		p0 = way.p0; di = way.d
	var h := { d = di, p0 = p0, p1 = p0 + Vector3(0, _rng.randf_range(50, 80), 0),
		p2 = p0 + out * _rng.randf_range(400, 700) + Vector3(0, _rng.randf_range(550, 800), 0),
		dur = _rng.randf_range(28.0, 38.0), u = u0, sit = _rng.randf_range(40.0, 90.0), phase = "in" if u0 < 1.0 else "sit", t = 0.0 }
	if not way.is_empty(): h.p1 = way.p1; h.p2 = way.p2
	_held[i] = h
	var n: Node3D = s.node
	n.visible = true
	var look := ((p0 - (h.p2 as Vector3)) * Vector3(1, 0, 1)).normalized()
	n.basis = Basis.looking_at(look, Vector3.UP)
	n.scale = Vector3.ONE if u0 > 0.05 else Vector3.ONE * 0.02
	n.position = _home_at(h, u0)
	n.reset_physics_interpolation()

func _home_at(h: Dictionary, u: float) -> Vector3:
	var e := (1.0 - u) * (1.0 - u) * (1.6 - 0.6 * (1.0 - u))     # traffic.gd's launch ease, run backwards: it slows to land
	var a: Vector3 = (h.p0 as Vector3).lerp(h.p1, e); var b: Vector3 = (h.p1 as Vector3).lerp(h.p2, e)
	return a.lerp(b, e)

## after traffic.gd and craft452: the ships on their way home (traffic.gd hides an idle ship each frame: shown again here)
func _ships_post(dt: float) -> void:
	if _traffic == null or not is_instance_valid(_traffic) or not _traffic.is_visible_in_tree(): return
	var ships: Array = _traffic.get("ships")
	if ships.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	if _come_home and _c452 and is_instance_valid(_c452) and _c452._pads:
		_come_home = false
		for j in 3:
			var i := _hold()
			if i >= 0: _fly_home(i, 1.0 if j < 2 else 0.45)
	if k > 0.0:
		# another one comes home now and then (the more recovered, the more often)
		_next_in -= dt
		if _next_in <= 0.0:
			_next_in = _rng.randf_range(35.0, 80.0) * lerpf(1.8, 1.0, k)
			if k >= 0.2 and _held.size() < MAX_HOME:
				var i := _hold()
				if i >= 0: _fly_home(i, 0.0)
	var done: Array = []
	var landed := 0
	for i in _held:
		var h: Dictionary = _held[i]
		var s: Dictionary = ships[i]
		var n: Node3D = s.node
		s.wait = 1e9
		n.visible = true
		if h.phase == "in":
			h.u = minf(1.0, float(h.u) + dt / float(h.dur))
			h.t = float(h.t) + dt
			var p := _home_at(h, float(h.u))
			var v := p - n.position
			n.position = p
			# nose a little down on the way in, level by touchdown (quaternion: keeps the grow-in scale)
			var flat := Vector3(v.x, 0, v.z)
			if flat.length() > 0.02 * dt:
				var pitch := clampf(v.y / maxf(v.length(), 0.001), -0.35, 0.1) * (1.0 - float(h.u))
				var look := (flat.normalized() + Vector3(0, pitch, 0)).normalized()
				n.quaternion = n.quaternion.slerp(Basis.looking_at(look, Vector3.UP).get_rotation_quaternion(), 1.0 - exp(-1.5 * dt))
			n.scale = Vector3.ONE * clampf(float(h.t) / 1.2, 0.02, 1.0)
			if float(h.u) >= 1.0: h.phase = "sit"; (s.glow as Node3D).visible = false
		else:
			landed += 1
			(s.glow as Node3D).visible = false
			n.position = h.p0
			h.sit = float(h.sit) - dt
			# it has parked: gone (taxied in) the first moment no one is looking
			if float(h.sit) <= 0.0 and (cam == null or cam.is_position_behind(n.global_position) or not get_viewport().get_visible_rect().grow(60).has_point(cam.unproject_position(n.global_position)) or cam.global_position.distance_to(n.global_position) > 900.0):
				done.append(i)
	for i in done:
		var s: Dictionary = ships[i]
		(s.node as Node3D).visible = false; (s.node as Node3D).scale = Vector3.ONE; (s.glow as Node3D).visible = true
		s.wait = _rng.randf_range(4.0, 12.0)
		_held.erase(i)
	stats.held = _held.size(); stats.landed = landed
	if not shown and not _held.is_empty(): _release_all()

# ------------------------------------------------------------------ gulls over the docks
var _gulls: Array = []            # { node, c: Vector3, r: Vector2, h, w, ph, thr, arrive 0..1, from: Vector3 }
var _gulls_tried := false
const DOCKS := ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"]

func _gull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(0, 0, 0.35), Vector3(-0.08, 0, -0.3), Vector3(0.08, 0, -0.3),
		Vector3(0, 0.02, 0.1), Vector3(-0.75, 0.05, -0.15), Vector3(0, 0.02, -0.12),
		Vector3(0, 0.02, 0.1), Vector3(0, 0.02, -0.12), Vector3(0.75, 0.05, -0.15)]   # docks/sky.gd's gull
	for p in v: st.set_normal(Vector3.UP); st.add_vertex(p)
	return st.commit()

const Atmos495 := preload("res://scripts/level/atmos495/atmos495.gd")
const B588 := preload("res://scripts/level/flock588/flock588.gd")

func _gull_mat() -> Material:
	if Atmos495.t859():      # t859: flock588's bird (the old shader searched for below is no longer there)
		var b := B588.material()
		b.set_shader_parameter("col", GULL_COL_498 if A498 else Color(0.78, 0.78, 0.76))
		return b
	var sw: Node = L.find_child("SkyWorld", false, false)
	if sw == null: return null
	for c in sw.get_children():
		for g in c.get_children():
			if g is MultiMeshInstance3D:
				var m = (g as MultiMeshInstance3D).material_override
				if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("float sp = 9.0 + INSTANCE_CUSTOM.y * 4.0;"):
					var d := (m as ShaderMaterial).duplicate() as ShaderMaterial
					d.set_shader_parameter("col", GULL_COL_498 if A498 else Color(0.78, 0.78, 0.76))   # (SkyWorld's far ones are dark specks)
					return d
	return null

func _build_gulls() -> void:
	_gulls_tried = true
	if L == null or not ("islands" in L): return
	var rect := Rect2(); var any := false; var y := -1e9
	for nm in DOCKS:
		if not (L.islands as Dictionary).has(nm): continue
		var r: Rect2 = L.islands[nm]
		rect = r if not any else rect.merge(r); any = true
		y = maxf(y, float((L.heights as Dictionary).get(nm, 0.0)))
	if not any: return
	var mat := _gull_mat()
	if mat == null:
		if log_on: print("[atmos497] gulls: no SkyWorld gull material, skipped")
		return
	var mesh := B588.mesh() if Atmos495.t859() else _gull_mesh()
	var rng := RandomNumberGenerator.new(); rng.seed = 497003
	var c2 := rect.get_center()
	var rad := Vector2(clampf(rect.size.x * 0.4, 18.0, 45.0), clampf(rect.size.y * 0.4, 18.0, 45.0))
	# [offset in the docks' rect (share of its half size), height over the decks, count, angular speed, recovery it comes back at]
	var spec := [[Vector2(-0.25, 0.1), 13.0, 6, 0.11, 0.3], [Vector2(0.3, -0.2), 18.0, 5, -0.09, 0.6]]
	for f in spec:
		var n := Node3D.new(); n.name = "Atmos497Gulls"; L.add_child(n); n.visible = false
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh
		mm.instance_count = int(f[2])
		for j in mm.instance_count:
			var o := Vector3(rng.randf_range(-5, 5), rng.randf_range(-1.5, 1.5), rng.randf_range(-5, 5) - j * 0.6)
			mm.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.9, 1.15) * (GULL_SCALE_498 if A498 else 1.0)), o))
			mm.set_instance_custom_data(j, Color(rng.randf(), rng.randf(), 0, 0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		var off: Vector2 = f[0]
		var c := Vector3(c2.x + off.x * rect.size.x * 0.5, y + float(f[1]), c2.y + off.y * rect.size.y * 0.5)
		var away := Vector3(c.x - 25.0, 0, c.z + 5.0).normalized()          # out over open air, away from the islands' middle
		if away.length() < 0.5: away = Vector3.RIGHT
		_gulls.append({ node = n, c = c, r = rad * rng.randf_range(0.7, 1.0), h = 2.0, w = f[3], ph = rng.randf() * TAU, thr = f[4],
			arrive = 0.0, from = c + away * 240.0 + Vector3(0, 35, 0) })
		stats.gulls += mm.instance_count
		if log_on: print("[atmos497] gulls over the docks at ", c.snapped(Vector3.ONE * 0.1), " radius ", rad)

func _gull_at(f: Dictionary, t: float) -> Vector3:
	var a: float = t * float(f.w) + float(f.ph)
	var r: Vector2 = f.r
	var p: Vector3 = (f.c as Vector3) + Vector3(cos(a) * r.x, sin(a * 2.0) * float(f.h), sin(a) * r.y)
	var e := smoothstep(0.0, 1.0, float(f.arrive))
	return (f.from as Vector3).lerp(p, e)

## each flock glides in from open air (30 s) once the recovery reaches its turn, then wheels over the piers
func _gulls_step(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var t := Time.get_ticks_msec() * 0.001
	for f in _gulls:
		var goal := 1.0 if (_mode != "" and k >= float(f.thr)) else 0.0
		f.arrive = move_toward(float(f.arrive), goal, dt / 30.0) if goal > 0.0 else 0.0
		var nd: Node3D = f.node
		var vis: bool = shown and float(f.arrive) > 0.0 and cam != null and cam.global_position.distance_to(f.c) < GULL_GATE
		if nd.visible != vis: nd.visible = vis
		if not vis: continue
		var p := _gull_at(f, t)
		var p2 := _gull_at(f, t + 0.3)
		nd.position = p
		var fw := p2 - p
		if fw.length() > 0.001: nd.rotation.y = atan2(fw.x, fw.z)
