extends Node3D
## crank179: the crank prop every story "activate" switch uses (scripts/level/switch_target.gd): Dodger's launch crank, the
## dish-deck and spire cranks, the turbine breakers, the pen release. A painted, worn cabinet on a bolted base plate with a
## brass drive gear + pinion behind a recessed face plate, a hand crank with a rubber grip, a pressure dial and a lamp post.
## The old look was a plain pedestal and a yellow stick. Same footprint and use area (the hitbox stays in switch_target.gd).
## Hit it: the handle spins nearly two turns (gears follow, the dial swings green, a ratchet clicks), the cabinet bumps.
## Every mesh and material is built once and shared by all cranks; there are no per-frame costs while idle but a tiny
## handle rock. `--no-crank179` puts the old lever box back.
const Mats := preload("res://scripts/mats.gd")
const FLAG := "--no-crank179"
static var _mats := {}
static var _meshes := {}
var turn := 0.0                 # crank angle (rad); gears are driven from it
var _crank: Node3D
var _big: Node3D
var _pinion: Node3D
var _needle: Node3D
var _body: Node3D
var _t := 0.0
var _thrown := false

static func enabled() -> bool:
	return not OS.get_cmdline_user_args().has(FLAG)

static func mat(k: String) -> Material:
	if _mats.has(k): return _mats[k]
	var m: Material
	match k:
		"housing": m = Mats.paint(Color(0.98, 0.62, 0.14))
		"housing_dark": m = Mats.metal(Color(0.42, 0.46, 0.54))
		"steel": m = Mats.metal(Color(0.2, 0.22, 0.27))
		"chrome": m = Mats.chrome()
		"brass": m = Mats.brass()
		"gear_dark": m = Mats.metal(Color(0.5, 0.36, 0.17))
		"well": m = Mats.std(Color(0.06, 0.07, 0.09), 0.3, 0.7)
		"grip": m = Mats.rubber(Color(0.82, 0.18, 0.15))
		"hazard": m = Mats.hazard()
		"face": m = Mats.std(Color(0.95, 0.92, 0.8), 0.0, 0.6)
		"red": m = Mats.glow(Color(0.95, 0.2, 0.15), 0.6)
		"green": m = Mats.glow(Color(0.3, 0.9, 0.4), 0.6)
		"needle": m = Mats.std(Color(0.1, 0.1, 0.12), 0.0, 0.5)
		_: m = Mats.std(Color.MAGENTA)
	_mats[k] = m
	return m

static func _box(k: String, s: Vector3) -> Mesh:
	var key := "b%s" % s
	if not _meshes.has(key):
		var b := BoxMesh.new(); b.size = s; _meshes[key] = b
	return _meshes[key]

static func _cyl(r: float, h: float, seg := 12, r2 := -1.0) -> Mesh:
	var key := "c%s_%s_%s_%s" % [r, h, seg, r2]
	if not _meshes.has(key):
		var c := CylinderMesh.new(); c.top_radius = r if r2 < 0.0 else r2; c.bottom_radius = r; c.height = h
		c.radial_segments = seg; c.rings = 1; _meshes[key] = c
	return _meshes[key]

static func _ball(r: float) -> Mesh:
	var key := "s%s" % r
	if not _meshes.has(key):
		var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 10; s.rings = 5; _meshes[key] = s
	return _meshes[key]

## a toothed gear in the XY plane, thickness along Z, flat shaded, shared by teeth count + size
static func gear_mesh(teeth: int, r_root: float, r_tip: float, thick: float) -> Mesh:
	var key := "g%d_%s_%s_%s" % [teeth, r_root, r_tip, thick]
	if _meshes.has(key): return _meshes[key]
	var pts: Array[Vector2] = []
	var pitch := TAU / teeth
	for i in teeth:
		var a := i * pitch
		pts.append(Vector2(cos(a), sin(a)) * r_root)
		pts.append(Vector2(cos(a + pitch * 0.2), sin(a + pitch * 0.2)) * r_tip)
		pts.append(Vector2(cos(a + pitch * 0.5), sin(a + pitch * 0.5)) * r_tip)
		pts.append(Vector2(cos(a + pitch * 0.7), sin(a + pitch * 0.7)) * r_root)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := thick * 0.5
	var n := pts.size()
	for i in n:
		var p0 := pts[i]; var p1 := pts[(i + 1) % n]
		var f0 := Vector3(p0.x, p0.y, h); var f1 := Vector3(p1.x, p1.y, h)
		var b0 := Vector3(p0.x, p0.y, -h); var b1 := Vector3(p1.x, p1.y, -h)
		_tri(st, Vector3(0, 0, h), f0, f1, Vector3(0, 0, 1))
		_tri(st, Vector3(0, 0, -h), b0, b1, Vector3(0, 0, -1))
		var e := (p1 - p0).orthogonal().normalized()
		var nn := Vector3(-e.x, -e.y, 0)       # outward for a counter-clockwise outline
		if nn.dot(Vector3((p0 + p1).x, (p0 + p1).y, 0)) < 0.0: nn = -nn
		_tri(st, b0, b1, f1, nn); _tri(st, b0, f1, f0, nn)
	var m := st.commit(); _meshes[key] = m
	return m

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, nrm: Vector3) -> void:
	if (b - a).cross(c - a).dot(nrm) > 0.0:    # Godot's front faces are clockwise
		var t := b; b = c; c = t
	for v in [a, b, c]:
		st.set_normal(nrm); st.add_vertex(v)

func _mi(parent: Node3D, mesh: Mesh, k: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat(k); m.position = pos; m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m); return m

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = pos; parent.add_child(n); return n

func _ready() -> void:
	var Z := PI / 2
	var root := self
	# bolted base plate (static, not part of the bump)
	_mi(root, _box("steel", Vector3(1.0, 0.1, 0.8)), "steel", Vector3(0, 0.05, 0))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_mi(root, _cyl(0.05, 0.05, 6), "chrome", Vector3(c.x * 0.42, 0.12, c.y * 0.32))
	_body = _pivot(root, Vector3(0, 0.1, 0))
	# the cabinet: hazard foot, painted shell, dark cap
	_mi(_body, _box("hazard", Vector3(0.82, 0.12, 0.6)), "hazard", Vector3(0, 0.06, 0))
	_mi(_body, _box("housing", Vector3(0.76, 0.7, 0.54)), "housing", Vector3(0, 0.47, 0))
	_mi(_body, _box("housing_dark", Vector3(0.84, 0.09, 0.62)), "housing_dark", Vector3(0, 0.86, 0))
	for sx in [-1, 1]:        # corner ribs
		_mi(_body, _box("steel", Vector3(0.05, 0.7, 0.05)), "steel", Vector3(sx * 0.395, 0.47, 0.27))
		_mi(_body, _box("steel", Vector3(0.05, 0.7, 0.05)), "steel", Vector3(sx * 0.395, 0.47, -0.27))
	# lamp post (the lamp sphere itself is switch_target's), vent stub
	_mi(_body, _cyl(0.04, 0.35, 8), "steel", Vector3(0, 1.09, 0))
	_mi(_body, _cyl(0.1, 0.05, 10), "steel", Vector3(0, 0.93, 0))
	_mi(_body, _cyl(0.05, 0.22, 8), "steel", Vector3(-0.28, 1.0, -0.1))
	_mi(_body, _cyl(0.075, 0.04, 8), "steel", Vector3(-0.28, 1.12, -0.1))
	# face plate with four bolts, dial, gear well
	var fz := 0.27
	_mi(_body, _box("steel", Vector3(0.66, 0.6, 0.03)), "housing_dark", Vector3(0, 0.45, fz + 0.01))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_mi(_body, _cyl(0.025, 0.03, 6), "chrome", Vector3(c.x * 0.3, 0.45 + c.y * 0.27, fz + 0.035), Vector3(Z, 0, 0))
	var dial := _pivot(_body, Vector3(-0.2, 0.66, fz + 0.03))
	_mi(dial, _cyl(0.11, 0.03, 14), "chrome", Vector3.ZERO, Vector3(Z, 0, 0))
	_mi(dial, _cyl(0.09, 0.03, 14), "face", Vector3(0, 0, 0.005), Vector3(Z, 0, 0))
	_mi(dial, _box("red", Vector3(0.035, 0.012, 0.01)), "red", Vector3(-0.058, -0.03, 0.022), Vector3(0, 0, -0.9))
	_mi(dial, _box("green", Vector3(0.035, 0.012, 0.01)), "green", Vector3(0.058, -0.03, 0.022), Vector3(0, 0, 0.9))
	_needle = _pivot(dial, Vector3(0, -0.03, 0.025))
	_mi(_needle, _box("needle", Vector3(0.012, 0.075, 0.008)), "needle", Vector3(0, 0.035, 0))
	_mi(_needle, _cyl(0.014, 0.012, 6), "chrome", Vector3.ZERO, Vector3(Z, 0, 0))
	var gc := Vector3(0.0, 0.4, fz + 0.03)
	_mi(_body, _cyl(0.25, 0.03, 18), "well", gc + Vector3(0.0, 0.0, 0.0), Vector3(Z, 0, 0))
	_mi(_body, _cyl(0.265, 0.02, 18), "chrome", gc + Vector3(0.0, 0.0, -0.012), Vector3(Z, 0, 0))
	_pinion = _pivot(_body, gc + Vector3(0.17, 0.02, 0.03))
	_mi(_pinion, gear_mesh(5, 0.055, 0.085, 0.05), "gear_dark", Vector3.ZERO)
	_mi(_pinion, _cyl(0.025, 0.07, 6), "chrome", Vector3(0, 0, 0.02), Vector3(Z, 0, 0))
	_big = _pivot(_body, gc + Vector3(-0.05, -0.02, 0.04))
	_mi(_big, gear_mesh(12, 0.17, 0.215, 0.06), "brass", Vector3.ZERO)
	_mi(_big, _cyl(0.07, 0.07, 10), "gear_dark", Vector3(0, 0, 0.02), Vector3(Z, 0, 0))
	for i in 4:             # spoke holes read as dark dots
		var a := i * Z + PI / 4
		_mi(_big, _cyl(0.028, 0.065, 6), "well", Vector3(cos(a), sin(a), 0) * 0.115 + Vector3(0, 0, 0.004), Vector3(Z, 0, 0))
	# the crank itself: axle, arm with counterweight, rubber grip, end cap
	var ax := _pivot(_body, gc + Vector3(-0.05, -0.02, 0.0))
	_mi(ax, _cyl(0.03, 0.34, 8), "chrome", Vector3(0, 0, 0.19), Vector3(Z, 0, 0))
	_crank = _pivot(ax, Vector3(0, 0, 0.34))
	_mi(_crank, _cyl(0.065, 0.05, 10), "chrome", Vector3.ZERO, Vector3(Z, 0, 0))
	_mi(_crank, _box("steel", Vector3(0.075, 0.38, 0.035)), "brass", Vector3(0, 0.15, 0))
	_mi(_crank, _box("steel", Vector3(0.1, 0.1, 0.035)), "gear_dark", Vector3(0, -0.1, 0))
	_mi(_crank, _cyl(0.04, 0.2, 10), "grip", Vector3(0, 0.3, 0.1), Vector3(Z, 0, 0))
	_mi(_crank, _ball(0.05), "chrome", Vector3(0, 0.3, 0.21))
	_crank.rotation.z = 2.3
	_apply(0.0)
	_needle.rotation.z = 0.95
	set_process(true)

func _apply(a: float) -> void:
	turn = a
	_crank.rotation.z = 2.3 - a
	_big.rotation.z = -a
	_pinion.rotation.z = a * 12.0 / 5.0 + 0.3

## the switch has been thrown: spin the handle, drive the gears, swing the dial, ratchet and bump
func thrown() -> void:
	_thrown = true
	var tw := create_tween()
	tw.tween_method(_apply, 0.0, TAU * 1.75, 0.95).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var nt := create_tween()
	nt.tween_property(_needle, "rotation:z", -0.9, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var bt := create_tween()
	bt.tween_property(_body, "scale", Vector3(1.03, 0.96, 1.03), 0.06)
	bt.tween_property(_body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ct := create_tween()
	for i in 7:
		ct.tween_interval(0.06 + i * 0.03)
		ct.tween_callback(_click)

func _click() -> void:
	if is_inside_tree() and Snd.has_sound("mast_relay_click"): Snd.at("mast_relay_click", global_position + Vector3(0, 0.9, 0), -11.0, 0.12)

func _process(dt: float) -> void:
	if _thrown: set_process(false); return
	_t += dt
	_crank.rotation.z = 2.3 + sin(_t * 1.7) * 0.05      # idle: the handle rocks a hair, begging to be turned
