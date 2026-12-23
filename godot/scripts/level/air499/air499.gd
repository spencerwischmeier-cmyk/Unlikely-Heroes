extends Node3D
## air499 (2026-12-22): birds on the wind over the Roof Gardens, the Signal Mast and the Crane Yard, as air496 has them off
## the docks, and the far-city flocks fly like flocks. PC only (phones build nothing). `--no-air499` = off; one part off:
## `--no-air499-rims`, `--no-air499-far`. `--air499-log`. Tests: air499_test.gd.
##   rims   gulls hang nose to the wind off the rims of the mast and the yard, slide about on it, lift in a gust, then peel
##          off to another spot; over the gardens smaller dark swifts dart from spot to spot. They climb away when a fight is
##          on. 5 an area, air496's gull mesh and its checks for open air (rays, fly339's map), one draw an area.
##   far    the flocks over the islands and the far districts (docks/sky.gd, atmos495) went round as one rigid card, every
##          wing beating without a stop. Their one shared shader now gives each bird its own drift inside the flock, a bank
##          into it, beats with glides between, and a lift when wind225's gust passes. No script time, nothing new drawn.
## Cost (as air497): birds past their distance do nothing, out of the picture every 8th frame, far off every 2nd, always
## by the time that has passed. Needs air496 (its checks); no colliders, no lights, nothing additive.
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")
const A496 := preload("res://scripts/level/air496/air496.gd")
const F339 := preload("res://scripts/level/fly339/fly339.gd")

const N := 5            # birds an area
const TRIES := 26       # spots tried round each island
const AREAS := [
	{ nm = "Gardens", of = ["gardens", "promenade", "tier4"], swift = true },
	{ nm = "Mast", of = ["gallery", "mast_landing", "dish_deck"], swift = false },
	{ nm = "Yard", of = ["yard_gate", "yard_row", "yard_pen", "arena"], swift = false }]
## drawn pieces fly339's map leaves out, found by the test: the mast's rigging and cables by the gallery
const KEEP := [AABB(Vector3(18, 9, -33), Vector3(4, 8, 4)), AABB(Vector3(9.5, 11, -43), Vector3(3, 4, 3))]
const FAR_OLD := "VERTEX.y += sin(TIME * sp + ph) * side * 0.9;\n\tVERTEX.y += sin(TIME * 0.7 + ph) * 0.6;"
const FAR_BEAT := """// air499: beats, then a glide
	float q = INSTANCE_CUSTOM.y;
	float beat = smoothstep(-0.3, 0.3, sin(TIME * (0.5 + 0.35 * q) + ph * 3.0));
	VERTEX.y += side * mix(0.2 + 0.06 * sin(TIME * 1.7 + ph), sin(TIME * sp + ph) * 0.8, beat);
	"""
const FAR_WAY := """// air499: its own way inside the flock, banked into it; up when a gust passes
	float w = 0.31 + 0.1 * q;
	float roll = -0.45 * cos(TIME * w + ph);
	float yaw = 0.3 * cos(TIME * w + ph);
	mat2 rolled = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll)));
	mat2 turned = mat2(vec2(cos(yaw), -sin(yaw)), vec2(sin(yaw), cos(yaw)));
	VERTEX.xy = rolled * VERTEX.xy;
	VERTEX.xz = turned * VERTEX.xz;
	VERTEX += vec3(sin(TIME * w + ph), 0.6 * sin(TIME * 0.43 + ph * 1.7), cos(TIME * 0.23 + ph * 2.3)) * (1.4 + 1.2 * q);
	VERTEX.y += (w225_g(MODEL_MATRIX[3].xyz) - 0.85) * 1.5;"""
## a724: flock588's rounded birds (the PC look since PR 505) beat and glide by themselves; only the way they fly is added, in place
## of the bob the whole bird had. `--no-a724` = off
const FAR_588 := "VERTEX.y += sin(TIME * 0.7 + ph) * 0.6;\n\tshade = UV2.x;"
const FAR_588_NEW := "float q = INSTANCE_CUSTOM.y;\n\t" + FAR_WAY + "\n\tNORMAL.xy = rolled * NORMAL.xy;\n\tNORMAL.xz = turned * NORMAL.xz;\n\tshade = UV2.x;"
const FAR_ROOM := 6.0   # m a bird may stray from its place in the flock (drift, bob and gust, at the biggest size)

class Bird:
	var spots: Array              # its area's open spots
	var mm: MultiMesh
	var i := 0
	var swift := false
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var to := 0
	var t := 0.0                  # until it peels off
	var beat := 0.0               # not again before
	var ph := 0.0
	var yaw := 0.0
	var roll := 0.0
	var flap := 0.0
	var gs := 0.0
	var gt := 0
	var at := 0.0                 # when it was last stepped
	var every := 1
	var k := -1.0                 # drawn size

var L
var A                             # air496
var birds: Array = []
var areas: Array = []             # { nm, spots, birds } (tests)
var log_on := OS.get_cmdline_user_args().has("--air499-log")
var stats := { spots = 0, trips = 0, stuck = 0, over = 0, far = 0 }
var _due := PackedInt32Array()    # the frame each bird is stepped next
var _turn := 0
var _t := 0.0
var _f := 0
var _job := 0                     # building: area * 100000 + try
var _wd := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _lens := Vector3.ZERO
var _look := Vector3.FORWARD
var _fov := 0.0
var _cone := 0.0
var timed := false                # (dev) air499_test sums the script time into us
var us := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-air499") and not Device.phone()

static func part(p: String) -> bool:
	return not OS.get_cmdline_user_args().has("--no-air499-" + p)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved per frame
	process_priority = 221
	_rng.seed = 499
	_wd = W225.dir()
	A = L.get_node_or_null("Air496")
	set_process(false)
	if part("far"): _far()
	if A == null or not part("rims"): set_physics_process(false)

## the flocks' shared shader, rewritten in place (its text has to match, or it is left as it was)
func _far() -> void:
	if not W225.on(): return
	var part588 := not OS.get_cmdline_user_args().has("--no-a724")
	var done := {}
	for m in (L as Node).find_children("*", "MultiMeshInstance3D", true, false):
		var mat := (m as MultiMeshInstance3D).material_override as ShaderMaterial
		if mat == null and m.multimesh != null and m.multimesh.mesh != null and m.multimesh.mesh.get_surface_count() > 0: mat = m.multimesh.mesh.surface_get_material(0) as ShaderMaterial
		if mat == null or mat.shader == null: continue
		if not done.has(mat.shader.get_instance_id()):
			if not (mat.shader.code.contains(FAR_OLD) or (part588 and mat.shader.code.contains(FAR_588))): continue
			W225.ensure()
			mat.shader.code = mat.shader.code.replace("void vertex() {", W225.HELPER + "\nvoid vertex() {").replace(FAR_OLD, FAR_BEAT + FAR_WAY).replace(FAR_588, FAR_588_NEW)
			done[mat.shader.get_instance_id()] = true
			stats.far += 1
		m.extra_cull_margin = maxf(m.extra_cull_margin, FAR_ROOM)
	if log_on: print("[air499] far flocks: %d shaders" % stats.far)

# ------------------------------------------------------------------ building: a try or two a tick, once fly339's map is there
func _physics_process(_dt: float) -> void:
	_f += 1
	if _f < 440 or A._walk != null: return
	if F339.me != null and is_instance_valid(F339.me) and not F339.me.built: return
	var ai := _job / 100000; var k := _job % 100000
	if ai >= AREAS.size():
		set_physics_process(false); set_process(not birds.is_empty())
		if log_on: print("[air499] ", areas.map(func(a): return "%s: %d spots, %d birds" % [a.nm, a.spots.size(), a.birds.size()]))
		return
	var S: Dictionary = AREAS[ai]
	if k == 0: areas.append({ nm = S.nm, spots = [], birds = [] })
	var isles: Array = S.of
	if k >= isles.size() * TRIES: _hatch(S, areas[ai]); _job = (ai + 1) * 100000; return
	_job += 1
	if L.islands.has(isles[k / TRIES]): _try(isles[k / TRIES], k % 4, areas[ai].spots)

## a spot off one side of the island: open air there and above, where the bird goes in a fight
func _try(nm: String, side: int, spots: Array) -> void:
	var r: Rect2 = L.islands[nm]; var u := _rng.randf(); var out := _rng.randf_range(3.5, 9.0)
	var p2: Vector2 = [Vector2(r.position.x - out, r.position.y + u * r.size.y), Vector2(r.end.x + out, r.position.y + u * r.size.y),
		Vector2(r.position.x + u * r.size.x, r.position.y - out), Vector2(r.position.x + u * r.size.x, r.end.y + out)][side]
	for q in L.islands.values(): if (q as Rect2).grow(2.0).has_point(p2): return
	var p := Vector3(p2.x, float(L.heights.get(nm, 0.0)) + _rng.randf_range(3.5, 7.5), p2.y)
	for q in spots: if p.distance_squared_to(q) < 9.0: return
	for q: AABB in KEEP: if q.grow(3.5).has_point(p): return
	if A._roomy(p) and A._roomy(p + Vector3(0, 4.0, 0)) and A._roomy(p + Vector3(0, 7.0, 0)) and _bare(p): spots.append(p); stats.spots += 1

func _hatch(S: Dictionary, a: Dictionary) -> void:
	if a.spots.size() < N + 2: return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = _mesh(); mm.instance_count = N
	var box := AABB(a.spots[0], Vector3.ZERO)
	for p in a.spots: box = box.expand(p)
	mm.custom_aabb = box.grow(14.0)
	var mi := MultiMeshInstance3D.new(); mi.name = "Air499_" + S.nm; mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for i in N:
		var b := Bird.new(); b.spots = a.spots; b.mm = mm; b.i = i; b.swift = S.swift; b.to = i * a.spots.size() / N; b.pos = a.spots[b.to]
		b.t = _rng.randf_range(2.0, 12.0); b.ph = birds.size() * 2.1
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), b.pos))
		mm.set_instance_color(i, Color(0.3, 0.27, 0.27) if b.swift else Color.WHITE)
		birds.append(b); a.birds.append(b); _due.append(0)

static var _shared: ArrayMesh
static func _mesh() -> ArrayMesh:
	if _shared == null: _shared = A496._gull_mesh()
	return _shared

# ------------------------------------------------------------------ flying
func _process(dt: float) -> void:
	if not timed: _step(dt); return
	var t0 := Time.get_ticks_usec(); _step(dt); us += Time.get_ticks_usec() - t0

func _step(dt: float) -> void:
	_t += F887.cap(dt); _turn += 1
	var fresh := false
	for i in _due.size():
		if _due[i] > _turn: continue
		if not fresh:
			if not _view(): return
			fresh = true
		var b: Bird = birds[i]
		_fly(b)
		_due[i] = _turn + b.every

## where the lens is and the cone round its whole picture
func _view() -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null: return false
	var x := c.global_transform
	_lens = x.origin; _look = -x.basis.z
	if absf(c.fov - _fov) > 1.0:
		_fov = c.fov
		var v := get_viewport().get_visible_rect().size
		_cone = pow(cos(minf(atan(tan(deg_to_rad(_fov * 0.5)) * Vector2(1.0, v.x / maxf(v.y, 1.0)).length()) + 0.12, 1.5)), 2.0)
	return true

func _fly(b: Bird) -> void:
	var o := b.pos - _lens
	var d2 := o.length_squared()
	var gone := 60.0 if b.swift else 85.0         # it shrinks away over the last 15 m
	if d2 > gone * gone:
		if b.k != 0.0: b.k = 0.0; b.mm.set_instance_transform(b.i, Transform3D(Basis.from_scale(Vector3.ZERO), b.pos))
		b.every = 20; b.at = _t
		return
	var a := o.dot(_look)
	b.every = 1 if d2 < 9.0 else (8 if a <= 0.0 or a * a < d2 * _cone else (2 if d2 > (900.0 if b.swift else 2025.0) else 1))
	b.k = clampf((gone - sqrt(d2)) / 15.0, 0.0, 1.0)
	var dt := minf(_t - b.at, 0.4)
	b.at = _t
	b.t -= dt
	var fight: bool = A._fight
	if _t > b.beat and not fight and (b.t <= 0.0 or Game.player.global_position.distance_squared_to(b.pos) < 36.0): _peel(b)
	b.gt += 1
	if b.gt % 4 == 1 or b.every == 8:
		b.gs = W365.gust01(b.pos)
		if b.vel.length_squared() > 4.0 and A._seen_at(b.pos + b.vel * 0.4, 0.75): b.vel.y += 3.5; stats.over += 1      # something in its way after all: over it
	var g := b.gs
	var wind := Vector3(_wd.x, 0, _wd.y)
	var spot: Vector3 = b.spots[b.to]
	var here := clampf(1.6 - b.pos.distance_to(spot) * 0.2, 0.0, 1.0)       # on its way it keeps to the line that was checked
	var goal: Vector3 = spot + (Vector3(-_wd.y, 0, _wd.x) * sin(_t * (0.8 if b.swift else 0.31) + b.ph) * 1.9 + wind * (sin(_t * 0.23 + b.ph * 1.7) * 0.8 + g * 0.9)) * here
	goal.y += (sin(_t * 0.47 + b.ph) * 0.7 + g * 0.9) * here + (7.0 if fight else 0.0)
	var way := goal - b.pos
	b.vel = b.vel.lerp(way.limit_length(8.0) * (1.4 if b.swift else 0.8), 1.0 - exp((-2.2 if b.swift else -1.3) * dt))
	b.pos += b.vel * dt
	var air := b.vel - wind * ((3.0 + 2.0 * g) if b.swift else (5.5 + 2.5 * g))       # what it feels: still over the ground means nose to the wind
	var turn := angle_difference(b.yaw, atan2(-air.x, -air.z))
	b.yaw += turn * (1.0 - exp((-5.0 if b.swift else -2.5) * dt))
	b.roll = lerpf(b.roll, clampf(turn * 1.1 + sin(_t * 0.9 + b.ph) * 0.1, -0.9, 0.9), 1.0 - exp(-3.0 * dt))
	var beating := b.vel.y > 0.6 or Vector2(air.x, air.z).length() > 9.5 or (b.swift and sin(_t * 1.9 + b.ph * 3.0) > 0.2)
	var w := 0.1 + 0.05 * sin(_t * 2.1 + b.ph); var tip := -0.35 - 0.1 * sin(_t * 1.3 + b.ph)
	b.flap = move_toward(b.flap, 1.0 if beating else 0.0, dt * (6.0 if b.swift else 3.0))
	if b.flap > 0.0:
		var s := _t * (42.0 if b.swift else 21.0) + b.ph
		w = lerpf(w, 0.15 + 0.55 * sin(s), b.flap); tip = lerpf(tip, -0.2 - 0.5 * cos(s), b.flap)
	var bs := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, clampf(b.vel.y * 0.08, -0.35, 0.3)) * Basis(Vector3.BACK, b.roll)
	b.mm.set_instance_transform(b.i, Transform3D(bs * (b.k * (0.5 if b.swift else 1.0)), b.pos))
	b.mm.set_instance_custom_data(b.i, Color(w, tip, 0, 0))

## off to another spot it can reach in a clear straight line (a few looked at; if none will do it tries again shortly)
func _peel(b: Bird) -> void:
	b.beat = _t + (1.0 if b.swift else 2.0)
	var looks := 0
	for k in 12:
		var j := _rng.randi() % b.spots.size()
		if j == b.to: continue
		var d := b.pos.distance_to(b.spots[j])
		if d < 6.0 or d > 70.0: continue
		var taken := false
		for o: Bird in birds: if o.mm == b.mm and o.to == j: taken = true; break
		if taken: continue
		if KEEP.any(func(q): return (q as AABB).grow(1.0).intersects_segment(b.pos, b.spots[j])): continue
		looks += 1
		if _wide(b.pos, b.spots[j]) and A.clear_way(b.pos, b.spots[j]):
			b.to = j; b.t = _rng.randf_range(2.5, 7.0) if b.swift else _rng.randf_range(8.0, 18.0); stats.trips += 1
			return
		if looks >= 3: break
	stats.stuck += 1

## room beside the straight line too: it swings a little wide on the way
func _wide(a: Vector3, z: Vector3) -> bool:
	var n := ceili(a.distance_to(z) / 1.5)
	for i in range(1, n): if A._seen_at(a.lerp(z, float(i) / n), 1.8): return false
	return true

## nothing thin (a line, a lamp) where it hangs and slides about: every cell of fly339's map, 3.75 m round it
func _bare(p: Vector3) -> bool:
	if F339.me == null or not is_instance_valid(F339.me): return true
	for y in range(-2, 6):
		for x in range(-5, 6):
			for z in range(-5, 6): if F339.me.has(F339.me._key(p + Vector3(x, y, z) * 0.75)): return false
	return true
