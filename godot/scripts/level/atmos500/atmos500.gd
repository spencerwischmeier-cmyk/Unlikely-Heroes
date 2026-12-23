extends Node
## atmos500 (2026-12-22, environment and atmosphere round 12): far ships on the exodus line, high in the sky before the boss.
## After atmos499's contrails the story route's up views were still the emptiest (gardens_up 65 %, plaza_up 65 %, junk_crash_up
## 70 %: atmos499's survey). The exodus (panic/traffic.gd's take-off ships, which climb from the districts up and out to
## 550-800 m) now has a far end: big ships far out, 500-1400 m from the islands, climbing slowly outward and up to 1.1 km on
## the same radial line, seen as hazy silhouettes in the up-and-out sky every up view looks into. 7 at a time, all round.
## traffic.gd's shuttle model (models/panic/shuttle.glb, no new asset) at 30-48 m, in one MultiMesh, in its own materials
## (the fog hazes it with distance like the far towers). Each grows in from a speck and shrinks to
## one at the ends of its climb, so none ever pops.
## After the boss the exodus eases out with atmos497's recovery (fewer launches, none from k 0.9); a Continue on a finished
## save (k snapped to 1) clears them at once. Without atmos497 they stop once the level is done.
## No lights, colliders, new shaders or additive blending; grade / tonemap / glow / fog untouched; signs untouched. Seeded
## (500xxx). PC only: phones build nothing. `--no-atmos500` = off (this and the contrail easing in atmos499);
## `--atmos500-log` = census.
const O623 := preload("res://scripts/level/o623/o623.gd")
const Device := preload("res://scripts/device.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const G1059 := preload("res://scripts/level/g1059/g1059.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const MID := Vector3(25, 0, -5)            # the middle of the islands (docks/sky.gd frame)
const SHIPS := 7
const R := Vector2(520.0, 1400.0)          # m from the middle: start .. end of a climb
const H := Vector2(280.0, 1150.0)          # m up: start .. end
const DUR := Vector2(120.0, 180.0)         # s a climb takes
## the model's own (textured, lit) materials: with a flat dark override the haze at 600-1400 m turned the hull into a pale
## featureless blob in the stills; its own panels and windows keep it reading as a ship. `--atmos500-flat` = the flat one.
var FLAT := OS.get_cmdline_user_args().has("--atmos500-flat")

var L
var log_on := OS.get_cmdline_user_args().has("--atmos500-log")
var stats := { ships = 0, flying = 0, launched = 0, held = 0, mesh = "" }
var shown := true                          # (dev) atmos495_shots.gd's pair hides it all for the 'before' still
var _sw: Node3D
var _mm: MultiMesh
var _mi: MultiMeshInstance3D
var _base := Transform3D.IDENTITY          # the model: nose along -Z, centred, unit length
var _ships: Array = []                     # { a: azimuth, u: 0..1 (or -1 waiting), v: per s, len, wait }
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _cleared := false
var _a497n: Node = null
var _log_t := 0.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos500") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 234
	set_process(false)
	_rng.seed = 500000
	_build.call_deferred()

## (dev) show or hide everything atmos500 built, for paired stills in one run
func set_shown(v: bool) -> void:
	shown = v
	if _mi: _mi.visible = v

## the largest mesh in the shuttle model, and its bounds
func _mesh() -> Array:
	var p := "res://models/panic/shuttle.glb"
	if not ResourceLoader.exists(p): return []
	var sc = load(p)
	if not (sc is PackedScene): return []
	var root: Node = (sc as PackedScene).instantiate()
	var best: Mesh = null; var bv := 0.0; var bab := AABB()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var ab := mi.mesh.get_aabb()
		var v := ab.size.x * ab.size.y * ab.size.z
		if v > bv: bv = v; best = mi.mesh; bab = ab
	root.free()
	return [best, bab] if best else []

func _build() -> void:
	for i in 16:
		if not await F.frame(self, true): return
	_sw = (L as Node).find_child("SkyWorld", false, false) as Node3D
	var me := _mesh()
	if _sw == null or me.is_empty():
		if log_on: print("[atmos500] no SkyWorld or no ship model: nothing built")
		return
	var mesh: Mesh = me[0]; var ab: AABB = me[1]
	var long_x := ab.size.x >= ab.size.z
	var ln := maxf(ab.size.x if long_x else ab.size.z, 0.01)
	var b := Basis().scaled(Vector3.ONE / ln)
	if long_x: b = Basis(Vector3.UP, -PI * 0.5) * b      # traffic.gd's turn: the nose (-X in the model) to -Z
	_base = Transform3D(b, b * -ab.get_center())
	stats.mesh = mesh.resource_name if mesh.resource_name != "" else "shuttle"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.24, 0.3); m.roughness = 1.0; m.metallic = 0.0
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = mesh
	var light: Mesh = preload("res://scripts/level/o740/o740.gd").far_ship()      # o740: 1,996 faces instead of 16,131
	if light: _mm.mesh = light
	_mm.instance_count = SHIPS
	_mi = MultiMeshInstance3D.new(); _mi.name = "Atmos500Ships"; _mi.multimesh = _mm
	if FLAT: _mi.material_override = m          # (the first pass: a flat dark hull, which the haze turned into a pale blob)
	elif G1059.ON: _mi.material_override = G1059.far_paint(_mm.mesh)      # g1059: their own paint, no haze (g747 puts them behind nearer smoke)
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF    # posed in _process
	_mi.custom_aabb = AABB(MID + Vector3(-1600, 150, -1600), Vector3(3200, 1150, 3200))
	_sw.add_child(_mi)
	for i in SHIPS:
		var s := { a = 0.0, u = -1.0, v = 0.0, len = 0.0, wait = 0.0 }
		_ships.append(s)
		_launch(s, i, _rng.randf_range(0.05, 0.9))       # under way from the first second
	stats.ships = SHIPS
	if log_on: print("[atmos500] built: %d ships (%s)" % [SHIPS, stats.mesh])
	set_process(true)

## a climb on its own slice of the sky (azimuths spread round, jittered), from u0
func _launch(s: Dictionary, i: int, u0 := 0.0) -> void:
	s.a = (float(i) + _rng.randf_range(-0.35, 0.35)) * TAU / SHIPS
	s.u = u0
	s.v = 1.0 / _rng.randf_range(DUR.x, DUR.y)
	s.len = _rng.randf_range(30.0, 48.0)
	stats.launched += 1
	# o623: the hull's turn is the same all the way up
	s.out = Vector3(cos(float(s.a)), 0, sin(float(s.a)))
	s.bs = Basis.looking_at(_heading(s.out), Vector3.UP).scaled(Vector3.ONE * float(s.len))
	s.x = Transform3D(s.bs, Vector3.ZERO) * _base

## nose up, but not as steep as the climb
static func _heading(out: Vector3) -> Vector3:
	var fw := (out * (R.y - R.x) + Vector3(0, H.y - H.x, 0)).normalized()
	return (out + Vector3(0, clampf(fw.y, 0.0, 0.45), 0)).normalized()

func _a497() -> Node:
	if _a497n == null or not is_instance_valid(_a497n): _a497n = L.get_node_or_null("Atmos497") if L else null
	return _a497n

func _place(i: int, s: Dictionary) -> void:
	if O623.ON:
		if float(s.u) < 0.0:
			if s.get("hid", false): return
			s.hid = true
		else:
			s.hid = false
			var v: float = s.u
			var o: Vector3 = s.out
			var ev := v * v * (3.0 - 2.0 * v) * 0.35 + v * 0.65
			var at := MID + o * lerpf(R.x, R.y, ev) + Vector3(0, lerpf(H.x, H.y, ev), 0)
			var x: Transform3D = s.x
			if v < 0.05 or v > 0.94:      # a speck at each end
				var k := maxf(smoothstep(0.0, 0.05, v) * (1.0 - smoothstep(0.94, 1.0, v)), 0.002)
				x = Transform3D(x.basis * k, x.origin * k)
			_mm.set_instance_transform(i, Transform3D(x.basis, at + x.origin))
			return
	if float(s.u) < 0.0:
		_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
		return
	var u: float = s.u
	var out := Vector3(cos(float(s.a)), 0, sin(float(s.a)))
	var e := u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65                     # a little slower to start
	var p := MID + out * lerpf(R.x, R.y, e) + Vector3(0, lerpf(H.x, H.y, e), 0)
	var look := _heading(out)
	var g := smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.94, 1.0, u))      # a speck at each end
	var sc := float(s.len) * maxf(g, 0.002)
	_mm.set_instance_transform(i, Transform3D(Basis.looking_at(look, Vector3.UP).scaled(Vector3.ONE * sc), p) * _base)

var _turn := 0
## o623: while no ship starts or arrives there is nothing else to look after. False = one does this frame
func _climb(dt: float) -> bool:
	for s in _ships:
		if float(s.wait) <= dt if float(s.u) < 0.0 else float(s.u) + float(s.v) * dt >= 1.0: return false
	_turn += 1
	for i in _ships.size():
		var s: Dictionary = _ships[i]
		if float(s.u) < 0.0: s.wait = float(s.wait) - dt; continue
		s.u = float(s.u) + float(s.v) * dt
		if (_turn + i) % 2 == 0: _place(i, s)
	return true

func _process(dt: float) -> void:
	_t += dt
	if O623.ON and _t >= 20.0 and not log_on and _climb(dt): return
	var over := R245.level_done()
	var n497 := _a497()
	var k: float = clampf(float(n497.get("k")), 0.0, 1.0) if n497 else (1.0 if over else 0.0)
	# a Continue on a finished save: the city is already free, the far exodus is long gone
	if over and not _cleared and _t < 20.0:
		_cleared = true
		for s in _ships: s.u = -1.0
		if log_on: print("[atmos500] the level is done (a Continue): no far ships")
	var flying := 0
	for i in _ships.size():
		var s: Dictionary = _ships[i]
		if float(s.u) >= 0.0:
			s.u = float(s.u) + float(s.v) * dt
			if float(s.u) >= 1.0: s.u = -1.0; s.wait = _rng.randf_range(4.0, 18.0)
		else:
			s.wait = float(s.wait) - dt
			if float(s.wait) <= 0.0:
				# after the boss: launches thin out with the recovery (none from k 0.9)
				if k <= 0.0 or (k < 0.9 and _rng.randf() >= k): _launch(s, i)
				else: s.wait = _rng.randf_range(10.0, 25.0); stats.held += 1
		if float(s.u) >= 0.0: flying += 1
		_place(i, s)
	stats.flying = flying
	_log_t -= dt
	if log_on and _log_t <= 0.0: _log_t = 15.0; print("[atmos500] ", stats, " k %.2f" % k)
