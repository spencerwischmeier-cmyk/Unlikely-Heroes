extends Node3D
## inter91 (2026-12-06): fourth interactive-environment pass. react44/71/73 made props tumble, swing and pop; life/event
## passes made people react; this one answers Vesk in the places that stayed dead:
##   - WADING: the Roof Gardens' water channels and the koi pond. Walking through them throws up ripples, a spray of
##     droplets and a splash; a dash or a landing in the water throws a bigger one.
##   - TREES: running or dashing under a tree crown, landing hard beside it, or hitting it with a blaster shot shakes
##     leaves loose; they drift down (pooled, a rustle with it). The crowns are instanced blobs, so the leaves are the response.
##   - HANGING THINGS: the junkyard clothesline and every other swinging prop on the JunkLife nodes (lanterns, tags, hooks)
##     swing wider for a few seconds when Vesk dashes or runs past, lands near them or shoots near them (junk_life.gd multiplies its
##     swing by `1 + s.g`; this node feeds and decays `g`), with a cloth flap.
##   - MACHINES: generators (and workbenches) hum a little louder as he comes near (a looping bed that opens with distance), cough a spark when he
##     stands beside them, and shudder with a spark and a ding when he lands beside them or shoots them.
## Everything is decoration: no collision, no lights, no instance uniforms, shared meshes and materials, small pools (phones get
## fewer), and nothing runs per frame unless Vesk is within 30 m of one of the registered things (the near lists are refreshed
## four times a second). Existing sounds only. `--no-inter91` turns it all off, `--inter91-test` runs the headless check
## (inter91_test.gd), `--inter91-log` prints counts.

const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
const C94 := preload("res://scripts/level/card94/card94.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Device := preload("res://scripts/device.gd")

const NEAR_R := 30.0
const KICK_R := 6.5

# registries filled while the level is built (garden_kit.gd), in the kit's own coordinates
static var water_reg: Array = []     # { node: MeshInstance3D, w, d, round }
static var tree_reg: Array = []      # { root: Node3D, base: Vector3 (local), crown: Vector3 (local), r }
static var inst: Node3D = null

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-inter91")

## garden_kit.water(): a shallow surface Vesk can wade through
static func reg_water(mi: MeshInstance3D, w: float, d: float, round_ := false) -> void:
	for e in water_reg:
		if not is_instance_valid(e.node): water_reg.clear(); break
	water_reg.append({ node = mi, w = w, d = d, round = round_ })

## garden_kit.tree(): where the crown is (kit-local; the kit root moves with the level)
static func reg_tree(root: Node3D, base: Vector3, crown: Vector3, r: float) -> void:
	for e in tree_reg:
		if not is_instance_valid(e.root): tree_reg.clear(); break
	tree_reg.append({ root = root, base = base, crown = crown, r = r })

## weapon_feel.impact(): a shot hit the world here
static func shot(pos: Vector3) -> void:
	if inst != null and is_instance_valid(inst): inst._shot(pos)

var L: Node3D
var stats := { ready = false, waters = 0, trees = 0, hosts = 0, machines = 0, wades = 0, splashes = 0, leaves = 0, kicks = 0, sparks = 0, shudders = 0 }
var _phone := false
var _boss := false
var _waters: Array = []      # { inv: Transform3D, w, d, round, y }
var _trees: Array = []       # { base, crown, r, cd }
var _hosts: Array = []       # nodes with a `swingers` array
var _sw: Array = []          # all their swinger dictionaries
var _machines: Array = []    # { node, home, pos, t, cd, hum }
var _near_w: Array = []
var _near_t: Array = []
var _near_h: Array = []
var _near_m: Array = []
var _near_clock := 0.0
var _kicked: Array = []      # swinger dictionaries with g > 0
var _shake: Array = []       # machines shuddering
var _prev_ground := true
var _vy_min := 0.0
var _step_t := 0.0
var _cloth_cd := 0.0
var _pool_leaf: Array = []
var _pool_spray: Array = []
var _ring_pool: Array = []   # { n, mat, t, s, on }
var _mesh := {}
var _mat := {}

func setup(level: Node3D) -> void:
	L = level
	inst = self
	_phone = Device.phone()
	Game.boss_started.connect(func(_n): _boss = true)
	Game.boss_defeated.connect(func(_n): _boss = false)
	_collect.call_deferred()

func _exit_tree() -> void:
	if inst == self: inst = null

## the registries are in kit-local coordinates; read the final positions once the level has settled
func _collect() -> void:
	for _i in 6:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for e in water_reg:
		var mi: MeshInstance3D = F1167.here(e.node)
		if not is_instance_valid(mi) or not mi.is_inside_tree(): continue
		_waters.append({ inv = mi.global_transform.affine_inverse(), c = mi.global_position, w = e.w, d = e.d, round = e.round, y = mi.global_position.y })
	for e in tree_reg:
		var r: Node3D = F1167.here(e.root)
		if not is_instance_valid(r) or not r.is_inside_tree(): continue
		_trees.append({ base = r.to_global(e.base), crown = r.to_global(e.crown), r = e.r, cd = 0.0 })
	for n in L.find_children("*", "Node3D", true, false):
		if "swingers" in n and n.swingers is Array and not (n.swingers as Array).is_empty():
			_hosts.append(n)
			for sd in n.swingers:   # (not the fast little wobblers)
				if sd.amp is Vector3 and (sd.amp as Vector3).length() < 0.5 and sd.speed < 4.0: _sw.append(sd)
	_machines_find()
	stats.waters = _waters.size(); stats.trees = _trees.size(); stats.hosts = _sw.size(); stats.machines = _machines.size()
	stats.ready = true
	if OS.get_cmdline_user_args().has("--inter91-log"): print("[inter91] ", stats)

# ------------------------------------------------------------------ machines
const MACHINE_STEMS := ["generator", "workbench"]

func _machines_find() -> void:
	var seen: Array = []
	for n in L.find_children("*", "Node3D", true, false):
		if n is GPUParticles3D or n is CPUParticles3D or n is MeshInstance3D: continue
		var nm := String(n.name).to_lower()
		var ok := false
		for s in MACHINE_STEMS:
			if nm.begins_with(s): ok = true
		if not ok or (n.get_parent() and _stem(n.get_parent()) == _stem(n)): continue
		var p: Vector3 = (n as Node3D).global_position
		var dup := false
		for q in seen:
			if (q as Vector3).distance_to(p) < 1.0: dup = true
		if dup: continue
		seen.append(p)
		_machines.append({ node = n, home = (n as Node3D).position, pos = p + Vector3(0, 0.9, 0), t = 0.0, cd = 0.0, hum = nm.begins_with("generator") })
		if nm.begins_with("generator"): _hum(p)

func _stem(n: Node) -> String: return String(n.name).to_lower().rstrip("0123456789")

## a looping hum that opens as Vesk comes near (the ambient emitter beds fade by distance and share a small pool)
func _hum(p: Vector3) -> void:
	var e = AE.of(L)
	if e == null: return
	var s := "mast_transformer_buzz" if Snd.has_sound("mast_transformer_buzz") else "relay_hum"
	if Snd.has_sound(s): e.add_bed(s, p + Vector3(0, 0.9, 0), -12.0, 3.0, 11.0, { tag = "inter91" })

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not stats.ready or _boss: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	_tick_fx(dt)
	_cloth_cd -= dt
	_near_clock -= dt
	var pp: Vector3 = pl.global_position
	if _near_clock <= 0.0:
		_near_clock = 0.25
		_refresh(pp)
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var grounded: bool = pl.grounded
	var dashing: bool = pl.dash_t > 0.0 or pl.since_dash < 0.25
	# landing: the fall speed of the last frames in the air
	var impact := 0.0
	if not grounded: _vy_min = minf(_vy_min, vel.y)
	elif not _prev_ground:
		impact = -_vy_min
		_vy_min = 0.0
	_prev_ground = grounded
	if _near_w.is_empty() and _near_t.is_empty() and _near_h.is_empty() and _near_m.is_empty() and _kicked.is_empty() and _shake.is_empty(): return
	_wade(pp, hs, dashing, impact, dt)
	_trees_react(pp, hs, dashing, impact, dt)
	_swing_react(pp, hs, dashing, impact)
	_machines_react(pp, impact, dt)
	_decay_kicks(dt)

func _refresh(pp: Vector3) -> void:
	var r2 := NEAR_R * NEAR_R
	_near_w = _waters.filter(func(w): return (w.c as Vector3).distance_squared_to(pp) < r2)
	_near_t = _trees.filter(func(t): return (t.crown as Vector3).distance_squared_to(pp) < r2)
	_near_h = _sw.filter(func(s): return is_instance_valid(s.node) and (s.node as Node3D).global_position.distance_squared_to(pp) < r2)
	_near_m = _machines.filter(func(m): return (m.pos as Vector3).distance_squared_to(pp) < r2)

# ------------------------------------------------------------------ wading
func _in_water(w: Dictionary, p: Vector3) -> bool:
	var l: Vector3 = (w.inv as Transform3D) * p
	if absf(p.y - w.y) > 0.8: return false
	if w.round: return Vector2(l.x, l.z).length() < minf(w.w, w.d) * 0.5 * 0.92
	return absf(l.x) < w.w * 0.5 and absf(l.z) < w.d * 0.5

func _wade(pp: Vector3, hs: float, dashing: bool, impact: float, dt: float) -> void:
	_step_t -= dt
	for w in _near_w:
		if not _in_water(w, pp): continue
		var foot := Vector3(pp.x, w.y + 0.03, pp.z)
		if impact > 4.0:
			_splash(foot, clampf(0.7 + impact / 14.0, 0.7, 1.6), true)
		elif _step_t <= 0.0 and hs > 1.5:
			_step_t = 0.11 if dashing else (0.2 if hs > 6.0 else 0.32)
			stats.wades += 1
			_splash(foot, 1.0 if dashing else 0.55, dashing)
		return

func _splash(pos: Vector3, size: float, big: bool) -> void:
	stats.splashes += 1
	_ripple(pos, size)
	_burst("spray", pos + Vector3(0, 0.05, 0), size)
	AE.play3("s50_splash", pos, -14.0 + (4.0 if big else 0.0), 0.95 if big else 1.15, 0.12, 0.12)

# ------------------------------------------------------------------ trees
func _trees_react(pp: Vector3, hs: float, dashing: bool, impact: float, dt: float) -> void:
	for t in _near_t:
		t.cd -= dt
		if t.cd > 0.0: continue
		var c: Vector3 = t.crown
		var dxz := Vector2(pp.x - c.x, pp.z - c.z).length()
		var power := 0.0
		var by: float = (t.base as Vector3).y
		if dxz < t.r * 0.95 + 0.5 and pp.y > by - 0.5 and pp.y < c.y + t.r and (hs > 6.5 or dashing): power = 1.0 if dashing else 0.6
		elif impact > 7.0 and dxz < t.r + 4.0 and absf(pp.y - by) < 3.0: power = clampf(impact / 18.0, 0.4, 1.0)
		if power > 0.0: _shake_tree(t, power)

func _shake_tree(t: Dictionary, power: float) -> void:
	t.cd = 2.5
	stats.leaves += 1
	_burst("leaf", (t.crown as Vector3) + Vector3(0, -0.2, 0), power * (t.r as float))
	AE.play3("s50_foliage_rustle", t.crown, -10.0 + 4.0 * power, 0.85, 0.1, 0.2)

# ------------------------------------------------------------------ a shot hit the world
func _shot(pos: Vector3) -> void:
	if not stats.ready or _boss: return
	for t in _near_t:
		var c: Vector3 = t.crown
		var trunk := Geometry3D.get_closest_point_to_segment(pos, t.base, c)
		if t.cd <= 0.0 and (pos.distance_to(c) < t.r + 0.6 or pos.distance_to(trunk) < 0.7): _shake_tree(t, 0.7)
	_kick(pos, 0.9)
	for m in _near_m:
		if (m.pos as Vector3).distance_to(pos) < 2.2 and m.cd <= 0.0: _machine_hit(m, 0.9, true)

# ------------------------------------------------------------------ hanging things
func _swing_react(pp: Vector3, hs: float, dashing: bool, impact: float) -> void:
	if dashing: _kick(pp, 1.4)
	elif hs > 6.0: _kick(pp, 0.6 + 0.04 * minf(hs, 16.0))
	if impact > 6.0: _kick(pp, clampf(impact / 12.0, 0.8, 1.6) * 1.3)

## widen the swing of every hanging thing within KICK_R of `at` (strength 0..~1.6)
func _kick(at: Vector3, k: float) -> void:
	for s in _near_h:
		var nd: Node3D = s.node
		if not is_instance_valid(nd): continue
		var d := nd.global_position.distance_to(at)
		if d > KICK_R: continue
		var g: float = k * (1.0 - d / KICK_R) * 1.4
		if g > s.get("g", 0.0) + 0.05:
			if s.get("g", 0.0) <= 0.0: _kicked.append(s)
			s.g = minf(g, 1.5)
			stats.kicks += 1
			if g > 0.5 and _cloth_cd <= 0.0 and d < 4.0:
				_cloth_cd = 0.9
				AE.play3("s83_kite_flap", nd.global_position, -17.0, 1.2, 0.12, 0.3)

func _decay_kicks(dt: float) -> void:
	var i := _kicked.size() - 1
	while i >= 0:
		var s: Dictionary = _kicked[i]
		s.g = maxf(0.0, s.g - dt * (0.28 + 0.2 * s.g))
		if s.g <= 0.0:
			s.erase("g"); _kicked.remove_at(i)
		i -= 1

# ------------------------------------------------------------------ machines
func _machines_react(pp: Vector3, impact: float, dt: float) -> void:
	for m in _near_m:
		m.cd -= dt
		var d: float = (m.pos as Vector3).distance_to(pp)
		if impact > 6.0 and d < 7.0 and m.cd <= 0.0: _machine_hit(m, clampf(impact / 16.0, 0.4, 1.0), false)
		elif m.hum and d < 3.2 and m.cd <= 0.0 and randf() < dt * 0.25:
			# standing right beside a running generator: it coughs a spark now and then
			m.cd = 1.5
			stats.sparks += 1
			FX.sparks(m.pos + Vector3(randf_range(-0.4, 0.4), 0.4, randf_range(-0.4, 0.4)), Color(1.0, 0.85, 0.5), 3 if _phone else 5, 2.5)
	# shudder (a couple of centimetres)
	var i := _shake.size() - 1
	while i >= 0:
		var m: Dictionary = _shake[i]
		m.t -= dt
		var k := clampf(m.t / 0.45, 0.0, 1.0)
		var nd = m.node
		if is_instance_valid(nd): (nd as Node3D).position = (m.home as Vector3) + Vector3(sin(m.t * 90.0), 0, cos(m.t * 77.0)) * 0.025 * k
		if m.t <= 0.0: _shake.remove_at(i)
		i -= 1

func _machine_hit(m: Dictionary, power: float, from_shot: bool) -> void:
	m.cd = 1.2
	stats.shudders += 1
	if m.t <= 0.0: _shake.append(m)
	m.t = 0.45
	FX.sparks(m.pos + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.5), 3 if _phone else 6, 3.0 + 2.0 * power)
	AE.play3("impact_metal", m.pos, -9.0 + (3.0 if from_shot else 0.0), 0.8, 0.1, 0.15)

# ------------------------------------------------------------------ pooled effects (shared meshes and materials)
func _m(key: String, f: Callable) -> Mesh:
	if not _mesh.has(key): _mesh[key] = f.call()
	return _mesh[key]

func _burst(kind: String, pos: Vector3, size: float) -> void:
	var pool: Array = _pool_leaf if kind == "leaf" else _pool_spray
	var p: CPUParticles3D = null
	for q in pool:
		if not q.emitting: p = q; break
	if p == null:
		if pool.size() >= (2 if _phone else 4): return
		p = _make_burst(kind); pool.append(p)
	p.global_position = pos
	if kind == "leaf": p.emission_sphere_radius = clampf(size * 0.7, 0.3, 1.8)
	else: p.initial_velocity_max = 2.0 + 2.2 * size
	p.restart(); p.emitting = true

func _make_burst(kind: String) -> CPUParticles3D:
	var leaf := kind == "leaf"
	var p := CPUParticles3D.new(); p.one_shot = true; p.local_coords = false; p.explosiveness = 0.85 if leaf else 0.95
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.mesh = _m("leaf" if leaf else "drop", func():
		if not leaf and C94.on():  # card94: soft droplet, not a cube
			var qd := QuadMesh.new(); qd.size = Vector2(0.1, 0.16); return qd
		var b := BoxMesh.new(); b.size = Vector3(0.2, 0.02, 0.14) if leaf else Vector3(0.09, 0.09, 0.09); return b)
	var key := "leafmat" if leaf else "dropmat"
	var m: StandardMaterial3D = _mat.get(key)
	if m == null:
		m = StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
		if not leaf: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if not leaf and C94.on():
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
			m.albedo_texture = C94.drop(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat[key] = m
	p.material_override = m
	var g := Gradient.new()
	if leaf:
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.75, 0.9, 0.3), Color(1.0, 0.8, 0.25), Color(0.92, 0.5, 0.2)])
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 1.0
		p.direction = Vector3(0, -0.4, 0); p.spread = 120.0
		p.initial_velocity_min = 0.2; p.initial_velocity_max = 1.0
		p.gravity = Vector3(0, -1.6, 0); p.damping_min = 0.8; p.damping_max = 1.6
		p.lifetime = 2.2; p.amount = 7 if _phone else 12
		p.angle_min = 0.0; p.angle_max = 360.0
	else:
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(0.85, 0.95, 1.0), Color(0.6, 0.85, 1.0)])
		p.direction = Vector3.UP; p.spread = 40.0
		p.initial_velocity_min = 1.2; p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, -12.0, 0)
		p.lifetime = 0.55; p.amount = 6 if _phone else 10
	p.color_initial_ramp = g
	p.emitting = false
	add_child(p)
	return p

func _ripple(pos: Vector3, size: float) -> void:
	if preload("res://scripts/level/i658/i658.gd").water(pos, size): return      # the water draws it itself
	var r: Dictionary = {}
	for q in _ring_pool:
		if not q.on: r = q; break
	if r.is_empty():
		if _ring_pool.size() >= (2 if _phone else 4): return
		var mi := MeshInstance3D.new()
		mi.mesh = _m("ripple", func(): var t := TorusMesh.new(); t.inner_radius = 0.9; t.outer_radius = 1.0; t.rings = 20; t.ring_segments = 3; return t)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.85, 0.97, 1.0, 0.7)
		mi.material_override = m
		add_child(mi)
		r = { n = mi, mat = m, t = 0.0, s = 1.0, on = false }
		_ring_pool.append(r)
	r.on = true; r.t = 0.0; r.s = size
	var n: MeshInstance3D = r.n
	n.visible = true; n.global_position = pos; n.scale = Vector3.ONE * 0.15

func _tick_fx(dt: float) -> void:
	for r in _ring_pool:
		if not r.on: continue
		r.t += dt
		var k: float = r.t / 0.7
		var mi: MeshInstance3D = r.n
		if k >= 1.0:
			r.on = false; mi.visible = false
		else:
			var s: float = lerpf(0.15, 0.9 * r.s, 1.0 - (1.0 - k) * (1.0 - k))
			mi.scale = Vector3(s, 1.0, s)
			(r.mat as StandardMaterial3D).albedo_color.a = 0.7 * (1.0 - k)
