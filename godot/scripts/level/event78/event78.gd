extends Node3D
## event78 (2026-12-06): small optional world moments that answer what Vesk does (Spencer's priority 3). Seven
## little gags dotted over level 1; each uses only Vesk's existing moves (a shot, a wrench swing, a dash, a slam
## landing), never blocks a route (the targets have no solid collision, only the shot/wrench layer) and pays a
## tiny once-only tip in sprockets through the normal pickup fountain (saved as "skyharbor:event78:<id>").
##   fruit    Dock Plaza     shoot / wrench the pulley wheel: the cargo net drops, the crate bursts into fruit, kids cheer
##   valve    Dock Plaza     hit the jammed valve wheel: the dry standpipe fountain spurts (a full jet once the plaza
##                           is liberated, a sputter before)
##   bell     Cargo Docks    shoot / wrench the dock bell: it rings, a toy tug at the pier edge answers with its horn
##   lamps    Market Terrace hit the loose generator: it sputters and the street lamps along the path flicker on
##   lift     Junkyard       land a wrench slam (or a big drop) beside the jammed hoist: it clunks free and a worker
##                           rides it up, waving
##   kite     Roof Gardens   shoot / wrench the kite snagged on a lamp post: it frees itself and soars, a kid cheers
##   pinwheel Roof Gardens   dash past the pinwheel bed: the pinwheels spin up with a chime
## Everything is built once from shared primitive meshes and materials (no lights, no instance uniforms, no
## per-frame work unless Vesk is within 30 m of a moment). Phones get fewer water drops and fruit.
## `--no-event78` leaves it all out, `--event78-test` runs the headless check (event78_test.gd),
## `--event78-log` prints placement.

const Device := preload("res://scripts/device.gd")
const E509 := preload("res://scripts/level/event509/event509.gd")
const S83 := preload("res://scripts/level/snd83/snd83.gd")
const NEAR_R := 30.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-event78")

## placement specs: island, candidate spots as fractions of the island rect (first clear one wins), footprint radius
const SPECS := [
	{ id = "fruit", island = "plaza", c = [[0.1, 0.2], [0.9, 0.2], [0.12, 0.8], [0.88, 0.8], [0.3, 0.08]], fp = 2.2 },
	{ id = "valve", island = "plaza", c = [[0.9, 0.82], [0.1, 0.82], [0.88, 0.18], [0.3, 0.92], [0.1, 0.4]], fp = 1.8 },
	{ id = "bell", island = "pier_a", c = [[0.1, 0.12], [0.9, 0.12], [0.1, 0.88], [0.9, 0.88], [0.3, 0.06]], fp = 1.2 },
	{ id = "lamps", island = "terrace", c = [[0.1, 0.1], [0.9, 0.1], [0.1, 0.9], [0.9, 0.9], [0.3, 0.06]], fp = 1.5 },
	{ id = "lift", island = "junk_hull", c = [[0.15, 0.2], [0.85, 0.2], [0.15, 0.8], [0.85, 0.8], [0.3, 0.1]], fp = 2.6 },
	{ id = "kite", island = "gardens", c = [[0.15, 0.15], [0.85, 0.15], [0.15, 0.85], [0.85, 0.85]], fp = 1.2 },
	{ id = "pinwheel", island = "gardens", c = [[0.85, 0.85], [0.15, 0.85], [0.85, 0.15], [0.15, 0.15], [0.3, 0.9]], fp = 2.0 },
]

## the shot / wrench target: no solid collision (layer 4 only), in "targets" + "crate" like the hazards so aim
## assist and homing ignore it
class Hit extends StaticBody3D:
	var sys: Node
	var mid := ""
	var dead := false
	func center() -> Vector3:
		return global_position
	func damage(_a: float, p: Vector3, d: Vector3) -> bool:
		if dead: return false
		sys.trigger(mid, p, d)
		return true

var stats := { placed = 0, skipped = 0, ready = false }
var M := {}                  # id -> moment: { id, pos, root, hit, state..., fired }
var plan: Array = []
var spots_used: Array = []
var near: Array = []
var _near_t := 0.0
var _frames := 0
var _phone := false
var _mats := {}
var _meshes := {}
var _log := OS.get_cmdline_user_args().has("--event78-log")
var _prev_slam := 0
var _prev_grounded := true
var _prev_vy := 0.0
var rng := RandomNumberGenerator.new()
var spin_set: Array = []     # pinwheel rotors turning right now

func _ready() -> void:
	name = "Event78"
	rng.seed = 7878
	_phone = Device.phone()
	plan = SPECS.duplicate()

# ---------------------------------------------------------------- shared bits
func mat(c: Color, emit := 0.0, rough := 0.7) -> StandardMaterial3D:
	var k := "%s_%s" % [c.to_html(), emit]
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	_mats[k] = m
	return m

func _mesh(kind: String, a := 1.0, b := 1.0, c := 1.0) -> Mesh:
	var k := "%s_%s_%s_%s" % [kind, a, b, c]
	if _meshes.has(k): return _meshes[k]
	var m: Mesh
	match kind:
		"box": var bm := BoxMesh.new(); bm.size = Vector3(a, b, c); m = bm
		"cyl": var cm := CylinderMesh.new(); cm.top_radius = a; cm.bottom_radius = a; cm.height = b; cm.radial_segments = 10; cm.rings = 1; m = cm
		"cone": var cn := CylinderMesh.new(); cn.top_radius = a * 0.3; cn.bottom_radius = a; cn.height = b; cn.radial_segments = 10; cn.rings = 1; m = cn
		"sph": var sm := SphereMesh.new(); sm.radius = a; sm.height = a * 2.0; sm.radial_segments = 10; sm.rings = 6; m = sm
	_meshes[k] = m
	return m

func part(parent: Node3D, kind: String, dims: Array, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind, dims[0], dims[1] if dims.size() > 1 else 1.0, dims[2] if dims.size() > 2 else 1.0)
	mi.material_override = material
	mi.position = pos; mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func hit_body(parent: Node3D, mid: String, pos: Vector3, size: Vector3) -> Hit:
	var h := Hit.new(); h.sys = self; h.mid = mid
	h.collision_layer = 4; h.collision_mask = 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
	h.add_child(cs); h.position = pos
	parent.add_child(h)
	h.add_to_group("targets"); h.add_to_group("crate")
	return h

func snd(names: Array, pos: Vector3, db := -4.0, gap := 0.1) -> void:
	for n in names:
		if Snd.has_sound(n): Snd.at(n, pos, db, 0.06, gap); return

func floor_at(p: Vector3, want_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p + Vector3(0, -3.0, 0))
	q.collision_mask = 1
	var ss := get_world_3d().direct_space_state
	var h := ss.intersect_ray(q)
	var skip: Array[RID] = []
	while not h.is_empty() and not (h.collider is StaticBody3D) and skip.size() < 6:   # walkers and bots are not floor
		skip.append(h.rid); q.exclude = skip; h = ss.intersect_ray(q)
	if h.is_empty() or absf(h.position.y - want_y) > 0.4 or h.normal.y < 0.9: return INF
	return h.position.y

func spot_ok(p: Vector3, fp: float, want_y: float, relaxed := false) -> bool:
	if preload("res://scripts/level/trim530/vault574.gd").sealed(p): return false      # inside the locked bank vault nobody can play it
	if relaxed:
		# last-resort pass (a moving platform or a late prop may sit on every clean spot at this instant): flat floor
		# under the footprint is enough, the moment itself has no solid collision
		for o in [Vector3(fp, 0, fp), Vector3(-fp, 0, fp), Vector3(fp, 0, -fp), Vector3(-fp, 0, -fp)]:
			if absf(floor_at(p + o, want_y) - p.y) > 0.25: return false
		for u in spots_used:
			if (u as Vector3).distance_to(p) < 4.0: return false
		return true
	for o in [Vector3(fp, 0, fp), Vector3(-fp, 0, fp), Vector3(fp, 0, -fp), Vector3(-fp, 0, -fp)]:
		if absf(floor_at(p + o, want_y) - p.y) > 0.25: return false
	var sh := BoxShape3D.new(); sh.size = Vector3(fp * 1.4, 1.6, fp * 1.4)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.3, 0))
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		if r.collider is StaticBody3D: return false
	for u in spots_used:
		if (u as Vector3).distance_to(p) < 7.0: return false
	return true

# ---------------------------------------------------------------- placement (one moment per physics frame)
func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 4 or plan.is_empty() or (_frames > 30 and _frames % 10 != 0): return
	_place(plan.pop_front())
	if plan.is_empty():
		stats.ready = true
		if _log: print("[event78] placed %d, skipped %d" % [stats.placed, stats.skipped])

func _place(sp: Dictionary) -> void:
	var L = get_parent()
	if not L.islands.has(sp.island): stats.skipped += 1; return
	var r: Rect2 = L.islands[sp.island]
	if _log: print("[event78] island ", sp.island, " ", r, " y=", L.heights.get(sp.island))
	var y: float = L.heights.get(sp.island, 0.0)
	var ctr := Vector3(r.get_center().x, y, r.get_center().y)
	var cands: Array = (sp.c as Array).duplicate()
	for gx in [0.08, 0.25, 0.75, 0.92]:
		for gz in [0.08, 0.25, 0.5, 0.75, 0.92]: cands.append([gx, gz])
	for c in cands:
		var p := Vector3(r.position.x + r.size.x * c[0], y, r.position.y + r.size.y * c[1])
		var fy := floor_at(p, y)
		if fy == INF:
			if _log and sp.get("tries", 0) == 12: print("[event78] ", sp.id, " no floor at ", p)
			continue
		p.y = fy
		if not spot_ok(p, sp.fp, y, sp.get("tries", 0) >= 4):
			if _log and sp.get("tries", 0) == 12: print("[event78] ", sp.id, " blocked at ", p)
			continue
		var to := ctr - p
		var yaw := atan2(to.x, to.z)
		var root := Node3D.new(); root.name = "E78_" + sp.id
		add_child(root); root.global_position = p; root.rotation.y = yaw
		var m := { id = sp.id, pos = p, root = root, yaw = yaw, fired = false, cd = 0.0, island = sp.island }
		M[sp.id] = m
		call("_build_" + sp.id, m)
		E509.refit(m)      # event509: proper shapes on those nodes (PC)
		spots_used.append(p); stats.placed += 1
		if _log: print("[event78] %s at %s" % [sp.id, p])
		return
	var tries: int = sp.get("tries", 0)
	if tries < 12:
		var again: Dictionary = sp.duplicate(); again.tries = tries + 1
		plan.append(again)    # the floor under it may not have been ready yet: try again a bit later
		return
	stats.skipped += 1
	if _log: print("[event78] no spot for ", sp.id, " rect ", r, " y ", y)

# ---------------------------------------------------------------- builders (local space: +z faces the island centre)
func _build_fruit(m: Dictionary) -> void:
	var R: Node3D = m.root
	var wood := mat(Color(0.55, 0.38, 0.22)); var steel := mat(Color(0.5, 0.56, 0.62), 0.0, 0.4)
	part(R, "cyl", [0.14, 4.8], Vector3(0, 2.4, 0), steel)
	part(R, "box", [0.14, 0.14, 2.0], Vector3(0, 4.7, 0.9), steel)                 # the derrick arm, out over the floor
	var wheel := part(R, "cyl", [0.34, 0.12], Vector3(0, 4.45, 1.8), mat(Color(0.95, 0.7, 0.2)), Vector3(0, 0, PI / 2))
	m.wheel = wheel
	m.hit = hit_body(R, "fruit", Vector3(0, 4.45, 1.8), Vector3(0.9, 0.9, 0.9))
	var load_n := Node3D.new(); load_n.position = Vector3(0, 0, 1.8); R.add_child(load_n); m.load = load_n
	m.rope = part(load_n, "cyl", [0.025, 1.9], Vector3(0, 3.4, 0), mat(Color(0.75, 0.65, 0.45)))
	var crate := Node3D.new(); crate.position = Vector3(0, 2.2, 0); load_n.add_child(crate); m.crate = crate
	part(crate, "box", [0.95, 0.6, 0.95], Vector3(0, 0, 0), wood)
	part(crate, "box", [1.2, 0.5, 1.2], Vector3(0, -0.05, 0), mat(Color(0.8, 0.72, 0.5), 0.0, 0.95)).scale = Vector3(1, 0.7, 1)   # the net bundle
	for k in 3: part(crate, "sph", [0.2], Vector3(-0.25 + k * 0.25, 0.4, 0.0), mat([Color(0.95, 0.35, 0.25), Color(0.98, 0.78, 0.2), Color(0.55, 0.8, 0.3)][k]))

func _build_valve(m: Dictionary) -> void:
	var R: Node3D = m.root
	var stone := mat(Color(0.62, 0.66, 0.7)); var pipe := mat(Color(0.35, 0.5, 0.6), 0.0, 0.45)
	part(R, "cyl", [1.25, 0.35], Vector3(0, 0.18, 0), stone)                        # the basin, dry
	part(R, "cyl", [1.0, 0.06], Vector3(0, 0.37, 0), mat(Color(0.45, 0.5, 0.55)))
	var pool := part(R, "cyl", [0.95, 0.04], Vector3(0, 0.4, 0), mat(Color(0.5, 0.82, 0.98, 0.7), 0.5, 0.2)); pool.visible = false
	var tr := pool.material_override as StandardMaterial3D; tr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.pool = pool
	part(R, "cyl", [0.16, 1.6], Vector3(0, 1.0, 0), pipe)
	part(R, "sph", [0.22], Vector3(0, 1.85, 0), pipe)
	var wheel := Node3D.new(); wheel.position = Vector3(0, 1.1, 0.22); R.add_child(wheel); m.wheel = wheel
	part(wheel, "cyl", [0.3, 0.05], Vector3.ZERO, mat(Color(0.9, 0.25, 0.2)), Vector3(PI / 2, 0, 0))
	part(wheel, "box", [0.7, 0.06, 0.06], Vector3.ZERO, mat(Color(0.9, 0.25, 0.2)))
	m.hit = hit_body(R, "valve", Vector3(0, 1.1, 0.3), Vector3(0.9, 0.9, 0.7))
	var jet := CPUParticles3D.new()
	jet.position = Vector3(0, 1.95, 0); jet.amount = 12 if _phone else 26; jet.lifetime = 1.1; jet.emitting = false
	jet.direction = Vector3.UP; jet.spread = 14.0; jet.initial_velocity_min = 5.5; jet.initial_velocity_max = 7.0
	jet.gravity = Vector3(0, -13, 0); jet.local_coords = false
	jet.mesh = _mesh("sph", 0.07); jet.material_override = mat(Color(0.7, 0.9, 1.0, 0.85), 1.2, 0.2)
	R.add_child(jet); m.jet = jet

func _build_bell(m: Dictionary) -> void:
	var R: Node3D = m.root
	var post := mat(Color(0.4, 0.3, 0.25))
	part(R, "cyl", [0.12, 2.8], Vector3(0, 1.4, 0), post)
	part(R, "box", [0.12, 0.12, 1.1], Vector3(0, 2.75, 0.5), post)
	var sw := Node3D.new(); sw.position = Vector3(0, 2.7, 1.0); R.add_child(sw); m.swing = sw
	part(sw, "cone", [0.42, 0.6], Vector3(0, -0.45, 0), mat(Color(0.95, 0.75, 0.25), 0.0, 0.3))
	part(sw, "sph", [0.09], Vector3(0, -0.8, 0), mat(Color(0.5, 0.4, 0.2)))
	m.hit = hit_body(sw, "bell", Vector3(0, -0.5, 0), Vector3(0.9, 0.9, 0.9))
	# the toy tug waits below the pier edge, away from the island's centre
	var tug := Node3D.new(); tug.visible = false; R.add_child(tug); m.tug = tug
	tug.position = Vector3(0, -3.0, -16.0)   # re-placed in the open sky beside the pier when the bell rings (_tug_spot)
	part(tug, "box", [3.0, 0.9, 1.3], Vector3(0, 0, 0), mat(Color(0.8, 0.22, 0.2)))
	part(tug, "box", [3.1, 0.14, 1.4], Vector3(0, 0.3, 0), mat(Color(0.95, 0.9, 0.8)))
	part(tug, "box", [1.0, 0.8, 0.95], Vector3(-0.3, 0.85, 0), mat(Color(0.95, 0.92, 0.85)))
	part(tug, "cyl", [0.2, 0.9], Vector3(-0.3, 1.5, 0), mat(Color(0.2, 0.25, 0.3)))
	part(tug, "cyl", [0.22, 0.12], Vector3(-0.3, 1.9, 0), mat(Color(0.95, 0.75, 0.2)))
	# hover thruster: an emissive cone under the hull (no light), flickered while it flies
	var fl_m := mat(Color(1.0, 0.75, 0.3), 2.2, 0.5)
	m.flame = part(tug, "cone", [0.45, 0.9], Vector3(0.2, -0.85, 0), fl_m, Vector3(PI, 0, 0))
	part(tug, "cyl", [0.5, 0.18], Vector3(0.2, -0.5, 0), mat(Color(0.25, 0.28, 0.32)))

func _build_lamps(m: Dictionary) -> void:
	var R: Node3D = m.root
	var gen := Node3D.new(); R.add_child(gen); m.gen = gen
	part(gen, "box", [0.9, 0.8, 0.7], Vector3(0, 0.4, 0), mat(Color(0.95, 0.55, 0.15)))
	part(gen, "cyl", [0.1, 0.4], Vector3(0.25, 1.0, 0), mat(Color(0.3, 0.32, 0.35)))
	part(gen, "box", [0.5, 0.2, 0.74], Vector3(-0.1, 0.55, 0), mat(Color(0.25, 0.28, 0.32)))
	m.hit = hit_body(R, "lamps", Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 1.0))
	var L = get_parent()
	var r: Rect2 = L.islands[m.island]; var y: float = m.pos.y
	# a row of lamps along whichever way from the generator has the most floor
	var best := Vector3.ZERO; var bn := -1
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var n := 0
		for i in 5:
			var p: Vector3 = m.pos + d * (3.0 + 2.8 * i) + Vector3(0, 0, 0)
			if r.has_point(Vector2(p.x, p.z)) and floor_at(p, y) != INF: n += 1
		if n > bn: bn = n; best = d
	var off := mat(Color(0.28, 0.3, 0.34), 0.0, 0.3)
	m.lamps = []
	for i in 5:
		var p: Vector3 = m.pos + best * (3.0 + 2.8 * i)
		var fy := floor_at(p, y)
		if fy == INF: continue
		var lp := Node3D.new(); R.add_child(lp); lp.global_position = Vector3(p.x, fy, p.z)
		part(lp, "cyl", [0.07, 3.0], Vector3(0, 1.5, 0), mat(Color(0.2, 0.22, 0.26)))
		part(lp, "cyl", [0.2, 0.08], Vector3(0, 0.05, 0), mat(Color(0.2, 0.22, 0.26)))
		var head := part(lp, "sph", [0.26], Vector3(0, 3.1, 0), off)
		(m.lamps as Array).append(head)
	m.lit = 0

func _build_lift(m: Dictionary) -> void:
	var R: Node3D = m.root
	var rust := mat(Color(0.55, 0.36, 0.25), 0.0, 0.9); var yel := mat(Color(0.95, 0.75, 0.2))
	for s in [-1.2, 1.2]: part(R, "box", [0.22, 5.6, 0.22], Vector3(s, 2.8, 0), rust)
	part(R, "box", [2.9, 0.22, 0.3], Vector3(0, 5.6, 0), rust)
	for s in [-1.2, 1.2]: part(R, "box", [0.06, 5.3, 0.06], Vector3(s * 0.85, 2.8, 0.0), mat(Color(0.7, 0.7, 0.72), 0.0, 0.4))
	var car := Node3D.new(); car.position = Vector3(0, 1.4, 0); car.rotation.z = 0.14; R.add_child(car); m.car = car   # stuck, tilted, half up
	part(car, "box", [2.0, 0.16, 1.7], Vector3(0, 0, 0.3), yel)
	part(car, "box", [2.0, 0.5, 0.08], Vector3(0, 0.3, 1.1), mat(Color(0.8, 0.8, 0.82)))
	part(car, "box", [0.08, 0.5, 1.7], Vector3(-1.0, 0.3, 0.3), mat(Color(0.8, 0.8, 0.82)))
	part(car, "box", [0.08, 0.5, 1.7], Vector3(1.0, 0.3, 0.3), mat(Color(0.8, 0.8, 0.82)))
	var wk := Node3D.new(); wk.position = Vector3(0, 0.1, 0.3); wk.visible = false; car.add_child(wk); m.worker = wk
	part(wk, "cyl", [0.26, 0.7], Vector3(0, 0.45, 0), mat(Color(0.95, 0.5, 0.15)))
	part(wk, "sph", [0.24], Vector3(0, 1.05, 0), mat(Color(0.65, 0.5, 0.38)))
	part(wk, "cone", [0.3, 0.2], Vector3(0, 1.3, 0), mat(Color(0.98, 0.85, 0.2)))
	var arm := Node3D.new(); arm.position = Vector3(0.3, 0.75, 0); wk.add_child(arm); m.arm = arm
	part(arm, "box", [0.1, 0.5, 0.1], Vector3(0.0, 0.25, 0), mat(Color(0.95, 0.5, 0.15)))
	m.rest = 1.4; m.up = 4.4; m.state = 0; m.t = 0.0

func _build_kite(m: Dictionary) -> void:
	var R: Node3D = m.root
	var dark := mat(Color(0.25, 0.28, 0.32))
	part(R, "cyl", [0.08, 3.4], Vector3(0, 1.7, 0), dark)
	part(R, "box", [0.1, 0.1, 0.8], Vector3(0, 3.35, 0.35), dark)
	var kite := Node3D.new(); kite.position = Vector3(0, 3.05, 0.7); R.add_child(kite); m.kite = kite
	var k := Node3D.new(); k.rotation = Vector3(0.0, 0.0, PI / 4); kite.add_child(k)
	part(k, "box", [0.8, 0.8, 0.03], Vector3.ZERO, mat(Color(0.95, 0.3, 0.4), 0.0, 0.8))
	part(k, "box", [0.04, 0.88, 0.05], Vector3.ZERO, mat(Color(0.95, 0.9, 0.7)), Vector3(0, 0, PI / 4))
	var tail := Node3D.new(); tail.position = Vector3(0, -0.6, 0); kite.add_child(tail); m.tail = tail
	for i in 5:
		part(tail, "box", [0.18, 0.1, 0.03], Vector3(sin(i * 1.3) * 0.12, -0.2 - i * 0.28, 0), mat([Color(0.98, 0.78, 0.2), Color(0.3, 0.7, 0.95)][i % 2]))
	m.kite_rot = kite.rotation
	m.hit = hit_body(R, "kite", Vector3(0, 3.0, 0.7), Vector3(1.1, 1.1, 0.8))

func _build_pinwheel(m: Dictionary) -> void:
	var R: Node3D = m.root
	part(R, "box", [2.6, 0.35, 0.8], Vector3(0, 0.18, 0), mat(Color(0.5, 0.36, 0.25), 0.0, 0.95))
	part(R, "box", [2.4, 0.06, 0.6], Vector3(0, 0.36, 0), mat(Color(0.3, 0.2, 0.14), 0.0, 1.0))
	m.rotors = []
	var cols := [Color(0.95, 0.35, 0.35), Color(0.98, 0.8, 0.25), Color(0.35, 0.75, 0.95), Color(0.5, 0.85, 0.4), Color(0.9, 0.5, 0.85)]
	for i in 5:
		var x := -1.0 + i * 0.5
		part(R, "cyl", [0.02, 1.0 + (i % 2) * 0.25], Vector3(x, 0.9 + (i % 2) * 0.12, 0), mat(Color(0.85, 0.8, 0.7)))
		var rot := Node3D.new(); rot.position = Vector3(x, 1.45 + (i % 2) * 0.25, 0.04); R.add_child(rot)
		for b in 4:
			var bl := part(rot, "box", [0.2, 0.2, 0.015], Vector3(cos(b * PI / 2 + 0.78) * 0.14, sin(b * PI / 2 + 0.78) * 0.14, 0), mat(cols[(i + b) % 5] if b % 2 == 0 else Color(1, 1, 1), 0.0, 0.8), Vector3(0, 0, b * PI / 2))
		(m.rotors as Array).append({ n = rot, w = 0.0 })
	m.spin_t = 0.0

# ---------------------------------------------------------------- triggers
func trigger(id: String, p: Vector3, d: Vector3) -> void:
	var m: Dictionary = M.get(id, {})
	if m.is_empty() or m.cd > 0.0: return
	m.cd = 1.0
	FX.hit_sparks(p, d, Color(1.0, 0.85, 0.5), 8)
	call("_go_" + id, m)

func _tick_cd(dt: float) -> void:
	for id in M:
		var m: Dictionary = M[id]
		if m.cd > 0.0:
			m.cd -= dt
			if m.cd <= 0.0 and m.has("hit") and is_instance_valid(m.hit) and not m.get("spent", false): m.hit.dead = false

func _lock(m: Dictionary, secs: float) -> void:
	m.cd = secs
	if m.has("hit"): (m.hit as Hit).dead = true

func _go_fruit(m: Dictionary) -> void:
	if m.fired: return
	m.fired = true; m.spent = true; (m.hit as Hit).dead = true
	var R: Node3D = m.root
	snd(["a35_rope_creak", "docks_rope_creak"], R.global_position + Vector3(0, 4, 0), -6)
	var tw := create_tween()
	tw.tween_property(m.wheel, "rotation:x", TAU * 2.0, 0.5)
	tw.parallel().tween_property(m.load, "position:y", -2.15, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.15)
	tw.tween_callback(func(): _fruit_burst(m))

func _fruit_burst(m: Dictionary) -> void:
	var R: Node3D = m.root
	var cg: Vector3 = (m.crate as Node3D).global_position
	snd(S83.pre("s83_fruit_net", ["crate_break", "debris"]), cg, -3)
	FX.dust(Vector3(cg.x, m.pos.y + 0.1, cg.z), 8, 1.2)
	(m.rope as Node3D).visible = false
	var cols := [Color(0.95, 0.35, 0.25), Color(0.98, 0.78, 0.2), Color(0.55, 0.8, 0.3)]
	var n := 6 if _phone else 11
	for i in n:
		var f := part(self, "sph", [0.17], cg + Vector3(0, 0.3, 0), mat(cols[i % 3]))
		if E509.ON: f.mesh = E509.fruit_mesh()
		var a := TAU * float(i) / n + rng.randf_range(-0.3, 0.3)
		var dist := rng.randf_range(1.3, 3.3)
		var end := Vector3(cg.x + cos(a) * dist, m.pos.y + 0.17, cg.z + sin(a) * dist)
		var start := f.global_position
		var hgt := rng.randf_range(1.5, 2.8)
		var tw := create_tween()
		tw.tween_method(func(t: float): f.global_position = Vector3(lerpf(start.x, end.x, t), lerpf(start.y, end.y, t) + 4.0 * hgt * t * (1.0 - t), lerpf(start.z, end.z, t)), 0.0, 1.0, 0.7)
		tw.tween_method(func(t: float): f.global_position = Vector3(end.x + cos(a) * 0.35 * t, end.y + 4.0 * 0.3 * t * (1.0 - t), end.z + sin(a) * 0.35 * t), 0.0, 1.0, 0.25)
	cheer(cg, 16.0)
	pay("fruit", cg + Vector3(0, 1.2, 0), 2, "FRUIT FOR THE KIDS!")
	(m.crate as Node3D).rotation.z = 0.25

func _go_valve(m: Dictionary) -> void:
	var R: Node3D = m.root
	var L = get_parent()
	var lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	var full := true
	if lib and lib.has_method("is_liberated"): full = lib.is_liberated("plaza") or not (lib.get("on") == true)
	m.full = full
	var wtw := create_tween(); wtw.tween_property(m.wheel, "rotation:z", m.wheel.rotation.z + TAU, 0.6)
	snd(["impact_metal"], R.global_position + Vector3(0, 1, 0), -6)
	snd(["os_hiss"], R.global_position + Vector3(0, 1, 0), -8)
	_lock(m, 2.0)
	var jet: CPUParticles3D = m.jet
	jet.emitting = true
	jet.initial_velocity_max = 7.0 if full else 4.5; jet.initial_velocity_min = 5.5 if full else 3.0
	(m.pool as Node3D).visible = true
	m.fired = true
	snd(S83.pre("s83_valve_burst", ["fountain", "plaza_fountain"]), R.global_position + Vector3(0, 1.5, 0), -4, 1.0)
	cheer(R.global_position, 12.0)
	pay("valve", R.global_position + Vector3(0, 2.0, 0), 1, "THE FOUNTAIN'S BACK ON!" if full else "A SPLUTTER OF WATER!")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 10.0 if full else 4.0): return
	if is_instance_valid(jet): jet.emitting = false
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.2): return
	if is_instance_valid(m.pool): (m.pool as Node3D).visible = false

func _go_bell(m: Dictionary) -> void:
	var R: Node3D = m.root
	var sw: Node3D = m.swing
	var tw := create_tween()
	for a in [0.55, -0.42, 0.3, -0.18, 0.08, 0.0]: tw.tween_property(sw, "rotation:x", a, 0.18).set_trans(Tween.TRANS_SINE)
	var bp := sw.global_position - Vector3(0, 0.5, 0)
	snd(["os_bell"], bp, -2, 0.2)
	FX.sparks(bp, Color(1.0, 0.9, 0.5), 6, 3.0)
	_lock(m, 4.0)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.9): return
	if not is_instance_valid(R): return
	var tug: Node3D = m.tug
	var spot := _tug_spot(R)
	var up_p: Vector3 = spot
	var down_p: Vector3 = spot + _tug_from
	tug.global_position = down_p; tug.rotation = Vector3.ZERO; tug.visible = true
	var flame: Node3D = m.flame
	var rise := create_tween()
	rise.tween_property(tug, "global_position", up_p, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	snd(S83.pre("s83_tug_horn", ["docks_ship_horn", "os_horn"]), up_p, 0, 1.0)
	for i in 4:
		FX.puff(tug.global_position + Vector3(0.2, -1.0, 0), Color(0.95, 0.95, 1.0))
		flame.scale = Vector3(1.0, 0.7 + 0.5 * float(i % 2), 1.0)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return
		if not is_instance_valid(R): return
	FX.puff(tug.global_position + Vector3(-0.3, 1.9, 0), Color(0.95, 0.95, 1.0))
	var bob := create_tween().set_loops(3)
	bob.tween_property(tug, "global_position:y", up_p.y + 0.3, 0.7).set_trans(Tween.TRANS_SINE)
	bob.tween_property(tug, "global_position:y", up_p.y - 0.1, 0.7).set_trans(Tween.TRANS_SINE)
	m.fired = true
	cheer(R.global_position, 14.0)
	pay("bell", bp, 1, "THE TUG TOOTS BACK!")
	await bob.finished
	if not is_instance_valid(R): return
	var sink := create_tween()
	sink.tween_property(tug, "global_position", down_p, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await sink.finished
	if is_instance_valid(tug): tug.visible = false
	return

## true when any scenery mesh (visual only: cranes, towers, signs, awnings) overlaps the hover box round `p`
func _visual_hit(p: Vector3, half := Vector3(2.4, 1.6, 2.4)) -> bool:
	var box := AABB(p - half, half * 2.0)
	for id in RenderingServer.instances_cull_aabb(box, get_world_3d().scenario):
		var o := instance_from_id(id)
		if o is GeometryInstance3D and ((o as GeometryInstance3D).global_transform * (o as GeometryInstance3D).get_aabb()).get_longest_axis_size() < 14.0 and not is_ancestor_of(o as Node) and not (Game.player != null and Game.player.is_ancestor_of(o as Node)):
			if _log and _dbg < 10: _dbg += 1; print("[event78] visual hit ", (o as Node).get_path(), " ", o.get_class(), " aabb ", ((o as GeometryInstance3D).global_transform * (o as GeometryInstance3D).get_aabb()).size, " at ", p)
			return true
	return false

var _dbg := 0
var _tug_from := Vector3(0, -6.0, 0)    # where the tug starts and ends its visit, relative to its hover spot

## open sky just past the pier edge, in view of the bell and above the deck (so clear of the truss that hangs under it);
## shape-checked against solids on the way, first clear candidate wins
func _tug_spot(R: Node3D) -> Vector3:
	var base := R.global_position
	var out := R.global_basis * Vector3(0, 0, -1)
	var side := R.global_basis * Vector3(1, 0, 0)
	var rect := Rect2()
	var L = get_parent()
	if L.islands.has("pier_a"): rect = (L.islands.pier_a as Rect2).grow(4.5)
	var sh := SphereShape3D.new(); sh.radius = 1.9
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
	var ss := get_world_3d().direct_space_state
	var best := base + out * 9.0 + Vector3(0, 2.6, 0)
	_tug_from = Vector3(0, -6.0, 0)
	var best_score := INF
	var eyes := [base + Vector3(0, 1.8, 0)]                       # the bell, and the real camera that is watching it
	var cam: Camera3D = Game.cam.camera if Game.cam != null else null
	if cam != null: eyes.append(cam.global_position)
	var vr := get_viewport().get_visible_rect()
	var cands: Array = []                 # [position, penalty]
	for dirv in [out, out + side, out - side, side, -side, -out + side, -out - side, -out]:
		var d: Vector3 = (dirv as Vector3).normalized()
		for dist in [6.0, 8.0, 10.0, 13.0, 16.0, 20.0, 25.0]:
			for up in [2.6, 4.2, 6.0, 8.5, 11.0, 14.0]:
				var cp: Vector3 = base + d * dist + Vector3(0, up, 0)
				if up < 5.0 and rect.has_area() and rect.has_point(Vector2(cp.x, cp.z)): continue
				cands.append([cp, 0.25 + dist * 0.02 + up * 0.02, Vector3(0, -6.0, 0)])
	if cam != null:
		# out in the open between the camera and the bell: nothing can stand in front of it (the buildings round the
		# docks are visual only, so rays cannot tell what hides a spot beyond the pier edge)
		var cb := base + Vector3(0, 1.8, 0)
		for t in [0.3, 0.45, 0.6]:
			for lat in [-3.0, 0.0, 3.0]:
				for up in [4.2, 5.8]:
					var along: Vector3 = cam.global_position.lerp(cb, t as float)
					var sd: Vector3 = Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized() * lat
					cands.append([along + sd + Vector3(0, up, 0), absf(lat) * 0.03, Vector3(0, 7.0, 0)])
	var rej := [0, 0, 0, 0, 0]
	for pass_i in 2:      # first in the real view, then (nothing found) anywhere in plain sight of the bell
		if pass_i == 1 and best_score < INF: break
		for c in cands:
			var p: Vector3 = c[0]
			var score: float = c[1]
			var drop: Vector3 = c[2]
			if cam != null and pass_i == 0:      # the most central spot of the real view wins
				if cam.is_position_behind(p): rej[0] += 1; continue
				var sp := cam.unproject_position(p)
				if not vr.has_point(sp): rej[1] += 1; continue
				score += (sp - vr.get_center()).length() / vr.size.y
			if score >= best_score: continue
			var clear := true
			for t in [0.0, 0.5, 1.0]:      # the rise (from 6 m below) and the hover spot
				q.transform = Transform3D(Basis(), p + drop * ((1.0 - t) * (1.0 - t)))
				if not ss.intersect_shape(q, 1).is_empty(): clear = false; break
			if not clear: rej[2] += 1; continue
			for e in (eyes if pass_i == 0 else [eyes[0]]):   # in plain view: nothing solid between the bell / the camera and the hover spot
				var rq := PhysicsRayQueryParameters3D.create(e, p); rq.collision_mask = 0xFFFFB; rq.exclude = [Game.player.get_rid()] if Game.player != null else []
				if not ss.intersect_ray(rq).is_empty(): clear = false; rej[3] += 1; break
			if clear and _visual_hit(p): rej[4] += 1; clear = false
			if clear:      # and no scenery standing in the line of sight
				for e in (eyes if pass_i == 0 else [eyes[0]]):
					for f in [0.2, 0.35, 0.5, 0.65, 0.8]:
						if _visual_hit((e as Vector3).lerp(p, f as float), Vector3(0.5, 0.5, 0.5)): clear = false; rej[4] += 1; break
					if not clear: break
			if clear: best_score = score; best = p; _tug_from = drop
	if _log: print("[event78] tug spot ", best, " of ", cands.size(), " rejected ", rej, " cam ", cam.global_position if cam else null)
	return best

func _go_lamps(m: Dictionary) -> void:
	if m.lit >= (m.lamps as Array).size() and m.lamps.size() > 0: _lock(m, 1.5); return
	_lock(m, 6.0)
	var R: Node3D = m.root
	snd(S83.pre("s83_gen_start", ["hz_short_zap", "impact_metal"]), R.global_position, -4)
	FX.sparks(R.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.85, 0.4), 8, 4.0)
	var tw := create_tween()
	for k in 6: tw.tween_property(m.gen, "scale", Vector3(1.06 if k % 2 == 0 else 0.95, 0.95 if k % 2 == 0 else 1.06, 1.0), 0.04)
	tw.tween_property(m.gen, "scale", Vector3.ONE, 0.05)
	var on := mat(Color(1.0, 0.85, 0.5), 2.6, 0.3); var off := mat(Color(0.28, 0.3, 0.34), 0.0, 0.3)
	var lamps: Array = m.lamps
	for i in lamps.size():
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.45): return
		if not is_instance_valid(R): return
		var h := lamps[i] as MeshInstance3D
		for fl in [true, false, true, false, true]:
			h.material_override = on if fl else off
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.07): return
		snd(S83.pre("s83_lamp_on", ["os_chime", "armor_tink"]), h.global_position, -7, 0.1)
		m.lit = i + 1
	m.fired = true
	cheer(R.global_position, 16.0)
	pay("lamps", R.global_position + Vector3(0, 1.4, 0), 2, "THE LAMPS ARE LIT!")

func _go_kite(m: Dictionary) -> void:
	if m.fired: return
	m.fired = true; m.spent = true; (m.hit as Hit).dead = true
	var R: Node3D = m.root
	var kite: Node3D = m.kite
	snd(S83.pre("s83_kite_flap", ["cutscenes_whoosh", "area_whoosh"]), kite.global_position, -5)
	var start := kite.global_position
	var ctr := start + Vector3(0, 11.0, 0)
	# lift off, then circle high above the post for good
	var tw := create_tween()
	tw.tween_method(_kite_fly.bind(kite, start, ctr), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): create_tween().set_loops().tween_method(_kite_loop.bind(kite, ctr), 0.0, TAU, 9.0))
	FX.puff(start, Color(1, 0.95, 0.9))
	cheer(R.global_position, 16.0)
	pay("kite", start + Vector3(0, 0.6, 0), 2, "KITE FREE! A KID CHEERS!")

func _kite_fly(t: float, kite: Node3D, start: Vector3, ctr: Vector3) -> void:
	kite.global_position = start.lerp(ctr + Vector3(3.5, 0, 0), t) + Vector3(0, sin(t * PI) * 2.0, 0)
	kite.rotation = Vector3(0, 0, sin(t * 12.0) * 0.25)

func _kite_loop(a: float, kite: Node3D, ctr: Vector3) -> void:
	kite.global_position = ctr + Vector3(cos(a) * 3.5, sin(a * 2.0) * 0.7, sin(a) * 3.5)
	kite.rotation = Vector3(0, -a + PI * 0.5, sin(a * 3.0) * 0.2)

# ---- slam / dash: no Hit body, read from the player (same signals react44 uses)
func _on_slam(m: Dictionary) -> void:
	if m.id != "lift" or (m.state != 0 and m.state != 3): return
	m.state = 1
	var car: Node3D = m.car
	var R: Node3D = m.root
	var p: Vector3 = R.global_position + Vector3(0, 1.4, 0)
	snd(["impact_metal"], p, -3); snd(["debris"], p, -8)
	FX.dust(Vector3(p.x, m.pos.y + 0.1, p.z), 10, 1.4)
	(m.worker as Node3D).visible = true
	var tw := create_tween()
	tw.tween_property(car, "rotation:z", 0.0, 0.3).set_trans(Tween.TRANS_BACK)
	tw.tween_property(car, "position:y", 0.2, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		snd(["mast_lift", "lift_move", "yard_liftbridge"], p, -8, 1.0))
	tw.tween_property(car, "position:y", float(m.up), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		m.state = 2; m.t = 0.0
		cheer(R.global_position, 16.0)
		pay("lift", car.global_position + Vector3(0, 1.8, 0), 2, "THE HOIST WORKS! THE WORKER WAVES!"))
	tw.tween_interval(3.2)
	tw.tween_property(car, "position:y", 0.2, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): m.state = 3; m.fired = true)

func _go_pinwheel(m: Dictionary) -> void:
	if m.spin_t > 0.5: return
	m.spin_t = 3.5
	m.fired = true
	for r in m.rotors: r.w = rng.randf_range(14.0, 20.0)
	if not spin_set.has(m): spin_set.append(m)
	snd(["os_chime", "os_bell"], m.root.global_position + Vector3(0, 1.5, 0), -9, 0.5)
	snd(S83.pre("s83_pinwheel", []), m.root.global_position + Vector3(0, 1.5, 0), -4, 1.0)
	FX.sparks(m.root.global_position + Vector3(0, 1.6, 0), Color(1.0, 0.9, 0.6), 6, 2.5)
	pay("pinwheel", m.root.global_position + Vector3(0, 1.6, 0), 1, "WHIRRR! PINWHEEL PARTY!")

# ---------------------------------------------------------------- payoffs
func pay(id: String, at: Vector3, n: int, text: String) -> void:
	var key := "%s:event78:%s" % [Game.data.level, id]
	if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small(text, Color(1.0, 0.85, 0.4))
	var coll: Dictionary = Game.data.collected
	if coll.get(key, false): return
	coll[key] = true
	if Game.combat and Game.combat.has_method("drop_nuts"): Game.combat.drop_nuts(at, n)
	else: Game.add_nuts(n * 10)
	Game.save()
	stats.paid = stats.get("paid", 0) + 1

## nearby citizens hop and wave (the crowd system from life/panic; harmless when it is not there)
func cheer(pos: Vector3, r: float) -> void:
	snd(["crowd_walla_cheer", "yard_cheer"], pos, -9, 2.0)
	var L = get_parent()
	var panic: Node = L.get_node_or_null("Panic") if L else null
	var crowd: Node = panic.get_node_or_null("Crowd") if panic else null
	if crowd == null or not crowd.has_method("_react"): return
	var n := 0
	for p in crowd.people:
		if n >= 4: break
		if not p.get("active", false) or not (p.get("pos") is Vector3): continue
		if p.state in ["cower", "flee", "react"] or p.get("creep", false): continue
		if (p.pos as Vector3).distance_to(pos) > r: continue
		crowd._react(p, "hop" if n % 2 == 0 else "wave", 2.5)
		n += 1
	stats.cheered = stats.get("cheered", 0) + n

# ---------------------------------------------------------------- the per-frame loop (only near a moment)
func _process(dt: float) -> void:
	if M.is_empty(): return
	_tick_cd(dt)
	for m in spin_set.duplicate():
		m.spin_t -= dt
		var k := clampf(m.spin_t / 1.5, 0.0, 1.0)
		var any := false
		for r in m.rotors:
			(r.n as Node3D).rotation.z += r.w * k * dt
			if k > 0.0: any = true
		if not any: spin_set.erase(m)
	var lf: Dictionary = M.get("lift", {})
	if not lf.is_empty() and lf.state != 0 and is_instance_valid(lf.arm):
		(lf.arm as Node3D).rotation.z = -2.3 + sin(Time.get_ticks_msec() * 0.011) * 0.45     # the worker waves while he rides
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp: Vector3 = pl.global_position
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.3
		near.clear()
		for id in M:
			var m: Dictionary = M[id]
			var d: Vector3 = (m.pos as Vector3) - pp
			if d.x * d.x + d.z * d.z < NEAR_R * NEAR_R and absf(d.y) < 12.0: near.append(m)
	if near.is_empty(): return
	var grounded: bool = pl.grounded
	var slam_land: bool = _prev_slam == 2 and pl.slam == 0 and grounded
	var drop_land: bool = grounded and not _prev_grounded and _prev_vy < -9.0
	_prev_slam = pl.slam
	if not grounded: _prev_vy = pl.velocity.y
	_prev_grounded = grounded
	var dashing: bool = pl.dash_t > 0.0 or pl.sliding or pl.since_dash < 0.12
	for m in near:
		var d: Vector3 = (m.pos as Vector3) - pp
		var d2 := d.x * d.x + d.z * d.z
		if m.id == "lift" and (slam_land or drop_land) and d2 < 7.5 * 7.5 and absf(d.y) < 2.5: _on_slam(m)
		elif m.id == "pinwheel" and dashing and d2 < 3.2 * 3.2 and absf(d.y) < 2.5: _go_pinwheel(m)
