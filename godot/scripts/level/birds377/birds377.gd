extends Node3D
## birds377 (H177, 2026-12-14): level 1's birds behave like birds. Measured with birds377_log.gd and the bird-visit driver
## (birds377_drive.gd): report /mnt/project-files/manager/birds377/report.md. Existing bird models and systems only.
## Before, each perched-bird system flushed on its own rule (Vesk within 3-4.5 m, a bot within 7 m; nothing for running,
## dashing, landing, shots or blasts), flew straight off in a line (the plaza pigeons in any direction, toward Vesk too),
## went invisible after 3-6 s and later reappeared out of thin air 7 m over the perch (the turbine gulls never came back).
## Here every perched bird (life48/life70/life102 sparrows and pigeons, life163's nest gulls, the plaza pigeons, the
## turbine gulls, and a few new gulls where the level was empty of them) is flown by one controller:
##   startle   Vesk near (2.4 m standing, out to ~6 m at a run), dashing (7 m) or landing hard (8.5 m), his shots (14 m
##             round him, 6 m round where they hit), blasts (danger364's booms, 10 m+), bots (5 m); one bird going takes
##             the rest of its group (6 m) with it a moment later, each in its own time
##   flight    a short steep climb away from the threat, then a curved flight to a free perch 8-45 m off that is not back
##             toward the threat, checked clear of colliders and of fly339's map of visible scenery (else it circles
##             overhead a while and looks again); wings beat on the climb, the turn-in and the landing flare, glide on the
##             way down and between beats in level flight; banks into turns. Never hidden, never teleported
##   settle    sits where it landed (the same idle as at home), and flies home 12-30 s later once home is quiet
##   sounds    a wing-clap / call rides the bird that took off (a small pool of 3D players parented to it); the
##             life48-family takeoff flap stays snd114's (it reads the item's state, kept in step here)
## Circling flocks: the cableway/docks gull wheels (Life70Sky) moved as rigid wheels (same angular speed, fixed spacing):
## each gull now drifts on its own slow offset (kept out of fly339's taken cells); those and the plaza/terrace flocks
## beat-and-glide by climb instead of flapping nonstop, and face and bank along their real path.
## PC tier only (Device.lite(): off). `--no-birds377` off. Shared files: one line each in life48.gd (skip the item it
## flies), life163.gd (no own flush for a gull it flies) and weapon_feel.gd (shot_at).
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const B513 := preload("res://scripts/level/bird513/bird513.gd")   # bird shapes (PC)
const S498 := preload("res://scripts/level/spike498/spike498.gd")
const SRC := preload("res://scripts/level/birds377/birds377_src.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const I101 := preload("res://scripts/level/inter101/inter101.gd")
const Device := preload("res://scripts/device.gd")
const SPOTS := preload("res://scripts/level/birds377/birds377_spots.gd")
const F339 := preload("res://scripts/level/fly339/fly339.gd")

static var ON: bool = not OS.get_cmdline_user_args().has("--no-birds377")
static var inst: Node = null
static var _hits: Array = []     # [pos] shot impacts this frame (weapon_feel)

enum { REST, WAIT, UP, FLY, LOITER }
const ACTIVE := 75.0        # m from Vesk: resting birds further off are left alone (flying ones always step)
const SOLID := 0xFFFFFFFF & ~((1 << 9) | (1 << 10) | (1 << 23))
const SWEEP := 1.35         # wing sweep (rad) folding a life48-style wing back along the body

var birds: Array = []       # every perched bird flown here
var mine: Array = []        # birds377's own (the new gulls)
var spots: Array = []       # perches: { p, area, by } (homes are their bird's own)
var circ: Array = []        # circling birds
var rng := RandomNumberGenerator.new()
var t := 0.0
var _adopt_t := 2.0
var _seen := {}
var _boom_seen := {}
var _shots := -1
var _vy_min := 0.0
var _prev_ground := true
var _bots: Array = []
var _bot_t := 0.0
var _threats: Array = []    # [pos, radius, kind]
const P499 := preload("res://scripts/level/perf499/perf499.gd")
var _th_p := PackedVector3Array(); var _th_r := PackedFloat64Array(); var _th_y := PackedFloat64Array()   # the same, packed
var _snd_gap := 0.0
var _sw_t := 0.0
var _sw_hits: Array = []   # switch positions thrown this frame
var _pool: Array = []
var _built := false
var _q := PhysicsRayQueryParameters3D.new()
var _lite := false
var _frame := 0
var _near: Array = []       # flying, waiting to go, or sitting within 12 m of Vesk: stepped every frame
var _far: Array = []
var _sort_t := 0.0

func _sort(pp: Vector3) -> void:
	_near.clear(); _far.clear()
	for b in birds:
		var p: Vector3 = b.pos
		b.nr = b.st != REST or (absf(p.x - pp.x) < 12.0 and absf(p.z - pp.z) < 12.0)
		if b.nr: _near.append(b)
		elif absf(p.x - pp.x) < ACTIVE and absf(p.z - pp.z) < ACTIVE: _far.append(b)
var _recent: Array = []
var stats := { taken = 0, added = 0, flush = 0, group = 0, moves = 0, loiter = 0, home = 0, blocked = 0, sounds = 0, circ = 0 }
var log_on := OS.get_cmdline_user_args().has("--birds377-debug")

static func shot_at(pos: Vector3) -> void:
	if inst != null and is_instance_valid(inst): _hits.append(pos)

var _gone := false      # the level is going (is_inside_tree() still says yes while it leaves)
func _ready() -> void:
	tree_exiting.connect(func() -> void: _gone = true)
	_lite = Device.lite()
	if not ON or _lite: set_process(false); return
	inst = self
	rng.seed = 377
	process_priority = 10600      # after the life systems and inter101 have moved their birds this frame
	_q.collision_mask = SOLID
	for i in 4:
		var p := AudioStreamPlayer3D.new(); p.bus = "World"; p.unit_size = 4.0; p.max_distance = 38.0
		p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -18.0
		add_child(p); _pool.append(p)
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[birds377] ", stats))

func _exit_tree() -> void:
	if inst == self: inst = null

## soak496: a bird and its perch point at each other, and nothing frees such a pair when this node goes
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or not preload("res://scripts/level/soak496/soak496.gd").ON: return
	for b in birds: b.spot = null; b.home_spot = null
	for s in spots: s.by = null

# ---------------------------------------------------------------- taking the birds over
func _adopt() -> void:
	var L := get_parent()
	var t0 := Time.get_ticks_usec()
	for v in SRC.collect(L, _names if S498.ON else null):
		if O868.ON and Time.get_ticks_usec() - t0 > O868.SLICE_US:      # o868: a few birds a frame
			if O868.LOG: O868.lap("birds adopt", t0)
			if not await F265.frame(self): return
			t0 = Time.get_ticks_usec()
		if not is_instance_valid(v.n): continue
		var n: Node3D = v.n
		var id := n.get_instance_id()
		if _seen.has(id): continue
		if v.kind == "circle":
			_seen[id] = true
			circ.append({ n = n, wl = v.wl, wr = v.wr, sys = v.sys, prev = n.global_position, yaw = n.rotation.y, has = false,
				f = Vector3(rng.randf_range(0.07, 0.16), rng.randf_range(0.1, 0.22), rng.randf_range(0.06, 0.15)),
				ph = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU), amp = (2.6 if v.sys == "Life70Sky" else 0.0),
				flap = rng.randf() * TAU, cyc = rng.randf() * 3.0, w = 0.0, roll = 0.0, off = Vector3.ZERO })
			stats.circ += 1
			B513.circling(circ[-1])
			continue
		if v.sys == "Birds377": continue
		var d: Dictionary = v.d
		var b := { sys = v.sys, n = n, wl = v.wl, wr = v.wr, d = d, st = REST, fwd = -1.0, rest_z = 0.0, sweep = false, amp = 0.75,
			small = true, hide_w = false }
		match v.sys:
			"Life48", "Life70", "Life102":
				if int(d.state) != 0: continue
				d.b377 = true
				b.home = n.get_parent().to_global(d.perch); b.sweep = true
			"Life163":
				if int(d.st) != 0: continue
				d.b377 = true
				b.home = n.get_parent().to_global(d.nest); b.rest_z = 1.25; b.amp = 0.8; b.small = false
				var i1 = I101.inst
				if i1 != null and is_instance_valid(i1): (i1._gulls as Array).erase(d)
			"Pigeons":
				if d.away: continue
				var pz: Node = _names.get("PlazaLife") if O868.ON and S498.ON else SRC.node(L, "PlazaLife")
				if pz: (pz.pigeons as Array).erase(d)
				B513.stand(n, SOLID)      # (they hung 10 cm over the paving)
				b.home = n.global_position; b.fwd = 1.0; b.hide_w = true
				_pigeon_wings(b)
			"SkyPolish":
				if float(d.t) >= 0.0: continue
				var sk: Node = _names.get("SkyPolish") if O868.ON and S498.ON else SRC.node(L, "SkyPolish")
				if sk: (sk._birds as Array).erase(d)
				b.home = n.global_position; b.fwd = 1.0; b.rest_z = -1.3; b.small = false
			_: continue
		_seen[id] = true
		_init_bird(b)
		stats.taken += 1
	if I101.inst != null and is_instance_valid(I101.inst):
		for b in birds:
			if b.sys == "Life163": (I101.inst._gulls as Array).erase(b.d)
	if O868.LOG: O868.lap("birds adopt", t0)

func _init_bird(b: Dictionary) -> void:
	var n: Node3D = b.n
	var l1045: Vector3 = preload("res://scripts/level/l1045/l1045.gd").place(b.home)      # l1045: on what is drawn
	if l1045 != b.home: b.home = l1045; n.global_position = l1045
	b.pos = b.home; b.at = b.home; b.home_yaw = n.rotation.y
	b.par_yaw = (n.get_parent() as Node3D).global_rotation.y if n.get_parent() is Node3D else 0.0
	b.vel = Vector3.ZERO; b.tt = 0.0; b.flap = rng.randf() * TAU; b.fold = 1.0; b.cyc = rng.randf() * 3.0
	b.ph = rng.randf() * TAU; b.idle_t = rng.randf_range(2.0, 8.0); b.yaw_to = n.rotation.y; b.roll = 0.0; b.w = 0.0
	b.loiters = 0; b.back_t = 0.0; b.wait = 0.0; b.from = Vector3.ZERO; b.flee = Vector3.FORWARD; b.path = []; b.u = 0.0
	b.len = 1.0; b.lt = 0.0; b.c = Vector3.ZERO; b.a = 0.0; b.r = 6.0; b.going_home = false; b.off_p = b.home; b.dir = 1.0
	b.idx = birds.size()
	var s := { p = b.home, area = _area(b.home), by = b, home = true }
	spots.append(s); b.spot = s; b.home_spot = s
	B513.perched(b)
	if b.sweep: _wings(b, 0.0, 1.0)
	birds.append(b)

## the plaza pigeons are a body and a tail: give them two wings (hidden while they sit) in the pigeon's own grey
func _pigeon_wings(b: Dictionary) -> void:
	var n: Node3D = b.n
	var m := StandardMaterial3D.new(); m.albedo_color = Color("6f7a86"); m.roughness = 0.9
	var bm := BoxMesh.new(); bm.size = Vector3(0.22, 0.02, 0.12)
	var ws := []
	for sd in [-1, 1]:
		var piv := Node3D.new(); piv.position = Vector3(0.07 * sd, 0.17, 0.0); n.add_child(piv)
		var w := MeshInstance3D.new(); w.mesh = bm; w.material_override = m; w.position = Vector3(0.11 * sd, 0, 0)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; piv.add_child(w)
		piv.visible = false
		ws.append(piv)
	b.wl = ws[0]; b.wr = ws[1]
	b.d.wl = ws[0]; b.d.wr = ws[1]

## new gulls where the level had none (docks, mast, yard): the life48 bird, gull-coloured and a size up
var _adding := false
func _add_new() -> void:
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 8; s.rings = 4
	var wm := BoxMesh.new(); wm.size = Vector3(0.34, 0.02, 0.2)
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.93, 0.93, 0.9); white.roughness = 0.9
	var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.55, 0.6, 0.66); grey.roughness = 0.9
	var beak := StandardMaterial3D.new(); beak.albedo_color = Color(0.95, 0.6, 0.2); beak.roughness = 0.8
	var t0 := Time.get_ticks_usec()
	for e in SPOTS.NEW:
		if _adding and Time.get_ticks_usec() - t0 > 2000:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			t0 = Time.get_ticks_usec()
		var p: Vector3 = e[0]
		var n := Node3D.new(); n.name = "Gull377"; add_child(n)
		n.global_position = p; n.rotation.y = float(e[1])
		n.scale = Vector3.ONE * 1.3
		var body := MeshInstance3D.new(); body.mesh = s; body.material_override = white; body.scale = Vector3(0.2, 0.18, 0.36); body.position.y = 0.1; n.add_child(body)
		var head := MeshInstance3D.new(); head.mesh = s; head.material_override = white; head.scale = Vector3(0.12, 0.11, 0.12); head.position = Vector3(0, 0.22, -0.16); n.add_child(head)
		var bk := MeshInstance3D.new(); bk.mesh = wm; bk.material_override = beak; bk.scale = Vector3(0.12, 1.2, 0.35); bk.position = Vector3(0, 0.21, -0.24); n.add_child(bk)
		var ws := []
		for sd in [-1, 1]:
			var piv := Node3D.new(); piv.position = Vector3(0.09 * sd, 0.15, 0); n.add_child(piv)
			var w := MeshInstance3D.new(); w.mesh = wm; w.material_override = grey; w.position = Vector3(0.17 * sd, 0, 0); piv.add_child(w)
			ws.append(piv)
		var b := { sys = "Birds377", n = n, wl = ws[0], wr = ws[1], d = {}, st = REST, fwd = -1.0, rest_z = 0.0, sweep = true,
			amp = 0.75, small = false, hide_w = false, home = p }
		_seen[n.get_instance_id()] = true
		_init_bird(b)
		mine.append(b)
		stats.added += 1
	for e0 in SPOTS.SPARE:
		var e: Vector3 = preload("res://scripts/level/l1045/l1045.gd").place(e0)
		spots.append({ p = e as Vector3, area = _area(e as Vector3), by = null, home = false })
	_built = true

func _area(p: Vector3) -> String:
	var lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	if lib == null or lib.get("L") == null: return ""
	return lib.area_at(p)

# ---------------------------------------------------------------- per frame
var _name_i := -1
const O868 := preload("res://scripts/level/o868/o868.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
var _names := {}
## o868: the systems looked up a little a frame (one found before is kept), then the birds taken over
var _looking := false
func _look_up() -> void:
	if _looking: return
	_looking = true
	for nm in SRC.NAMES:
		var had = _names.get(nm)
		if had != null and is_instance_valid(had) and had.is_inside_tree(): continue
		_names[nm] = await O868.node(self, get_parent(), nm)
		if _gone or not is_inside_tree(): return
	await _adopt()
	_looking = false

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	dt = F887.cap(dt)
	t += dt
	if not _built:
		if t < 3.0: return
		if preload("res://scripts/level/first506/first506.gd").ON:      # first506: a few gulls a frame; nothing else here starts until they are in
			if not _adding: _adding = true; _add_new()
			return
		_built = true; _add_new()
	_adopt_t -= dt
	if _adopt_t <= 0.0 and t < 150.0 and O868.ON and S498.ON: _adopt_t = 3.0; _look_up()
	elif _adopt_t <= 0.0 and t < 150.0: _adopt_t = 3.0; _name_i = 0; _names = {}; if not S498.ON: _adopt()
	if S498.ON and _name_i >= 0:      # spike498: the systems looked up one a frame, then the birds taken over
		var t0 := Time.get_ticks_usec()
		if _name_i < SRC.NAMES.size(): _names[SRC.NAMES[_name_i]] = SRC.node(get_parent(), SRC.NAMES[_name_i]); _name_i += 1
		else: _name_i = -1; _adopt()
		if O868.LOG: O868.lap("birds", t0)
	var pp := pl.global_position
	_sw_t -= dt
	if _sw_t <= 0.0: _sw_t = 2.0; _watch_switches()
	_q.exclude = [pl.get_rid()]
	_find_threats(pl, pp, dt)
	_snd_gap -= dt
	_frame += 1
	_sort_t -= dt
	if _sort_t <= 0.0: _sort_t = 0.4; _sort(pp)
	for b in _near: _step(b, dt, pp)
	# the rest (sitting, away from Vesk): a third of them a frame, each with three frames' time
	var k := _frame % 3
	while k < _far.size():
		var b: Dictionary = _far[k]
		if b.st == REST: _step(b, dt * 3.0, pp)
		elif not b.nr: b.nr = true; _near.append(b)       # took off with its group: stepped every frame from the next
		k += 3
	_hits.clear()
	for c in circ: _circle(c, dt, pp)

func _find_threats(pl: Node3D, pp: Vector3, dt: float) -> void:
	_threats.clear()
	var v: Vector3 = pl.get("velocity") if pl.get("velocity") != null else Vector3.ZERO
	var hs := Vector2(v.x, v.z).length()
	var r := 2.4 + hs * 0.45
	var dashing: bool = pl.get("dash_t") != null and (float(pl.dash_t) > 0.0 or float(pl.since_dash) < 0.25)
	if dashing: r = maxf(r, 7.0)
	var grounded: bool = pl.get("grounded") == true
	if not grounded: _vy_min = minf(_vy_min, v.y)
	elif not _prev_ground:
		if -_vy_min > 6.0: r = maxf(r, 8.5)
		_vy_min = 0.0
	_prev_ground = grounded
	_threats.append([pp, r, "vesk"])
	var cb = pl.get("combat")
	if cb != null and cb.get("shots_fired") != null:
		var sf: int = cb.shots_fired
		if _shots >= 0 and sf > _shots: _recent.append([pp, 14.0, "shot", _frame + 3])
		_shots = sf
	for h in _hits: _recent.append([h, 6.0, "hit", _frame + 3])
	for h in _sw_hits: _recent.append([h, 6.0, "switch", _frame + 3])
	_sw_hits.clear()
	for bm in D364.booms:
		var key := "%.3f" % float(bm[0])
		if _boom_seen.has(key): continue
		_boom_seen[key] = true
		_recent.append([bm[1] as Vector3, 10.0 + 6.0 * float(bm[2]), "boom", _frame + 3])
	if _boom_seen.size() > 64: _boom_seen.clear()
	_bot_t -= dt
	if _bot_t <= 0.0:
		_bot_t = 0.3
		_bots.clear()
		for bt in get_tree().get_nodes_in_group("bots"):
			if bt is Node3D and bt.is_inside_tree() and not bt.is_in_group("dead") and bt.get("dead") != true:
				var bp := (bt as Node3D).global_position
				if bp.distance_to(pp) < ACTIVE: _bots.append(bp)
	for bp in _bots: _threats.append([bp, 5.0, "bot"])
	# one-off events (a shot, a hit, a blast, a switch) stay 3 frames: far sitting birds are looked at every 3rd frame
	for i in range(_recent.size() - 1, -1, -1):
		if int(_recent[i][3]) < _frame: _recent.remove_at(i)
		else: _threats.append(_recent[i])
	if not P499.ON: return
	_th_p.clear(); _th_r.clear(); _th_y.clear()
	for th in _threats: _th_p.append(th[0]); _th_r.append(float(th[1])); _th_y.append(1.6 if th[2] == "vesk" else 1.0)

## a breaker or switch thrown: what sits on or by it goes (SkyPolish flushed its turbine gulls this way)
func _watch_switches() -> void:
	var st = Game.story
	if st == null or st.get("switches") == null: return
	for sw in st.switches:
		if is_instance_valid(sw) and sw.has_signal("activated") and not sw.activated.is_connected(_on_switch):
			sw.activated.connect(_on_switch.bind(sw))

func _on_switch(_a, sw) -> void:
	if is_instance_valid(sw) and sw is Node3D: _sw_hits.append((sw as Node3D).global_position)

func _scared(p: Vector3) -> Array:
	if P499.ON:      # perf499: the same test over packed arrays, filled once a frame
		for i in _th_p.size():
			var d := p - _th_p[i]
			d.y *= _th_y[i]
			if d.length() < _th_r[i]:
				if P499.CHECK: P499.check("birds377 threats", _threats[i] == _scared_old(p))
				return _threats[i]
		if P499.CHECK: P499.check("birds377 threats", _scared_old(p).is_empty())
		return []
	return _scared_old(p)

func _scared_old(p: Vector3) -> Array:
	for th in _threats:
		var q: Vector3 = th[0]
		var dy := (p.y - q.y) * (1.6 if th[2] == "vesk" else 1.0)
		if Vector3(p.x - q.x, dy, p.z - q.z).length() < float(th[1]): return th
	return []

## somewhere is quiet: Vesk not within 9 m, no bot within 8 m, no blast lately
func _quiet(p: Vector3, pp: Vector3) -> bool:
	if p.distance_to(pp) < 9.0: return false
	for bp in _bots: if (bp as Vector3).distance_to(p) < 8.0: return false
	var now := D364.now()
	for bm in D364.booms:
		if now - float(bm[0]) < 6.0 and (bm[1] as Vector3).distance_to(p) < 16.0: return false
	return true

func _step(b: Dictionary, dt: float, pp: Vector3) -> void:
	var st: int = b.st
	if st == REST:
		var p: Vector3 = b.pos
		var th := _scared(p)
		if not th.is_empty():
			_takeoff(b, th[0])
			_group(b, th[0])
			return
		_idle(b, dt)
		if b.spot != b.home_spot:
			b.back_t -= dt
			if b.back_t <= 0.0:
				if _quiet(b.home, pp) and _quiet(p, pp): _go_home(b)
				else: b.back_t = rng.randf_range(4.0, 8.0)
		return
	if st == WAIT:
		b.wait -= dt
		_idle(b, dt)
		if b.wait <= 0.0: _takeoff(b, b.from)
		return
	var n: Node3D = b.n
	var old: Vector3 = b.pos
	var np := old
	match st:
		UP:
			b.tt += dt
			b.vel.y = maxf(b.vel.y - 3.0 * dt, 2.0)
			np = old + b.vel * dt
			if b.tt > b.up_t: _plan(b, np, pp)
		FLY:
			var rem: float = (1.0 - b.u) * b.len
			var cruise: float = 7.5 if b.small else 8.5
			var sp := lerpf(2.4, cruise, clampf(rem / 3.0, 0.0, 1.0))
			b.u = minf(1.0, b.u + sp * dt / b.len)
			np = _bez(b.path, b.u)
			if b.u >= 1.0:
				_land(b); return
		LOITER:
			b.tt += dt
			b.a += dt * 0.95 * b.dir
			var want: Vector3 = b.c + Vector3(cos(b.a) * b.r, sin(b.a * 0.7) * 0.8, sin(b.a) * b.r)
			var dv := (want - old)
			var spd := minf(dv.length() / maxf(dt, 0.001), 8.0)
			np = old + dv.normalized() * spd * dt if dv.length() > 0.001 else old
			if b.tt > b.lt: _plan(b, np, pp)
	# a frame step through a collider: climb out and circle (never through)
	if np.distance_to(old) > 0.001 and b.st != REST:
		_q.from = old; _q.to = np + (np - old).normalized() * 0.2
		var hit := get_world_3d().direct_space_state.intersect_ray(_q)
		var hp: Vector3 = hit.position if not hit.is_empty() else Vector3.INF
		if not hit.is_empty() and hp.distance_to(b.at) > 1.2 and hp.distance_to(b.off_p) > 1.2:
			stats.blocked += 1
			if log_on and stats.blocked <= 30: print("[birds377] blocked %s st %d at %s by %s<%s" % [b.sys, b.st, old.snapped(Vector3.ONE * 0.1), hit.collider.name, hit.collider.get_parent().name])
			# slide back off it and circle somewhere clear of it
			var away := old - hp; away.y = maxf(away.y, 0.3)
			np = old + away.normalized() * 2.0 * dt
			if b.st != LOITER: _loiter(b, old, 6.0)
			b.c = old + away.normalized() * 3.0 + Vector3(0, 2.0, 0); b.r = 3.0
	var vel := (np - old) / maxf(dt, 0.001)
	b.vel = vel if b.st != UP else b.vel
	b.pos = np
	n.global_position = np
	if b.d.has("pos") and b.sys.begins_with("Life") and b.sys != "Life163": b.d.pos = np    # life48 culls by it
	_pose(b, vel, dt)

func _group(b: Dictionary, from: Vector3) -> void:
	var p: Vector3 = b.pos
	for o in birds:
		if o == b or o.st != REST: continue
		var d := (o.pos as Vector3).distance_to(p)
		if d > 6.0: continue
		o.st = WAIT; o.from = from; o.wait = 0.06 + d * 0.05 + rng.randf_range(0.0, 0.18)
		stats.group += 1

func _takeoff(b: Dictionary, from: Vector3, calm := false) -> void:
	var n: Node3D = b.n
	var away: Vector3 = (b.pos as Vector3) - from; away.y = 0
	if away.length() < 0.1: away = Vector3(cos(b.ph), 0, sin(b.ph))
	away = away.normalized()
	# and not toward Vesk either (a blast or a shot's hit on his far side)
	var pl: Node3D = Game.player
	if pl != null and from.distance_to(pl.global_position) > 1.0:
		var fv: Vector3 = (b.pos as Vector3) - pl.global_position; fv.y = 0
		if fv.length() < 12.0 and fv.length() > 0.1:
			var sum := away + fv.normalized() * 1.2
			away = sum.normalized() if sum.length() > 0.2 else fv.normalized()
	away = away.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	b.flee = away; b.from = from
	b.vel = away * rng.randf_range(2.6, 3.6) + Vector3(0, rng.randf_range(4.2, 5.2), 0)
	if calm: b.vel = away * 2.5 + Vector3(0, 3.2, 0)
	# something over it (an awning, a beam): off sideways first
	_q.from = b.pos + Vector3(0, 0.25, 0); _q.to = (b.pos as Vector3) + (b.vel as Vector3) * 0.6
	if not get_world_3d().direct_space_state.intersect_ray(_q).is_empty(): b.vel = away * 5.0 + Vector3(0, 0.8, 0)
	b.off_p = b.pos
	b.up_t = rng.randf_range(0.45, 0.65) if not calm else 0.5
	b.st = UP; b.tt = 0.0
	if b.spot != null: (b.spot as Dictionary).by = null if not b.spot.home else b
	b.at = b.pos
	n.scale = Vector3.ONE * (1.3 if b.sys == "Birds377" else 1.0)
	n.rotation.x = 0.0
	match b.sys:
		"Life48", "Life70", "Life102": b.d.state = 1              # snd114's wing-clap on the 0 -> 1 change
		"Life163":
			b.d.st = 9
			var hd: Node3D = b.d.head; hd.rotation = Vector3.ZERO
	if b.hide_w: (b.wl as Node3D).visible = true; (b.wr as Node3D).visible = true
	if not calm:
		stats.flush += 1
		_sound(b)

func _go_home(b: Dictionary) -> void:
	b.going_home = true
	var h: Vector3 = b.home
	_takeoff(b, (b.pos as Vector3) - ((h - b.pos) as Vector3).normalized() * 3.0, true)

## where to now: a free perch 8-45 m off, quiet, not back over the threat, on a clear path; else circle up here a while
func _plan(b: Dictionary, p: Vector3, pp: Vector3) -> void:
	var cands: Array = []
	if b.going_home and b.loiters >= 3: b.going_home = false      # home stays busy: somewhere else for now
	if b.going_home:
		cands.append(b.home_spot)
	else:
		for s in spots:
			if s.by != null and s.by != b: continue
			if s.home and s != b.home_spot: continue
			var sp: Vector3 = s.p
			var d := sp.distance_to(p)
			if d < 8.0 or d > 45.0: continue
			var dir := Vector3(sp.x - p.x, 0, sp.z - p.z).normalized()
			var dot := dir.dot(b.flee)
			if dot < -0.3 and b.loiters < 3: continue
			if not _quiet(sp, pp) or not _scared(sp).is_empty(): continue
			cands.append([absf(d - 20.0) * 0.6 + (1.0 - dot) * 6.0 + rng.randf() * 5.0, s])
		cands.sort_custom(func(x, y): return x[0] < y[0])
		cands = cands.slice(0, 4).map(func(x): return x[1])
	for s in cands:
		if not _quiet(s.p, pp) and b.going_home: break
		var path := _path(p, b.vel, s.p)
		if path.is_empty(): continue
		b.path = path; b.u = 0.0; b.len = _bez_len(path); b.st = FLY; b.at = s.p
		s.by = b; b.spot = s
		if b.loiters > 0 or b.going_home: pass
		b.loiters = 0
		return
	_loiter(b, p, rng.randf_range(5.0, 9.0))

func _loiter(b: Dictionary, p: Vector3, secs: float) -> void:
	if b.st == FLY and b.spot != null and not b.spot.home: b.spot.by = null
	b.st = LOITER; b.tt = 0.0; b.lt = secs; b.loiters += 1
	var c: Vector3 = p + (b.flee as Vector3) * 4.0 + Vector3(0, 4.0, 0)
	var fl = F339.me
	if fl != null and is_instance_valid(fl) and fl.built:
		for k in 6:
			if not fl.blocked_at(c, 1.5): break
			c.y += 2.0
	c.y = minf(c.y, maxf(p.y, (b.home as Vector3).y) + 10.0)     # not up past where life48's culling (24 m over Vesk) hides it
	b.c = c; b.r = rng.randf_range(5.0, 7.5); b.a = atan2(p.z - c.z, p.x - c.x); b.dir = 1.0 if rng.randf() < 0.5 else -1.0
	stats.loiter += 1

## a cubic curve out along the climb, over and down onto the perch; checked against colliders and visible scenery
func _path(p: Vector3, v: Vector3, to: Vector3) -> Array:
	var hv := Vector3(v.x, 0, v.z)
	var out := hv.normalized() if hv.length() > 0.3 else Vector3(to.x - p.x, 0, to.z - p.z).normalized()
	var d := Vector2(to.x - p.x, to.z - p.z).length()
	var fl = F339.me
	var fl_ok: bool = fl != null and is_instance_valid(fl) and fl.built
	var space := get_world_3d().direct_space_state
	for lift in [0.0, 4.0, 9.0]:
		var top: float = maxf(p.y, to.y) + 2.0 + d * 0.08 + lift
		var p1 := p + out * minf(6.0, d * 0.35); p1.y = maxf(p1.y, top)
		var back := Vector3(p.x - to.x, 0, p.z - to.z).normalized()
		var p2 := to + back * minf(4.0, d * 0.3); p2.y = maxf(to.y + 2.2, top - 1.5)
		var path := [p, p1, p2, to]
		var ok := true
		var prev := p
		for i in range(1, 13):
			var q := _bez(path, i / 12.0)
			var near_end := q.distance_to(to) < 1.2 or q.distance_to(p) < 1.0
			if not near_end:
				_q.from = prev; _q.to = q
				if not space.intersect_ray(_q).is_empty(): ok = false; break
				if fl_ok and q.distance_to(to) > 1.8 and q.distance_to(p) > 1.5 and fl.blocked_at(q, 0.25): ok = false; break
			prev = q
		if ok: return path
	return []

func _bez(c: Array, u: float) -> Vector3:
	var a: Vector3 = c[0]; var b: Vector3 = c[1]; var cc: Vector3 = c[2]; var d: Vector3 = c[3]
	var v := 1.0 - u
	return a * (v * v * v) + b * (3.0 * v * v * u) + cc * (3.0 * v * u * u) + d * (u * u * u)

func _bez_len(c: Array) -> float:
	var l := 0.0; var prev: Vector3 = c[0]
	for i in range(1, 13):
		var q := _bez(c, i / 12.0); l += q.distance_to(prev); prev = q
	return maxf(l, 0.5)

func _land(b: Dictionary) -> void:
	var n: Node3D = b.n
	b.pos = b.at; n.global_position = b.at
	b.st = REST; b.vel = Vector3.ZERO; b.tt = 0.0
	n.rotation.x = 0.0; n.rotation.z = 0.0
	var home: bool = b.spot == b.home_spot
	if home:
		stats.home += 1
		b.going_home = false
		n.rotation.y = b.home_yaw
		if b.d.has("pos") and b.sys != "Life163": b.d.pos = b.home
	else:
		stats.moves += 1
		b.back_t = rng.randf_range(12.0, 30.0)
	b.yaw_to = n.rotation.y
	match b.sys:
		"Life48", "Life70", "Life102": b.d.state = 0
		"Life163": b.d.st = 0; b.d.tt = 3.0
	if b.hide_w: (b.wl as Node3D).visible = false; (b.wr as Node3D).visible = false

# ---------------------------------------------------------------- looks
func _idle(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	if b.fold < 1.0:
		b.fold = minf(1.0, b.fold + dt * 4.0)
		_wings(b, b.w * (1.0 - b.fold), b.fold)
	if b.sys == "Life163": B513.show(b, absf((b.wl as Node3D).rotation.z) > 0.95); return            # life163's own idle (look about, preen, stretch) runs on its gull
	b.idle_t -= dt
	if b.idle_t <= 0.0:
		b.idle_t = rng.randf_range(2.5, 7.0)
		b.yaw_to = n.rotation.y + rng.randf_range(-0.9, 0.9)
	if absf(angle_difference(n.rotation.y, b.yaw_to)) > 0.003: n.rotation.y = lerp_angle(n.rotation.y, b.yaw_to, 1.0 - exp(-5.0 * dt))
	var base: Vector3 = b.pos
	if b.sys == "Pigeons":
		n.rotation.x = maxf(0.0, sin(t * 3.0 + float(b.ph) * 5.0)) * 0.5     # pecking (plaza_life's)
	elif b.sweep:
		var hop := fmod(t * 0.8 + float(b.ph), 6.0)                         # life48's little hop (only moved while it hops)
		if hop < 0.3: n.global_position = base + Vector3(0, 0.04 * sin(hop * 40.0), 0); b.hop = true
		elif b.get("hop", false): n.global_position = base; b.hop = false

func _wings(b: Dictionary, w: float, fold: float) -> void:
	var wl: Node3D = b.wl; var wr: Node3D = b.wr
	if wl == null or wr == null: return
	var rz: float = b.rest_z
	wl.rotation.z = lerpf(w, rz, fold); wr.rotation.z = -lerpf(w, rz, fold)
	if b.sweep: wl.rotation.y = SWEEP * fold; wr.rotation.y = -SWEEP * fold
	B513.show(b, fold > 0.85)

## flaps by what the flight needs: climbing, slow or landing = beat; going down = glide; level = beat a little, glide a little
func _flap_w(c: Dictionary, vel: Vector3, dt: float, burst: bool, amp: float, slow := 4.0) -> float:
	var hs := Vector2(vel.x, vel.z).length()
	c.cyc = fmod(float(c.cyc) + dt, 2.6)
	var beat: bool = burst or vel.y > 0.5 or hs < slow or (vel.y > -0.6 and c.cyc < 0.9)
	if beat:
		var fq := 11.0 if (burst or vel.y > 1.5 or hs < slow) else 8.0
		c.flap = fmod(float(c.flap) + dt * fq * TAU, TAU)
		c.w = amp * sin(c.flap)
	else:
		c.w = lerpf(float(c.w), -0.12, 1.0 - exp(-8.0 * dt))    # glide: wings out, tips a touch up
		c.flap = 0.0
	return c.w

func _pose(b: Dictionary, vel: Vector3, dt: float) -> void:
	var n: Node3D = b.n
	var landing: bool = b.st == FLY and (1.0 - float(b.u)) * float(b.len) < 2.5
	var w := _flap_w(b, vel, dt, b.st == UP or landing, b.amp)
	b.fold = maxf(0.0, b.fold - dt * 7.0)
	_wings(b, w, b.fold)
	var hv := Vector2(vel.x, vel.z)
	if hv.length() > 0.3:
		var yaw := (atan2(-vel.x, -vel.z) if b.fwd < 0.0 else atan2(vel.x, vel.z)) - float(b.par_yaw)
		var dy := angle_difference(n.rotation.y, yaw)
		n.rotation.y = lerp_angle(n.rotation.y, yaw, 1.0 - exp(-7.0 * dt))
		b.roll = lerpf(b.roll, clampf(dy * 1.2, -0.55, 0.55), 1.0 - exp(-5.0 * dt))
	var pitch := clampf(vel.y * 0.07, -0.35, 0.45) + (0.35 if landing else 0.0)
	n.rotation.x = pitch * (-b.fwd)
	n.rotation.z = b.roll * (-b.fwd)

func _circle(c: Dictionary, dt: float, pp: Vector3) -> void:
	var n: Node3D = c.n
	if not is_instance_valid(n) or not n.visible: c.has = false; return
	if absf(n.global_position.x - pp.x) > 130.0 or absf(n.global_position.z - pp.z) > 130.0: c.has = false; return
	if c.amp > 0.0:
		var f: Vector3 = c.f; var ph: Vector3 = c.ph
		var off := Vector3(sin(t * f.x + ph.x) * c.amp, sin(t * f.y + ph.y) * 1.3, cos(t * f.z + ph.z) * c.amp)
		var fl = F339.me
		var base := n.position
		if base == c.get("ws", Vector3.INF): base -= c.off      # its system did not move it this frame
		c.kt = int(c.get("kt", 0)) - 1
		if c.kt <= 0 and fl != null and is_instance_valid(fl) and fl.built:     # (the map is looked at 10 times a second)
			c.kt = 6; c.k = 0.0
			var g := n.get_parent() as Node3D
			for k in [1.0, 0.5]:
				if not fl.blocked_at(g.to_global(base + off * k), 0.4): c.k = k; break
		off *= float(c.get("k", 1.0))
		c.off = (c.off as Vector3).lerp(off, 1.0 - exp(-4.0 * dt))
		n.position = base + c.off
		c.ws = n.position
	var gp := n.global_position
	if not c.has: c.prev = gp; c.has = true; return
	var vel := (gp - (c.prev as Vector3)) / maxf(dt, 0.001)
	c.prev = gp
	if c.sys == "GardenLife": return            # it beats and glides already
	if absf(gp.x - pp.x) > 40.0 or absf(gp.z - pp.z) > 40.0: return     # far: its own wings and turn are fine at that size
	var w := _flap_w(c, vel, dt, false, 0.6, 1.5)      # (the scripted flocks circle slowly: slow is slower for them)
	var wl: Node3D = c.wl; var wr: Node3D = c.wr
	wl.rotation.z = w; wr.rotation.z = -w
	if c.amp > 0.0 and Vector2(vel.x, vel.z).length() > 0.5:
		var yaw := atan2(-vel.x, -vel.z) if c.sys == "Life70Sky" else n.rotation.y
		var dy := angle_difference(float(c.yaw), yaw)
		c.yaw = lerp_angle(float(c.yaw), yaw, 1.0 - exp(-6.0 * dt))
		c.roll = lerpf(float(c.roll), clampf(dy * 8.0, -0.5, 0.5), 1.0 - exp(-3.0 * dt))
		n.rotation.y = c.yaw; n.rotation.z = c.roll

# ---------------------------------------------------------------- sound
## a wing-clap (small birds) or a call (gulls) that rides the bird; snd114 already claps for the life48 family
func _sound(b: Dictionary) -> void:
	if _snd_gap > 0.0 or b.sys in ["Life48", "Life70", "Life102"]: return
	var nm := "s114_wing_flap" if b.small else "gull_call"
	if not Snd.has_sound(nm): return
	var pl: AudioStreamPlayer3D = null
	for p in _pool:
		if not (p as AudioStreamPlayer3D).playing: pl = p; break
	if pl == null: return
	var st := Snd.stream(Snd.pick(nm))
	if st == null: return
	_snd_gap = 0.5
	if pl.get_parent() != b.n: pl.reparent(b.n, false)
	pl.position = Vector3(0, 0.2, 0)
	pl.stream = st; pl.volume_db = (-8.0 if b.small else -11.0) + rng.randf_range(-1.5, 0.5); pl.pitch_scale = rng.randf_range(0.93, 1.07)
	pl.play()
	stats.sounds += 1
