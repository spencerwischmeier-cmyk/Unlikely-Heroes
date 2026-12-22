extends RefCounted
## turb563 (`--no-turb563` leaves it out): the dock wind turbines and the structure dressing at the Signal Mast and
## Piers B and C (look47/look47.gd). The red and white blade tips hung in the air a metre beyond the blades' ends (the
## model's blades are 1.5 m long, the tips sat at 2.9 m). On PC the blades now reach out to them: a tapered, pitched
## blade over the old short one, its painted tip part of it. On other tiers the tips move in onto the short blades.
## PC only as well: the foot collar is a round flange with bolts, the pier legs are I-beams with plated collars, the
## aviation posts stand on bolted feet with rounder lamps, the wind meters have real cups. Same places and colours;
## nothing here collides.

static var FIX: bool = not OS.get_cmdline_user_args().has("--no-turb563")
static var ON: bool = FIX and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _kept := {}

static func _keep(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		_kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("t563 " + key, func() -> Mesh: var st := J535._tool(); make.call(st); st.index(); return st.commit())   # load614: kept on disk
	return _kept[key]

# ---------------------------------------------------------------- the turbine
## Blade `tip` (a box look47 put at 2.9 m along blade angle `a`) of `rotor`.
static func blade(rotor: Node3D, tip: MeshInstance3D, a: float) -> void:
	if not FIX: return
	if not ON:
		tip.position = Vector3(sin(a) * -1.28, cos(a) * 1.28, 0.0); tip.scale = Vector3(0.44, 0.42, 0.16)
		return
	tip.mesh = _keep("tip", _blade.bind(2.45, 3.35)); tip.scale = Vector3.ONE; tip.position = Vector3.ZERO
	var b := MeshInstance3D.new(); b.mesh = _keep("blade", _blade.bind(0.3, 2.45)); b.rotation.z = a
	b.material_override = rotor.get_meta("cloth563") if rotor.has_meta("cloth563") else _strip(rotor)
	rotor.set_meta("cloth563", b.material_override); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	rotor.add_child(b)

## The hub and rods alone, without the short sails (their corners would poke through); returns the sails' cream paint.
static func _strip(rotor: Node3D) -> Material:
	var r := rotor as MeshInstance3D
	if r == null or r.mesh == null or r.mesh.get_surface_count() < 2: return _cloth(rotor)
	var cloth := _cloth(rotor); var hub := r.get_active_material(0)
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.mesh.surface_get_arrays(0)); m.surface_set_material(0, hub)
	r.mesh = m
	return cloth

## the short blades' own cream paint
static func _cloth(rotor: Node3D) -> Material:
	var r := rotor as MeshInstance3D
	if r != null and r.mesh != null and r.mesh.get_surface_count() > 1:
		var m := r.get_active_material(1)
		if m != null: return m
	return preload("res://scripts/mats.gd").std(Color(0.94, 0.9, 0.8), 0.0, 0.8)

## The blade between two distances from the hub: [r, half chord, half thickness, pitch].
const LINE := [[0.3, 0.1, 0.09, 0.0], [0.42, 0.26, 0.15, 0.0], [0.75, 0.34, 0.165, 0.0], [1.5, 0.33, 0.15, 0.0], [2.0, 0.275, 0.095, 0.08], [2.45, 0.225, 0.065, 0.14], [2.9, 0.18, 0.05, 0.17], [3.2, 0.14, 0.035, 0.19], [3.32, 0.085, 0.02, 0.2], [3.35, 0.0, 0.0, 0.2]]
static func _blade(st: SurfaceTool, from: float, to: float) -> void:
	const N := 16
	var rows := []
	for l: Array in LINE:
		if l[0] < from - 0.001 or l[0] > to + 0.001: continue
		var row := []
		for i in N + 1:
			var t := TAU * i / N; var c := cos(t); var s := sin(t)
			var p := Vector2(c * l[1], s * l[2] * (1.0 - 0.25 * c)).rotated(l[3])          # fuller towards one edge, like a wing
			var n := Vector2(c * l[2], s * l[1]).rotated(l[3]).normalized() if l[1] > 0.0 else Vector2.ZERO
			row.append([Vector3(p.x, l[0], p.y - 0.02), Vector3(n.x, 0.06 if l[1] > 0.0 else 1.0, n.y).normalized(), Vector2(float(i) / N, l[0])])
		rows.append(row)
	for j in rows.size() - 1:
		for i in N:
			var q := [rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1]]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[k][1]); st.set_uv(q[k][2]); st.add_vertex(q[k][0])

## The collar round the tower's foot: 0.7 high about its middle, 1.05 wide at the bottom.
static func collar(mi: MeshInstance3D) -> void:
	if ON: mi.mesh = _keep("collar", _collar)
static func _collar(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.35), Vector2(0.86, 0.35), Vector2(0.9, 0.33), Vector2(0.92, 0.29), Vector2(0.94, -0.18), Vector2(0.98, -0.2), Vector2(1.1, -0.2), Vector2(1.13, -0.22), Vector2(1.14, -0.25), Vector2(1.14, -0.35), Vector2(0.7, -0.35)]))
	for i in 12:
		var a := TAU * (i + 0.5) / 12; J535._bolt(st, Vector3(cos(a) * 1.05, -0.2, sin(a) * 1.05), 0.04, 0.035, Vector3.UP)

# ---------------------------------------------------------------- look47's kit
## The unit shapes the batches are made of: rounder rods and balls.
static func units(cyl: CylinderMesh) -> void:
	if ON: cyl.radial_segments = 16

## The kind of piece a batch uses in place of `kind`, and its mesh.
static func leg(t: float, mat: String) -> String: return "ibeam" if ON and t >= 0.3 and mat == "steel" else "box"
static func foot() -> String: return "foot" if ON else "box"
static func lamp(r: float) -> String: return "lamp" if ON and r >= 0.08 else "sph"
static func mesh(kind: String) -> Mesh:
	match kind:
		"ibeam": return _keep("ibeam", _ibeam)
		"foot": return _keep("foot", _foot)
		"lamp":
			if not _kept.has("lamp"):
				var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 20; s.rings = 10; _kept["lamp"] = s
			return _kept["lamp"]
	return null

## One metre long along Y, 1 x 1 across (scaled to the leg).
static func _ibeam(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]: J535._box(st, Vector3(1.0, 1.0, 0.16), Vector3(0, 0, 0.42 * s), 0.0005)
	J535._box(st, Vector3(0.14, 1.0, 0.7), Vector3.ZERO, 0.0005)

## A 1 x 1 x 1 stand-in for the posts' square plate (scaled 0.34 wide, 0.1 high): a thin plate, a boss and four bolts.
static func _foot(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0.0, 0.5), Vector2(0.29, 0.5), Vector2(0.32, 0.4), Vector2(0.34, -0.1), Vector2(0.5, -0.12), Vector2(0.53, -0.2), Vector2(0.53, -0.5), Vector2(0, -0.5)]))
	for i in 4:
		var a := TAU * (i + 0.5) / 4; J535._put(st, K511.tube(0.05, 0.05, 0.3), Vector3(cos(a) * 0.43, -0.02, sin(a) * 0.43))

## The wind meter's cup: a half shell, open to the side it turns away from.
static func cup(mi: MeshInstance3D, a: float) -> void:
	if not ON: return
	mi.mesh = _keep("cup", _cup); mi.scale = Vector3.ONE; mi.rotation = Vector3(PI / 2, -a, 0)
	mi.basis = Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI / 2)
static func _cup(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.075), Vector2(0.035, 0.07), Vector2(0.062, 0.045), Vector2(0.075, 0.0), Vector2(0.079, -0.004), Vector2(0.076, -0.008), Vector2(0.068, 0.0), Vector2(0.055, 0.038), Vector2(0.03, 0.06), Vector2(0, 0.064)]))
