extends Node3D
## react73 (third interactive-environment pass; react44 = props that tumble and swing, react71 = the docks): the
## reactions those two left out, all cosmetic, none with collision, none on a route.
##   - wall awnings (striped cloth) that dip and spring back when Vesk runs under / through them, lands near them
##     or a bolt hits them (boing);
##   - wind chimes and brass bells on little brackets, and strings of bunting, that ring and sway when he brushes
##     past or shoots near;
##   - footsteps: dust puffs on the scrap/dirt floors (Junkyard, Container Row, Pier A), ripples in react44/react71
##     puddles, leaves scattering in the Roof Gardens (pooled, phones get fewer / no dust);
##   - breakable-looking props (bottles, flowerpots, pumpkins at the stalls) that pop with a puff and shards when
##     Vesk dashes through or shoots them and grow back later (only when he is away).
## Everything sleeps unless Vesk is within 30 m; wall features need a real wall, a clear front and no sign nearby.
## Nothing is shown once a boss fight starts. Existing SFX only (mk_awning_boing, os_chime, os_bell, os_leaves,
## s50_*, crate_break ...). Citizens turning their head / waving was NOT done: the life passes keep their people
## in private dictionaries (no group or signal to hook), so it needs an edit to their files.
## `--no-react73` leaves it all out, `--react73-test` runs the headless check (react73_test.gd), `--react73-log`.

const P499 := preload("res://scripts/level/perf499/perf499.gd")
const K524 := preload("res://scripts/level/kick524/kick524.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Device := preload("res://scripts/device.gd")

const R274 := preload("res://scripts/level/rest274/rest274.gd")
const V495 := preload("res://scripts/level/vfix495/vfix495.gd")
const NEAR_R := 30.0
const RESPAWN := 30.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-react73")

const F1036 := preload("res://scripts/level/f1036/f1036.gd")   # f1036: a prop taken away while it is still listed
var _left1036 := 0             # frames until the lists are looked through (0: nothing left)
func left1036() -> void: _left1036 = 1
var items: Array = []          # every reactive thing (Dictionary)
var near: Array = []
var active: Array = []         # things that are moving
var plan: Array = []           # [{c, r, items: [[kind, sub, n], ...]}]
var puddles: Array = []        # react44 / react71 puddle items (found lazily)
var stats := { ready = false, placed = 0, skipped = 0, awning = 0, chime = 0, bunting = 0, pot = 0, dips = 0, rings = 0, pops = 0, respawns = 0, dust = 0, leaf = 0, ripple = 0 }
var respawn_after := RESPAWN
const G811 := preload("res://scripts/level/g811/g811.gd")
var rng := RandomNumberGenerator.new()
var _dice := preload("res://scripts/level/g995/g995.gd").new()
var dust_zones: Array = []     # Rect2, or Vector3(x, z, radius)
var leaf_zones: Array = []
var _signs: Array = []
var _phone := false
var _off := false
var _frames := 0
var _near_t := 0.0
var _stride := 0.0
var _last_pos := Vector3.INF
var _prev_grounded := true
var _prev_vy := 0.0
var _bolt_prev := {}
var _log := OS.get_cmdline_user_args().has("--react73-log")
var _t := 0.0
var _burst_pool: Array = []
var _ring_pool: Array = []
var _rings: Array = []

# shared render resources
static var _mesh := {}
static var _mat := {}

func _init() -> void:
	name = "React73"
	rng.seed = 7301

func add_cluster(c: Vector3, r: float, its: Array) -> void:
	plan.append({ c = c, r = r, items = its })

func _ready() -> void:
	_phone = Device.phone()
	Game.boss_started.connect(func(_n): _shutdown())
	for n in get_parent().find_children("*", "Label3D", true, false):
		_signs.append((n as Label3D).global_position)

func _shutdown() -> void:
	_off = true; visible = false; set_process(false)

# ---------------------------------------------------------------- shared meshes and materials
static func _m(key: String, f: Callable):
	if not _mesh.has(key): _mesh[key] = f.call()
	return _mesh[key]

static func _mt(key: String, c: Color, rough := 0.85, emit := 0.0) -> StandardMaterial3D:
	if _mat.has(key): return _mat[key]
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough
	if emit > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	_mat[key] = m
	return m

static func _stripe(key: String, a: Color, b: Color) -> StandardMaterial3D:
	if _mat.has(key): return _mat[key]
	var crisp := OS.get_cmdline_user_args().has("--no-clean106")
	# clean106: 4x wider strip with mipmaps (same stripe layout); nearest + no mips shimmered at range
	var w := 8 if crisp else 32
	var img := Image.create(w, 1, false, Image.FORMAT_RGB8)
	for i in w: img.set_pixel(i, 0, a if (i * 8 / w / 2) % 2 == 0 else b)
	if not crisp: img.generate_mipmaps()
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if crisp else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat[key] = m
	return m

func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, vis_end := 70.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 6.0
	parent.add_child(mi)
	return mi

func _box(sz: Vector3) -> Mesh:
	if K524.ON and sz.x != 1.0: return K524.D505.box(sz)     # kick524 (the bunting's string is stretched: left alone)
	return _m("box%s" % sz, func(): var b := BoxMesh.new(); b.size = sz; return b)

func _cyl(key: String, rt: float, rb: float, h: float, seg := 8) -> Mesh:
	var k: Mesh = K524.cyl(rt, rb, h, seg)
	if k: return k
	return _m(key, func(): var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg; c.rings = 1; return c)

# ---------------------------------------------------------------- placement (one cluster per physics frame)
func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 4 or plan.is_empty() or _off: return
	_place(plan.pop_front())
	if plan.is_empty():
		stats.ready = true
		if _log: print("[react73] ", stats)
		Game.mem_mark("react73")

func _floor(p: Vector3, want_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p + Vector3(0, -3.0, 0))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or absf(h.position.y - want_y) > 0.45 or h.normal.y < 0.9: return INF
	return h.position.y

func _free_box(c: Vector3, sz: Vector3, basis := Basis()) -> bool:
	var sh := BoxShape3D.new(); sh.size = sz
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh
	q.transform = Transform3D(basis, c); q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _near_sign(p: Vector3, y0: float) -> bool:
	for s in _signs:
		if Vector2(s.x - p.x, s.z - p.z).length() < 3.2 and s.y > y0 + 0.8 and s.y < y0 + 4.6: return true
	return false

## a wall with room in front: { pos (at the wall, floor y), n (out of the wall) } or {}
func _wall_spot(p: Vector3, fy: float, front: float) -> Dictionary:
	var ss := get_world_3d().direct_space_state
	var k0 := rng.randi() % 4
	for j in 4:
		var k := (k0 + j) % 4
		var d := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5))
		var a := Vector3(p.x, fy + 1.0, p.z)
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d * 4.0))
		if h.is_empty() or absf(h.normal.y) > 0.15: continue
		var hi := ss.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3(0, 2.2, 0), a + Vector3(0, 2.2, 0) + d * 4.0))
		if hi.is_empty() or absf(hi.normal.y) > 0.15 or absf(hi.position.dot(d) - h.position.dot(d)) > 0.35: continue
		var n: Vector3 = h.normal; n.y = 0; n = n.normalized()
		var w: Vector3 = h.position; w.y = fy
		if absf(_floor(w + n * front, fy) - fy) > 0.25: continue     # a floor in front
		var ctr := w + n * (front * 0.5 + 0.1) + Vector3(0, 2.4, 0)  # and open air where the cloth hangs
		if not _free_box(ctr, Vector3(2.6, 0.9, front - 0.1), Basis(Vector3.UP, atan2(n.x, n.z))): continue
		return { pos = w, n = n, gate = V495.on_gate(get_parent(), h.collider) or preload("res://scripts/level/g1164/g1164.gd").mast(get_parent(), h.collider) }      # g1164: nor on a round mast
	return {}

func _place(cl: Dictionary) -> void:
	var here: Array = []
	for it in cl.items:
		var kind: String = it[0]; var n: int = it[2]
		if _phone and kind != "awning": n = int(ceil(n * (0.34 if not OS.get_cmdline_user_args().has("--no-perf79") else 0.5)))
		for i in n:
			_dice.deal(name, rng, cl.c, kind, it[1], i)      # g995: each prop its own dice
			var ok := false
			for attempt in 24:
				var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * float(cl.r)
				var p: Vector3 = cl.c + Vector3(cos(a) * d, 0, sin(a) * d)
				var fy := _floor(p, cl.c.y)
				if fy == INF: continue
				p.y = fy
				var close := false
				for q in here: if q.distance_to(p) < (3.0 if kind != "pot" else 0.9): close = true; break
				if close: continue
				if kind == "pot":
					if not _free_box(p + Vector3(0, 0.4, 0), Vector3(0.9, 0.7, 0.9)): continue
					_make_pot(G811.apart(it[1], p, _pot_spot.bind(cl.c.y)), it[1])      # g811: not inside a cone
				else:
					var ws := _wall_spot(p, fy, 2.0 if kind == "awning" else 1.2)
					if ws.is_empty() or _near_sign(ws.pos, fy): continue
					p = ws.pos
					match kind:
						"awning": _make_awning(p, ws.n)
						"chime": _make_chime(p, ws.n, it[1])
						"bunting": _make_bunting(p, ws.n)
					if ws.gate:   # vfix495: a gate's field sinks when it opens. Built first and then dropped, so the random draws (and every other piece) stay the same
						(items.pop_back().h as Node).queue_free(); stats[kind] -= 1; stats.placed -= 1
				here.append(p); ok = true; stats.placed += 1; break
			if not ok: stats.skipped += 1

func _pot_spot(p: Vector3, want_y: float) -> float:
	var y := _floor(p, want_y)
	return y if y != INF and _free_box(Vector3(p.x, y + 0.4, p.z), Vector3(0.9, 0.7, 0.9)) else INF

# ---------------------------------------------------------------- the things
func _holder(pos: Vector3, n: Vector3) -> Node3D:
	var h := Node3D.new(); h.position = pos
	h.rotation.y = atan2(n.x, n.z)       # local +Z points out of the wall, +X runs along it
	add_child(h)
	return h

func _make_awning(w: Vector3, n: Vector3) -> void:
	var h := _holder(w + Vector3(0, 2.55, 0), n)
	var piv := Node3D.new(); h.add_child(piv)
	var pal := rng.randi() % 3
	var mat := _stripe("aw%d" % pal, [Color(0.86, 0.3, 0.26), Color(0.2, 0.62, 0.64), Color(0.95, 0.74, 0.25)][pal], Color(0.96, 0.92, 0.8))
	_mi(piv, _box(Vector3(2.4, 0.05, 1.8)), mat, Vector3(0, 0, 0.9))
	_mi(piv, _box(Vector3(2.4, 0.16, 0.05)), mat, Vector3(0, -0.07, 1.8))
	piv.rotation.x = 0.32
	_reg({ kind = "awning", h = h, piv = piv, base = 0.32, a = 0.0, v = 0.0, roll = 0.0, rv = 0.0, home = w + n * 1.0 + Vector3(0, 2.3, 0), cd = 0.0, floor_y = w.y })
	stats.awning += 1

func _make_chime(w: Vector3, n: Vector3, sub: String) -> void:
	var h := _holder(w + Vector3(0, 2.6, 0), n)
	_mi(h, _box(Vector3(0.05, 0.05, 0.62)), _mt("iron", Color(0.28, 0.27, 0.3), 0.6), Vector3(0, 0, 0.3), 45.0)
	var piv := Node3D.new(); piv.position = Vector3(0, -0.02, 0.6); h.add_child(piv)
	if sub == "bell":
		_mi(piv, _cyl("bellm", 0.05, 0.17, 0.24, 10), _mt("brass", Color(0.9, 0.7, 0.25), 0.35, 0.25), Vector3(0, -0.2, 0), 45.0)
		_mi(piv, _m("clap", func(): var s := SphereMesh.new(); s.radius = 0.04; s.height = 0.08; s.radial_segments = 6; s.rings = 3; return K524.ball(s)),
			_mt("brass", Color(0.9, 0.7, 0.25)), Vector3(0, -0.34, 0), 45.0)
	else:
		_mi(piv, _cyl("chdisc", 0.16, 0.16, 0.03, 10), _mt("wood", Color(0.55, 0.36, 0.2)), Vector3(0, -0.1, 0), 45.0)
		for i in 4:
			var a := i * PI * 0.5 + 0.4
			var ln := 0.34 + 0.07 * (i % 3)
			_mi(piv, _cyl("tube%d" % i, 0.016, 0.016, ln, 5), _mt("tube", Color(0.78, 0.86, 0.9), 0.3, 0.2), Vector3(cos(a) * 0.1, -0.12 - ln * 0.5, sin(a) * 0.1), 45.0)
	_reg({ kind = "chime", sub = sub, h = h, piv = piv, W = Vector2.ZERO, D = Vector2.ZERO, home = w + Vector3(0, 2.2, 0) + n * 0.6, cd = 0.0, floor_y = w.y })
	stats.chime += 1

func _make_bunting(w: Vector3, n: Vector3) -> void:
	var h := _holder(w + n * 0.1 + Vector3(0, 2.75, 0), n)
	var span := 1.7
	var piv := Node3D.new(); h.add_child(piv)
	var flags: Array = []
	var pal: Array = [Color(0.9, 0.3, 0.25), Color(0.98, 0.78, 0.25), Color(0.25, 0.65, 0.7), Color(0.95, 0.9, 0.78)]
	for i in 7:
		var t := float(i) / 6.0
		var x := lerpf(-span, span, t); var y := -0.34 * sin(t * PI)
		var fl := Node3D.new(); fl.position = Vector3(x, y, 0); piv.add_child(fl)
		var mi := _mi(fl, _m("flag", func(): var p := PrismMesh.new(); p.size = Vector3(0.26, 0.3, 0.02); return p), _mt("bf%d" % (i % 4), pal[i % 4], 0.9), Vector3(0, -0.15, 0), 45.0)
		mi.rotation.z = PI
		flags.append(fl)
		if i < 6:
			var t2 := float(i + 1) / 6.0
			var x2 := lerpf(-span, span, t2); var y2 := -0.34 * sin(t2 * PI)
			var seg := _mi(piv, _box(Vector3(1.0, 0.015, 0.015)), _mt("string", Color(0.25, 0.2, 0.15)), Vector3((x + x2) * 0.5, (y + y2) * 0.5, 0), 45.0)
			seg.scale.x = Vector2(x2 - x, y2 - y).length()
			seg.rotation.z = atan2(y2 - y, x2 - x)
	_reg({ kind = "bunting", h = h, piv = piv, flags = flags, W = 0.0, D = 0.0, home = w + n * 0.1 + Vector3(0, 2.5, 0), cd = 0.0, floor_y = w.y })
	stats.bunting += 1

func _make_pot(p: Vector3, sub: String) -> void:
	var n := Node3D.new(); n.position = p; n.rotation.y = rng.randf() * TAU; add_child(n)
	var col := Color(0.5, 0.3, 0.2)
	match sub:
		"pot":
			_mi(n, K524.pot() if K524.ON else _cyl("pot", 0.2, 0.13, 0.3), _mt("terra", Color(0.78, 0.4, 0.26)), Vector3(0, 0.15, 0), 60.0)
			_mi(n, _m("bush", func(): var s := SphereMesh.new(); s.radius = 0.2; s.height = 0.3; s.radial_segments = 8; s.rings = 4; return K524.ball(s)),
				_mt("leafg", Color(0.35, 0.7, 0.3)), Vector3(0, 0.38, 0), 60.0)
			col = Color(0.78, 0.4, 0.26)
		"pumpkin":
			var pm := _mi(n, K524.pumpkin() if K524.ON else _m("pump", func(): var s := SphereMesh.new(); s.radius = 0.24; s.height = 0.38; s.radial_segments = 10; s.rings = 5; return s),
				_mt("pump", Color(0.95, 0.52, 0.12)), Vector3(0, 0.19, 0), 60.0)
			pm.scale = Vector3(1, 0.9, 1)
			_mi(n, _box(Vector3(0.05, 0.1, 0.05)), _mt("stem", Color(0.3, 0.5, 0.2)), Vector3(0, 0.4, 0), 60.0)
			col = Color(0.95, 0.52, 0.12)
		_:
			_mi(n, K524.bottle73() if K524.ON else _cyl("bot", 0.035, 0.07, 0.32), _mt("glassg", Color(0.3, 0.7, 0.45), 0.2, 0.15), Vector3(0, 0.16, 0), 60.0)
			col = Color(0.4, 0.8, 0.55)
	Look501.dress_pot(n, sub)
	_reg({ kind = "pot", sub = sub, node = n, home = p + Vector3(0, 0.2, 0), col = col, state = 0, t = 0.0, cd = 0.0, floor_y = p.y })
	stats.pot += 1

func _reg(it: Dictionary) -> void:
	items.append(it)
	F1036.watch(self, it)

# ---------------------------------------------------------------- per-frame
func _process(dt: float) -> void:
	if items.is_empty() or _off: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	if _left1036 > 0:
		_left1036 -= 1
		if _left1036 == 0 and F1036.tidy(self): _left1036 = F1036.AGAIN
	_t += dt
	var pp: Vector3 = pl.global_position
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.3
		near.clear()
		var r2 := NEAR_R * NEAR_R
		for it in items:
			var h: Vector3 = it.home
			var dx := h.x - pp.x; var dz := h.z - pp.z
			if dx * dx + dz * dz < r2 and absf(h.y - pp.y) < 14.0: near.append(it)
		if puddles.is_empty() and _t > 1.0 and stats.ready: _find_puddles()
	if not near.is_empty() or not active.is_empty():
		_track(pl, pp, dt)
		_bolts(dt)
	var n370: int = clampi(ceili(dt / 0.03), 1, 8) if preload("res://scripts/level/climbcam370/climbcam370.gd").ON else 1   # climbcam370: springs in steps (a long frame blew them up to NaN)
	for _k in n370: _step(dt / n370, pp)
	_footsteps(pl, pp, dt)
	_last_pos = pp

func _find_puddles() -> void:
	for nm in ["React44", "React71"]:
		var r = get_parent().get_node_or_null(nm)
		if r == null: continue
		for it in r.items:
			if it.kind == "puddle": puddles.append(it)

func _wake(it: Dictionary) -> void:
	if not active.has(it): active.append(it)

func _track(pl, pp: Vector3, dt: float) -> void:
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var grounded: bool = pl.grounded
	var dashing: bool = pl.dash_t > 0.0 or pl.sliding or pl.since_dash < 0.12
	if grounded and not _prev_grounded and _prev_vy < -6.0:
		_shock(pp, clampf(-_prev_vy / 22.0, 0.3, 1.0))
	if not grounded: _prev_vy = vel.y
	_prev_grounded = grounded
	for it in near:
		if it.cd > 0.0: it.cd -= dt
	if hs < 3.0 and grounded: return
	var fwd := Vector3(vel.x, 0, vel.z).normalized() if hs > 0.5 else Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
	var power := clampf(hs / 14.0, 0.35, 1.2) * (1.2 if dashing else 1.0)
	var body := pp + Vector3(0, 0.9, 0)
	for it in near:
		if it.has("h") and not is_instance_valid(it.h): continue   # test292: a prop freed while still listed (batched / swapped scenery)
		match it.kind:
			"awning":
				if it.cd > 0.0: continue
				var lp: Vector3 = (it.h as Node3D).global_transform.affine_inverse() * body
				if absf(lp.x) < 1.35 and lp.z > -0.1 and lp.z < 2.1 and pp.y - it.floor_y > -0.4 and pp.y - it.floor_y < 3.4:
					_awning_kick(it, power * (1.0 if grounded else 1.4), 1.0 if lp.x > 0.0 else -1.0)
			"chime", "bunting":
				if it.cd > 0.0: continue
				var h: Vector3 = it.home
				var dx := h.x - body.x; var dz := h.z - body.z
				var reach := 1.5 if it.kind == "chime" else 2.0
				if dx * dx + dz * dz < reach * reach and absf(h.y - body.y) < 1.9 and (hs > 4.5 or not grounded):
					_ring(it, fwd, power)
			"pot":
				if it.state != 0: continue
				var h: Vector3 = (it.node as Node3D).global_position
				var dx := h.x - pp.x; var dz := h.z - pp.z
				if dx * dx + dz * dz < 0.85 * 0.85 and absf(h.y - pp.y) < 1.4 and ((dashing and hs > 5.0) or hs > 9.0):
					_pop(it, fwd)

func _shock(pos: Vector3, imp: float) -> void:
	var R := 3.0 + 5.0 * imp
	for it in near:
		var h: Vector3 = it.home
		var dx := h.x - pos.x; var dz := h.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 > R * R or absf(h.y - pos.y) > 4.5: continue
		var fall := 1.0 - sqrt(d2) / R
		match it.kind:
			"awning": _awning_kick(it, imp * (0.5 + fall), 1.0, true)
			"chime", "bunting": _ring(it, Vector3(dx, 0, dz).normalized(), imp * (0.4 + fall), true)
			"pot":
				if it.state == 0 and fall > 0.55 and imp > 0.6 and absf(h.y - pos.y) < 1.2: _pop(it, Vector3(dx, 0, dz).normalized())

func _awning_kick(it: Dictionary, power: float, side: float, quiet := false) -> void:
	if it.cd > 0.0: return
	it.cd = 0.45
	it.v += 4.5 * power; it.rv += side * 1.6 * power
	_wake(it)
	stats.dips += 1
	if power > 0.4 and not quiet:
		AE.play3("mk_awning_boing_%d" % (rng.randi() % 3 + 1), it.home, -13.0 + 5.0 * minf(power, 1.2), 1.25, 0.12, 0.25)

func _ring(it: Dictionary, dir: Vector3, power: float, quiet := false) -> void:
	if it.cd > 0.0: return
	it.cd = 0.3
	stats.rings += 1
	if it.kind == "chime":
		it.W += Vector2(dir.x, dir.z) * power * 3.4 + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
		if not quiet:
			if it.sub == "bell": AE.play3("os_bell", it.home, -12.0, 1.3, 0.1, 0.3)
			else:
				AE.play3("os_chime", it.home, -11.0, 1.15 + rng.randf() * 0.4, 0.05, 0.2)
				AE.play3("mk_lantern_clink", it.home, -15.0, 1.5, 0.1, 0.2)
	else:
		it.W += power * 4.0 * (1.0 if rng.randf() < 0.5 else -1.0)
		if not quiet: AE.play3("os_flagsnap", it.home, -17.0, 1.2, 0.1, 0.4)
	_wake(it)

func _pop(it: Dictionary, dir: Vector3) -> void:
	if preload("res://scripts/level/break394/break394.gd").pop(self, it, dir): return     # break394: per-material break, no smoke in fights
	it.state = 1; it.t = 0.0; it.cd = 0.5
	var n: Node3D = it.node
	n.visible = false
	stats.pops += 1
	var p: Vector3 = n.global_position + Vector3(0, 0.25, 0)
	FX.puff(p, (it.col as Color).lerp(Color(0.9, 0.88, 0.8), 0.6))
	_burst("shard", p, dir, it.col)
	match it.sub:
		"bottle":
			AE.play3("hr_panel_pop_%d" % (rng.randi() % 3 + 1), p, -10.0, 1.6, 0.1, 0.1)
			AE.play3("mk_lantern_clink", p, -9.0, 1.7, 0.1, 0.1)
		"pumpkin":
			AE.play3("s50_crate_thud", p, -10.0, 0.7, 0.1, 0.1)
			AE.play3("patch_bubble_pop_1", p, -9.0, 0.8, 0.1, 0.1)
		_:
			AE.play3("crate_break", p, -13.0, 1.5, 0.1, 0.1)
			AE.play3("debris", p, -14.0, 1.3, 0.1, 0.1)
	_wake(it)

func _bolts(dt: float) -> void:
	var cb = Game.combat
	if cb == null or not is_instance_valid(cb): return
	_pts_ok = false
	var seen := {}
	for b in cb.bolts:
		var nd = b.node
		if not is_instance_valid(nd): continue
		var bp: Vector3 = nd.global_position
		var id: int = nd.get_instance_id()
		seen[id] = true
		var prev: Array = _bolt_prev.get(id, [bp - (b.vel as Vector3) * dt, b.vel])
		_bolt_seg(prev[0], bp, b.vel)
		_bolt_prev[id] = [bp, b.vel]
	for id in _bolt_prev.keys():
		if seen.has(id): continue
		var pr: Array = _bolt_prev[id]
		_bolt_seg(pr[0], pr[0] + (pr[1] as Vector3) * 0.03, pr[1])
		_bolt_prev.erase(id)

func _bolt_seg(a: Vector3, b: Vector3, vel: Vector3) -> void:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001: return
	var dir := Vector3(vel.x, 0, vel.z).normalized()
	if P499.ON:       # perf499: only what lies by this bolt's path
		if not _pts_ok or _pts.size() != near.size(): _read_pts()
		var box := AABB(a, Vector3.ZERO).expand(b).grow(1.6)      # (the widest reach is 1.5 m)
		if P499.CHECK: _check_seg(a, ab, l2, box)
		for i in _pts.size():
			if i < near.size() and box.has_point(_pts[i]) and _bolt_one(near[i], a, ab, l2, dir): _read_pts()
		return
	for it in near: _bolt_one(it, a, ab, l2, dir)

var _pts := PackedVector3Array()       # where a bolt would hit near[i] this frame (perf499)
var _pts_ok := false
func _read_pts() -> void:
	_pts.resize(near.size()); _pts_ok = true
	for i in near.size(): _pts[i] = _bolt_at(near[i])

func _bolt_at(it: Dictionary) -> Vector3:
	match it.kind:
		"awning": return (it.h as Node3D).global_transform * Vector3(0, -0.3, 0.9) if is_instance_valid(it.h) else it.home
		"pot": return (it.node as Node3D).global_position + Vector3(0, 0.25, 0) if it.state == 0 else it.home
	return it.home

## (--perf499-check) everything the old loop would hit lies in the box
func _check_seg(a: Vector3, ab: Vector3, l2: float, box: AABB) -> void:
	for i in near.size():
		var it: Dictionary = near[i]
		if (it.kind == "awning" and not is_instance_valid(it.h)) or (it.kind == "pot" and it.state != 0): continue
		var c := _bolt_at(it); var r: float = { "awning": 1.3, "pot": 0.5, "bunting": 1.5 }.get(it.kind, 0.8)
		var was := (a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0)).distance_squared_to(c) <= r * r
		P499.check("react73 bolts", c == _pts[i] and (not was or box.has_point(_pts[i])))
		if was: P499.check("react73 bolt hits", box.has_point(_pts[i]))

func _bolt_one(it: Dictionary, a: Vector3, ab: Vector3, l2: float, dir: Vector3) -> bool:
	var c: Vector3 = it.home
	var r := 0.8
	match it.kind:
		"awning":
			if not is_instance_valid(it.h): return false   # snag320 review: the docks awning handle can be freed under a bolt
			c = (it.h as Node3D).global_transform * Vector3(0, -0.3, 0.9); r = 1.3
		"pot":
			if it.state != 0: return false
			c = (it.node as Node3D).global_position + Vector3(0, 0.25, 0); r = 0.5
		"bunting": r = 1.5
	var k := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	if (a + ab * k).distance_squared_to(c) > r * r: return false
	match it.kind:
		"awning": _awning_kick(it, 0.9, 1.0 if rng.randf() < 0.5 else -1.0)
		"pot": _pop(it, dir)
		_: _ring(it, dir, 0.9)
	return true

# ---------------------------------------------------------------- springs and respawns
func _step(dt: float, pp: Vector3) -> void:
	var i := active.size() - 1
	while i >= 0:
		var it: Dictionary = active[i]
		var done := false
		if it.has("piv") and not is_instance_valid(it.piv): active.remove_at(i); i -= 1; continue     # way495: an awning another layer freed mid-swing (an error every frame)
		match it.kind:
			"awning":
				it.v += (-70.0 * it.a - 5.0 * it.v) * dt
				it.a += it.v * dt
				it.rv += (-60.0 * it.roll - 4.0 * it.rv) * dt
				it.roll += it.rv * dt
				(it.piv as Node3D).rotation = Vector3(it.base + clampf(it.a, -0.45, 0.45), 0, clampf(it.roll, -0.2, 0.2))
				done = absf(it.a) < 0.004 and absf(it.v) < 0.03 and absf(it.roll) < 0.004 and absf(it.rv) < 0.03
				if done: (it.piv as Node3D).rotation = Vector3(it.base, 0, 0); it.a = 0.0; it.v = 0.0; it.roll = 0.0; it.rv = 0.0
			"chime":
				it.W += (-it.D * 22.0 - it.W * 1.4) * dt
				it.D += it.W * dt
				(it.piv as Node3D).rotation = Vector3(clampf(it.D.y, -0.7, 0.7), 0, clampf(-it.D.x, -0.7, 0.7))
				done = it.D.length() < 0.01 and it.W.length() < 0.05
				if done: (it.piv as Node3D).rotation = Vector3.ZERO; it.D = Vector2.ZERO; it.W = Vector2.ZERO
			"bunting":
				it.W += (-26.0 * it.D - 1.6 * it.W) * dt
				it.D += it.W * dt
				var fl: Array = it.flags
				for k in fl.size():
					(fl[k] as Node3D).rotation.z = clampf(it.D * sin(_t * 9.0 + k * 1.3), -0.8, 0.8)
				done = absf(it.D) < 0.01 and absf(it.W) < 0.05
				if done:
					for k in fl.size(): (fl[k] as Node3D).rotation.z = 0.0
					it.D = 0.0; it.W = 0.0
			"pot":
				done = _step_pot(it, dt, pp)
		if done: active.remove_at(i)
		i -= 1

func _step_pot(it: Dictionary, dt: float, pp: Vector3) -> bool:
	var n: Node3D = it.node
	it.t += dt
	if it.state == 1:
		var h: Vector3 = it.home
		var far := Vector2(h.x - pp.x, h.z - pp.z).length()
		if it.t > respawn_after and (far > 12.0 or it.t > respawn_after * 3.0) and not (it.t < respawn_after * 4.0 and R274.seen(h)):     # rest274
			it.state = 2; it.t = 0.0
			n.visible = true; n.scale = Vector3.ONE * 0.05
			stats.respawns += 1
		return false
	if it.state == 2:
		var s := clampf(it.t / 0.35, 0.0, 1.0)
		n.scale = Vector3.ONE * (0.05 + 0.95 * s + 0.25 * sin(s * PI))
		if s >= 1.0:
			it.state = 0; n.scale = Vector3.ONE
			return true
		return false
	return true

# ---------------------------------------------------------------- footsteps
func _in_zones(zs: Array, p: Vector3) -> bool:
	for z in zs:
		if z is Rect2:
			if (z as Rect2).has_point(Vector2(p.x, p.z)): return true
		else:
			var v: Vector3 = z
			if Vector2(p.x - v.x, p.z - v.y).length() < v.z: return true
	return false

func _footsteps(pl, pp: Vector3, dt: float) -> void:
	_tick_rings(dt)
	if _last_pos == Vector3.INF: return
	if not pl.grounded: _stride = 0.0; return
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	if hs < 2.0: return
	_stride += Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length()
	if _stride < (1.9 if hs > 7.0 else 1.2): return
	_stride = 0.0
	var fwd := Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()
	var foot := pp - fwd * 0.3
	for pd in puddles:
		var h: Vector3 = pd.home
		if absf(h.y - pp.y) > 0.8: continue
		var dx := h.x - foot.x; var dz := h.z - foot.z
		var r: float = pd.rad + 0.3
		if dx * dx + dz * dz < r * r and (pd.node as Node3D).visible:
			_ripple(Vector3(foot.x, h.y + 0.03, foot.z), 0.6 + 0.5 * minf(hs / 12.0, 1.0), pd.sub == "water")
			return
	if hs > 5.5 and _in_zones(dust_zones, pp):
		stats.dust += 1
		if not _phone or stats.dust % 2 == 0:
			FX.dust(foot, 2 if _phone else 4, 0.45, -fwd + Vector3.UP, 55.0)
	elif hs > 3.5 and pp.y > 6.0 and _in_zones(leaf_zones, pp):
		stats.leaf += 1
		if not _phone or stats.leaf % 2 == 0:
			_burst("leaf", foot + Vector3(0, 0.1, 0), -fwd, Color.WHITE)
			if rng.randf() < 0.5: AE.play3("os_leaves", foot, -22.0, 1.3, 0.15, 0.3)

func _burst(kind: String, pos: Vector3, dir: Vector3, col: Color) -> void:
	var p: CPUParticles3D = null
	for q in _burst_pool:
		if not q.visible: p = q; break
	if p == null:
		if _burst_pool.size() >= (4 if _phone else 8): return
		p = CPUParticles3D.new(); p.one_shot = true; p.local_coords = false; p.explosiveness = 0.9
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p); _burst_pool.append(p)
	var leaf := kind == "leaf"
	p.mesh = _m("leafq" if leaf else "shard", func(): var b := BoxMesh.new(); b.size = Vector3(0.13, 0.015, 0.09) if leaf else Vector3(0.07, 0.07, 0.07); return b)
	var key := "leafmat" if leaf else "shardmat"
	var m: StandardMaterial3D = _mat.get(key)
	if m == null:
		m = StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
		_mat[key] = m
	p.material_override = m
	var g := Gradient.new()
	if leaf:
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.4, 0.75, 0.3), Color(0.85, 0.7, 0.25), Color(0.7, 0.4, 0.2)])
	else:
		g.offsets = PackedFloat32Array([0.0, 1.0]); g.colors = PackedColorArray([col, col.lightened(0.3)])
	p.color_initial_ramp = g
	p.amount = (4 if _phone else 6) if leaf else (5 if _phone else 9)
	p.lifetime = 0.9 if leaf else 0.7
	p.direction = (dir + Vector3.UP * (1.6 if leaf else 1.0)).normalized()
	p.spread = 50.0 if leaf else 70.0
	p.initial_velocity_min = 1.2 if leaf else 2.0; p.initial_velocity_max = 2.6 if leaf else 4.5
	p.gravity = Vector3(0, -3.0 if leaf else -14.0, 0)
	p.angle_min = 0.0; p.angle_max = 360.0
	p.damping_min = 1.0 if leaf else 0.0; p.damping_max = 2.0 if leaf else 0.5
	p.visible = true
	p.global_position = pos
	p.restart(); p.emitting = true
	var wp: WeakRef = weakref(p)     # fix165: weak, a lambda capturing a freed node errors when it is called
	get_tree().create_timer(p.lifetime + 0.15, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): var q = wp.get_ref(); if q != null: q.emitting = false; q.visible = false)

const G654 := preload("res://scripts/level/g654/g654.gd")
func _ripple(pos: Vector3, size: float, water: bool) -> void:
	stats.ripple += 1
	if water: preload("res://scripts/level/i658/i658.gd").puddle(pos, size)      # (oil doesn't splash)
	if G654.ring(pos, size):      # the puddle draws it itself, inside its own edge
		AE.play3("s50_splash", pos, -19.0, 1.2 if water else 0.9, 0.1, 0.15); return
	var mi: MeshInstance3D = null
	for q in _ring_pool: if not q.visible: mi = q; break
	if mi == null:
		if _ring_pool.size() >= (3 if _phone else 6): return
		mi = MeshInstance3D.new()
		mi.mesh = _m("ripple", func(): var t := TorusMesh.new(); t.inner_radius = 0.9; t.outer_radius = 1.0; t.rings = 20; t.ring_segments = 3; return t)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi); _ring_pool.append(mi)
	var key := "rip_w" if water else "rip_o"
	var m: StandardMaterial3D = _mat.get(key)
	if m == null:
		m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.8, 0.95, 1.0, 0.7) if water else Color(0.7, 0.55, 0.9, 0.6)
		_mat[key] = m
	mi.material_override = m
	mi.visible = true; mi.global_position = pos; mi.scale = Vector3.ONE * 0.15; mi.transparency = 0.2
	_rings.append({ n = mi, t = 0.0, s = size })
	AE.play3("s50_splash", pos, -19.0, 1.2 if water else 0.9, 0.1, 0.15)

func _tick_rings(dt: float) -> void:
	var i := _rings.size() - 1
	while i >= 0:
		var r: Dictionary = _rings[i]
		r.t += dt
		var k: float = r.t / 0.7
		var mi: MeshInstance3D = r.n
		if k >= 1.0:
			mi.visible = false; _rings.remove_at(i)
		else:
			mi.scale = Vector3.ONE * lerpf(0.15, 0.9 * r.s, 1.0 - (1.0 - k) * (1.0 - k))
			mi.scale.y = 1.0
			mi.transparency = 0.2 + 0.8 * k
		i -= 1
