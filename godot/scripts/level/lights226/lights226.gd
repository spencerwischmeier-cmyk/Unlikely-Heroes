extends Node
## lights226: the level's existing lamps, windows and signs get slow, uneven life (`--no-lights226` = off).
## The survey (lights226_probe.gd, `--lights226-probe`) found about 80 % of the lights, glowing materials and sign
## letters near each story zone never change at all, so a lit street read like a photo. Nothing new is added; only
## things that already glow, and only ones no other script animates:
##   - warm lamps (OmniLight / SpotLight): a slow, barely-there breath (+-3 %, 5-11 s, each its own phase), and about
##     one lamp in nine is "worn": every 25-80 s it dips for a moment (one to three quick stutters, to ~55 %).
##     A worn lamp's own glowing bulb (a small warm emissive mesh within 1.6 m) dips with it.
##   - warm glowing materials used by many meshes (windows, light strips in the static batches): now and then
##     (every 20-70 s) one eases to a new level between 85 % and 106 % over 2-5 s, so a block's windows change
##     a little over a minute instead of holding one value. Each material on its own clock.
##   - sign titles (Label3D, lit: bright, unshaded, letters 0.3 m+): about one in ten is a worn sign; every 40-120 s a
##     short stutter (0.1-0.3 s) dims it to ~65 %.
## Rules: the start values are read after glow170's last pass (24 s in); an item whose value someone else changes
## (a script that animates it, liberation's lamps, chaos fires, the hit flash) is released and never touched
## again. Only items within NEAR m of the camera run. Reduced flashing (Game.calm()): everything is put back to
## its start value and held steady (no breath, no dips, no drifts). Phones / web (Device tier not pc): off.
## Not touched: the grade, tonemap, environment glow, Vesk's rim, enemies, Dodger, pickups, hazard / signal lamps
## (red, cyan), the mast's aviation beacons (they blink together on purpose, like real ones).
## `--lights226-log` prints what was picked; `--lights226-fast` (stills) shortens every wait to a few seconds.

const P501 := preload("res://scripts/level/perf501/perf501.gd")
const P289 := preload("res://scripts/level/perf289/perf289.gd")
const P495 := preload("res://scripts/level/perf495/perf495.gd")
const B299 := preload("res://scripts/level/boot299/boot299.gd")   # boot299: the scan runs in slices of a few ms (it was one ~270 ms frame at 24 s), the same picks in the same order
const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: its three searches are one, spread over frames (--no-spike504)
const START := 24.0
const NEAR := 70.0
const SKIP := ["Player", "Dodger", "Body", "Enemy", "Bot", "Crane", "Pickup", "Crate", "crate", "wpn_", "grin", "eyes",
	"Gizmart", "gizmart", "Swing", "Hazard", "loudspeaker", "Panic", "SkyWorld", "Chaos", "Liberation", "Cutscene", "Hud", "HUD"]

var on := false
var log_on := OS.get_cmdline_user_args().has("--lights226-log")
var fast := OS.get_cmdline_user_args().has("--lights226-fast")
var lamps: Array = []    # { l, base, ph, rate, worn, next, dip_t, dip_end, stut, bulb, bulb_base, last }
var mats: Array = []     # { m, base, k, from, to, t0, dur, next, last }
var signs: Array = []    # { lb, base, obase, next, end, last }
var t := 0.0
var _near_t := 0.0
var _calm := false
var released := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	if preload("res://scripts/device.gd").tier() != "pc": return   # (phones / web: off)
	rng.seed = 226
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0 if fast else START): return
	if O862:      # not while a story fight runs (after a Continue one is often on by now): the lamps can wait, at most 3 min
		var left := 180
		while left > 0 and preload("res://scripts/level/docks105/fight_clear.gd").fighting():
			left -= 1
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	if B299.ON:
		if not await _scan_sliced(): return
	else: _scan()
	on = true

static func warm(c: Color) -> bool:
	return c.r > 0.8 and c.g > 0.45 and c.b < 0.72 and c.r >= c.g and c.g > c.b

var _skip_memo := {}   # boot299: node -> _skip result (the walk up the parents is shared by siblings)
func _skip(n: Node) -> bool:
	if B299.ON: return _skip_m(n)
	var q := n
	var L: Node = get_parent()
	while q != null and q != L:
		var nm := String(q.name)
		for s in SKIP: if nm.contains(s): return true
		if q is CharacterBody3D or q is RigidBody3D: return true
		q = q.get_parent()
	return q == null

func _own_skip(q: Node) -> bool:
	var nm := String(q.name)
	for s in SKIP: if nm.contains(s): return true
	return q is CharacterBody3D or q is RigidBody3D

func _skip_m(n: Node) -> bool:
	var L: Node = get_parent()
	if n == null: return true
	if n == L: return false
	var k := n.get_instance_id()
	if _skip_memo.has(k): return _skip_memo[k]
	var r := _own_skip(n) or _skip_m(n.get_parent())
	_skip_memo[k] = r
	return r

## o862 (`--no-o862` = off): this search runs once per load, 24 s in, so after a Continue it lands in the first fight. It read the
## name and every material of 18,000 things. Now it asks for the glowing materials first, once per mesh and per material, and only
## those few things have their names looked at. Slices of 2 ms, picking the lamps from the lists is spread out too, and a running
## story fight is waited out.
static var O862: bool = not OS.get_cmdline_user_args().has("--no-o862")
static var SLICE_US := 2000 if O862 else 4000
var _mat_warm := {}    # material id -> warm and glowing (emptied when the search ends)
var _mesh_mats := {}   # mesh id -> its StandardMaterial3Ds, by surface

func _is_warm(m: Material) -> bool:
	var sm := m as StandardMaterial3D
	if sm == null: return false
	var id := sm.get_instance_id()
	if not _mat_warm.has(id): _mat_warm[id] = sm.emission_enabled and sm.emission_energy_multiplier > 0.05 and sm.transparency == 0 and warm(sm.emission)
	return _mat_warm[id]

func _warm_of_mesh(mesh: Mesh) -> Array:
	var id := mesh.get_instance_id()
	if not _mesh_mats.has(id):
		var a: Array = []
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if _is_warm(m): a.append(m)
		_mesh_mats[id] = a
	return _mesh_mats[id]

## the probe's emissive_mats(), warm and solid ones only, in the same order
func _warm_mats(g: GeometryInstance3D) -> Array:
	var over: Array = [g.material_override] if _is_warm(g.material_override) else []
	var own: Array = []
	if g is MeshInstance3D:
		var mi: MeshInstance3D = g
		if mi.mesh == null: return over
		var n := mi.mesh.get_surface_count(); var swapped := false
		for s in n: if mi.get_surface_override_material(s) != null: swapped = true; break
		if not swapped: own = _warm_of_mesh(mi.mesh)
		else:
			for s in n:
				var m := mi.get_surface_override_material(s)
				if m == null: m = mi.mesh.surface_get_material(s)
				if _is_warm(m): own.append(m)
	elif g is MultiMeshInstance3D:
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		if mm and mm.mesh: own = _warm_of_mesh(mm.mesh)
	return own if over.is_empty() else over + own

var _slice_us := 0
## boot299: true when the slice is used up; then waits a frame (false when this node left the tree)
func _yield() -> bool:
	if Time.get_ticks_usec() - _slice_us < SLICE_US: return true
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
	_slice_us = Time.get_ticks_usec()
	return true

## boot299: _scan() with a frame break every ~4 ms (same order, so the same rng draws and the same picks)
func _scan_sliced() -> bool:
	var L: Node = get_parent()
	var P = load("res://scripts/level/lights226/lights226_probe.gd")
	_slice_us = Time.get_ticks_usec()
	var users := {}
	var got = null
	if S504.ON:
		got = await S504.search(self, L, ["GeometryInstance3D", "Light3D", "Label3D"])
		if got == null: return false
		_slice_us = Time.get_ticks_usec()
	var geo: Array = got[0] if S504.ON else L.find_children("*", "GeometryInstance3D", true, false)
	if not await _yield(): return false
	var k := 0
	for g in geo:
		k += 1
		if (not O862 or k % 16 == 0) and not await _yield(): return false
		if not is_instance_valid(g) or not g.is_inside_tree(): continue
		if O862:
			var w := _warm_mats(g)
			if w.is_empty() or g is Label3D or _skip(g): continue
			for m in w:
				if not users.has(m): users[m] = []
				users[m].append(g)
			continue
		if g is Label3D or _skip(g): continue
		for m in P.emissive_mats(g):
			var sm: StandardMaterial3D = m
			if not warm(sm.emission) or sm.transparency != 0: continue
			if not users.has(sm): users[sm] = []
			users[sm].append(g)
	_skip_memo.clear()
	if not await _yield(): return false      # load498: each search in a frame of its own
	var lights: Array = got[1] if S504.ON else L.find_children("*", "Light3D", true, false)
	if not await _yield(): return false
	var labels: Array = got[2] if S504.ON else L.find_children("*", "Label3D", true, false)
	if not await _yield(): return false
	for m in users: users[m] = users[m].filter(func(g): return is_instance_valid(g))
	for m in users.keys(): if (users[m] as Array).is_empty(): users.erase(m)
	_mat_warm.clear(); _mesh_mats.clear()
	if O862 and not await _yield(): return false
	await _scan(users, lights.filter(func(l): return is_instance_valid(l) and l.is_inside_tree()), labels.filter(func(l): return is_instance_valid(l) and l.is_inside_tree()))
	_skip_memo.clear()
	return is_inside_tree()

## f1166 (`--no-f1166` = off): the level still frees pieces in the frame breaks of the search. One freed in the break just before
## _scan() was a script error there, and no lamp, window or sign of that level moved. Now what is gone is left out after each break,
## and a material whose first piece is gone goes by the next one that uses it.
static var F1166: bool = not OS.get_cmdline_user_args().has("--no-f1166")
func _live(a: Array) -> Array:
	return a.filter(func(g): return is_instance_valid(g) and g.is_inside_tree())

func _scan(pre_users = null, pre_lights = null, pre_labels = null) -> void:
	var cut: bool = O862 and pre_users != null      # o862: a break wherever 2 ms are used up (the same draws of rng, in the same order)
	var L: Node = get_parent()
	var P = load("res://scripts/level/lights226/lights226_probe.gd")
	# glowing materials: who uses them
	var users := {}   # mat -> [GeometryInstance3D]
	for g in ([] if pre_users != null else L.find_children("*", "GeometryInstance3D", true, false)):
		if g is Label3D or _skip(g): continue
		for m in P.emissive_mats(g):
			var sm: StandardMaterial3D = m
			if not warm(sm.emission) or sm.transparency != 0: continue
			if not users.has(sm): users[sm] = []
			users[sm].append(g)
	if pre_users != null: users = pre_users
	if F1166 and cut:
		for m in users.keys():
			users[m] = _live(users[m])
			if (users[m] as Array).is_empty(): users.erase(m)
	# small bulbs: one-user materials on small meshes, by position
	var bulbs: Array = []   # [pos, mat]
	for m in users:
		if users[m].size() == 1 and users[m][0] is MeshInstance3D:
			var mi: MeshInstance3D = users[m][0]
			if mi.get_aabb().size.length() < 1.2: bulbs.append([mi.global_position, m])
	var taken := {}
	for l in (pre_lights if pre_lights != null else L.find_children("*", "Light3D", true, false)):
		if cut:
			if not await _yield(): return
			if not is_instance_valid(l) or not l.is_inside_tree(): continue
		if l is DirectionalLight3D or _skip(l): continue
		var li := l as Light3D
		if not warm(li.light_color) or li.light_energy < 0.2: continue
		var e := { l = li, base = li.light_energy, ph = rng.randf() * TAU, rate = TAU / rng.randf_range(5.0, 11.0),
			worn = rng.randf() < 0.11, next = rng.randf_range(4.0, 30.0) if fast else rng.randf_range(25.0, 80.0),
			dip_end = -1.0, stut = 0, bulb = null, bulb_base = 0.0, last = li.light_energy, near = false, released = false }
		if e.worn:
			var best := 1.6
			for b in bulbs:
				var d: float = (b[0] as Vector3).distance_to(li.global_position)
				if d < best and not taken.has(b[1]): best = d; e.bulb = b[1]
			if e.bulb: taken[e.bulb] = true; e.bulb_base = (e.bulb as StandardMaterial3D).emission_energy_multiplier
		lamps.append(e)
	for m in users:
		if cut and not await _yield(): return
		if F1166 and cut: users[m] = _live(users[m])
		if taken.has(m) or (users[m] as Array).is_empty() or cut and not is_instance_valid(users[m][0]): continue
		var sm: StandardMaterial3D = m
		mats.append({ m = sm, base = sm.emission_energy_multiplier, k = 1.0, from = 1.0, to = 1.0, t0 = 0.0, dur = 1.0,
			next = rng.randf_range(3.0, 15.0) if fast else rng.randf_range(10.0, 60.0), last = sm.emission_energy_multiplier,
			node = users[m][0], users = users[m].size(), pos = (users[m][0] as Node3D).global_position, near = false, released = false })
	for lb in (pre_labels if pre_labels != null else L.find_children("*", "Label3D", true, false)):
		if cut:
			if not await _yield(): return
			if not is_instance_valid(lb) or not lb.is_inside_tree(): continue
		var la := lb as Label3D
		if _skip(la) or la.shaded or la.modulate.v < 0.8 or la.text.strip_edges().length() < 3: continue
		if la.font_size * la.pixel_size < 0.3: continue   # (titles only: a stutter on a small sub-line doesn't read)
		if rng.randf() > 0.1: continue
		signs.append({ lb = la, base = la.modulate, obase = la.outline_modulate, next = rng.randf_range(3.0, 20.0) if fast else rng.randf_range(40.0, 120.0),
			end = -1.0, last = la.modulate, released = false })
	if log_on:
		print("[l226] lamps %d (worn %d, with bulb %d), window/strip materials %d, worn signs %d" % [lamps.size(),
			lamps.filter(func(e): return e.worn).size(), lamps.filter(func(e): return e.bulb != null).size(), mats.size(), signs.size()])
		for s in signs: print("[l226]   worn sign '%s'" % (s.lb as Label3D).text.replace("\n", " ").left(30))

var _busy: Array = []       # perf495
var _busy_on := false
const O775 := preload("res://scripts/level/o775/o775.gd")     # o775: idle work left out
var _third := 0
var _near_lamps: Array = []; var _near_n := -1      # perf501
const O736 := preload("res://scripts/level/o736/o736.gd")     # o736: sleeps while nobody can see it
var _lit: Array = []; var _lit_n := -1; var _lit_f := 0

## the near lamps whose light reaches the picture, listed again every 6th frame (a 3% breath nobody can see is left out);
## a worn lamp always counts: it keeps its own time for its dips
func _lit_lamps(cam: Camera3D) -> Array:
	_lit_f -= 1
	if _lit_f > 0 and _lit_n == lamps.size(): return _lit
	_lit_f = 6; _lit_n = lamps.size()
	var fr := cam.get_frustum()
	_lit = _near_lamps.filter(func(e):
		if e.worn or not is_instance_valid(e.l): return true
		var l: Light3D = e.l
		var r: float = 2.0 + (l.omni_range if l is OmniLight3D else (l.spot_range if l is SpotLight3D else 1e6))
		var p := l.global_position
		for pn: Plane in fr: if pn.distance_to(p) > r: return false
		return true)
	return _lit

func _process(dt: float) -> void:
	dt = preload("res://scripts/level/beat505/beat505.gd").step(2, dt)     # beat505: every other frame above ~100 fps
	if dt < 0.0: return
	if not on: return
	t += dt
	var calm: bool = Game.calm()
	if calm != _calm:
		_calm = calm
		if calm: _restore()
	if calm: return
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3.ZERO
	_near_t -= dt
	var check := _near_t <= 0.0
	if check: _near_t = 0.5
	var fast_skip: bool = P289.ON and not check
	var again: Array = _near_lamps if P501.ON and fast_skip and _near_n == lamps.size() else lamps     # perf501: only those in range between the passes
	if O736.ON and cam and P501.ON and fast_skip and _near_n == lamps.size(): again = _lit_lamps(cam)
	if P501.CHECK and fast_skip and _near_n == lamps.size(): P501.count("lamps", lamps.filter(func(e): return e.near) == _near_lamps)
	var turn := -1
	_third = (_third + 1) % 3
	for e in again:
		if fast_skip and not e.near: continue   # perf289: a far lamp is left alone; it is looked at on the 0.5 s pass
		turn += 1
		if fast_skip and O775.ON and turn % 3 != _third and not e.worn: continue
		if e.released or not is_instance_valid(e.l): continue   # (freed: a typed var would error)
		var l: Light3D = e.l
		if absf(l.light_energy - float(e.last)) > 0.0005: _release_lamp(e); continue   # someone else drives it
		if check: e.near = l.global_position.distance_to(cp) < NEAR
		if not e.get("near", false): continue
		var k := 1.0 + 0.03 * sin(t * float(e.rate) + float(e.ph))
		if e.worn:
			if t > float(e.next) and float(e.dip_end) < 0.0:
				e.dip_end = t + rng.randf_range(0.12, 0.45); e.stut = rng.randi_range(1, 3)
			if float(e.dip_end) > 0.0:
				if t >= float(e.dip_end):
					e.dip_end = -1.0; e.next = t + (rng.randf_range(4.0, 30.0) if fast else rng.randf_range(25.0, 80.0))
				else:
					var left := float(e.dip_end) - t
					var dark := fmod(left * 8.0 * float(e.stut), 1.0) < 0.55
					if dark: k *= 0.55
			if e.bulb: P495.bulb(e, float(e.bulb_base) * (0.6 if k < 0.8 else 1.0))     # perf495
		l.light_energy = float(e.base) * k; e.last = l.light_energy
	if P501.ON and check: _near_lamps = lamps.filter(func(e): return e.get("near", false)); _near_n = lamps.size(); _lit_n = -1
	if check or not P495.ON: _busy_on = false      # perf495: every window on the 0.5 s pass, the busy ones between
	turn = -1
	for e in (_busy if _busy_on else mats):
		turn += 1
		if _busy_on and O775.ON and turn % 3 != _third: continue
		# perf289: far and settled until its next change: the old pass would only have found nothing to do
		if fast_skip and not e.near and t <= float(e.next) and t - float(e.t0) >= float(e.dur):
			if P289.CHECK and not e.get("released", false):
				# perf289 check: the old pass would have written nothing here (or found it released)
				P289.checks += 1
				var mm: StandardMaterial3D = e.m
				if absf(float(e.k) * float(e.base) - mm.emission_energy_multiplier) >= 0.0005 and absf(mm.emission_energy_multiplier - float(e.last)) <= 0.0005:
					P289.misses += 1
			continue
		var m: StandardMaterial3D = e.m
		if absf(m.emission_energy_multiplier - float(e.last)) > 0.0005: e.released = true
		if e.get("released", false): continue
		if check: e.near = (e.pos as Vector3).distance_to(cp) < NEAR * 1.5
		if P495.ON and t <= float(e.next) and e.get("p495", false):     # perf495: settled, and its glow already written
			if P495.CHECK: P495.count("glow", absf(float(e.base) * lerpf(float(e.from), float(e.to), 1.0) - m.emission_energy_multiplier) < 0.000001 * maxf(1.0, float(e.base)) and t - float(e.t0) >= float(e.dur))
			continue
		if t > float(e.next):
			e.from = e.k; e.to = rng.randf_range(0.85, 1.06); e.t0 = t; e.dur = rng.randf_range(2.0, 5.0)
			e.next = t + (rng.randf_range(3.0, 15.0) if fast else rng.randf_range(20.0, 70.0))
			e.p495 = false
		var a := clampf((t - float(e.t0)) / float(e.dur), 0.0, 1.0)
		e.k = lerpf(float(e.from), float(e.to), a * a * (3.0 - 2.0 * a))
		if not e.get("near", false) and a >= 1.0 and absf(float(e.k) * float(e.base) - m.emission_energy_multiplier) < 0.0005: continue
		m.emission_energy_multiplier = float(e.base) * float(e.k); e.last = m.emission_energy_multiplier
		e.p495 = a >= 1.0
	if P495.ON and not _busy_on: _busy = P495.busy(mats, t); _busy_on = true
	if P495.CHECK:
		for e in mats:
			if e.get("released", false) or _busy.has(e): continue
			var em: float = (e.m as StandardMaterial3D).emission_energy_multiplier
			if absf(em - float(e.last)) > 0.0005: continue      # someone else drives it now (let go of on the next pass)
			P495.count("busy", t <= float(e.next) and t - float(e.t0) >= float(e.dur) and absf(float(e.k) * float(e.base) - em) < 0.0005)
	for s in signs:
		if not is_instance_valid(s.lb) or s.get("released", false): continue
		var lb: Label3D = s.lb
		if lb.modulate != (s.last as Color): s.released = true; continue
		if t > float(s.next) and float(s.end) < 0.0: s.end = t + rng.randf_range(0.1, 0.3)
		var dim := false
		if float(s.end) > 0.0:
			if t >= float(s.end): s.end = -1.0; s.next = t + (rng.randf_range(3.0, 20.0) if fast else rng.randf_range(40.0, 120.0))
			else: dim = fmod((float(s.end) - t) * 14.0, 1.0) < 0.6
		var want: Color = (s.base as Color).darkened(0.35) if dim else s.base
		if lb.modulate != want:
			lb.modulate = want
			lb.outline_modulate = Color(s.obase, (s.obase as Color).a * (0.6 if dim else 1.0))
		s.last = lb.modulate

func _release_lamp(e: Dictionary) -> void:
	e.released = true
	if e.bulb: (e.bulb as StandardMaterial3D).emission_energy_multiplier = float(e.bulb_base)
	released += 1
	if log_on: print("[l226] released %s (another script drives it)" % (e.l as Node).name)

## reduced flashing: every item back to its start value, held there
func _restore() -> void:
	_busy_on = false
	for e in lamps:
		# perf289: a far lamp someone else drives is only noticed on the 0.5 s pass: check it here first
		if not e.released and is_instance_valid(e.l) and absf((e.l as Light3D).light_energy - float(e.last)) > 0.0005: _release_lamp(e)
		if e.released: continue
		if is_instance_valid(e.l): (e.l as Light3D).light_energy = float(e.base); e.last = float(e.base)
		if e.bulb: (e.bulb as StandardMaterial3D).emission_energy_multiplier = float(e.bulb_base)
		e.dip_end = -1.0
	for e in mats:
		if absf((e.m as StandardMaterial3D).emission_energy_multiplier - float(e.last)) > 0.0005: e.released = true
		if e.get("released", false): continue
		(e.m as StandardMaterial3D).emission_energy_multiplier = float(e.base); e.last = float(e.base); e.k = 1.0; e.from = 1.0; e.to = 1.0; e.p495 = false
	for s in signs:
		if is_instance_valid(s.lb) and not s.get("released", false):
			(s.lb as Label3D).modulate = s.base; (s.lb as Label3D).outline_modulate = s.obase; s.last = s.base; s.end = -1.0
	if log_on: print("[l226] reduced flashing: all steady")
