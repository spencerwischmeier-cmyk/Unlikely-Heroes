extends RefCounted
## way521 (`--no-way521` leaves it out; PC only): the gold objective beacon was a flat yellow diamond over a square
## 24-corner hoop in a ten-sided light shaft. The diamond is now a cut stone whose faces catch the light as it turns, the
## hoop a round rail and the shaft round. Dodger's ping ring and trail dots are round too. Same places, sizes, colours,
## movement and timing, so nothing points anywhere new.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-way521") and preload("res://scripts/device.gd").tier() == "pc"
static var _mats: Array[ShaderMaterial] = []      # the stone's, the ring's
static var _gem: ArrayMesh

## A beacon's three pieces, just built (the beacons share the shaft and ring meshes).
static func beacon(shaft: MeshInstance3D, gem: MeshInstance3D, ring: MeshInstance3D) -> void:
	if not ON: return
	if _mats.is_empty():
		for e in [1.0, 0.0]:
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/way521.gdshader"); m.set_shader_parameter("edges", e); _mats.append(m)
		_gem = _stone(0.6, 0.85)
	(shaft.mesh as CylinderMesh).radial_segments = 48
	round_ring(ring.mesh)
	gem.mesh = _gem; gem.material_override = _mats[0]
	ring.material_override = _mats[1]

static func round_ring(t: TorusMesh) -> void:
	if ON: t.rings = 96; t.ring_segments = 12

static func round_ball(s: SphereMesh) -> void:
	if ON: s.radial_segments = 24; s.rings = 12

## The old marker's shape (two four-sided points on an upright belt) with flat faces. A corner's colour says how far it is
## from the face's edges, for the edge lines; the belt's diagonals get none.
static func _stone(r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := h * 0.42; var full := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1)]
	for i in 4:
		var a := Vector3(sin(TAU * i / 4), 0, cos(TAU * i / 4)) * r; var b := Vector3(sin(TAU * (i + 1) / 4), 0, cos(TAU * (i + 1) / 4)) * r
		var up := Vector3(0, m, 0)
		_face(st, [Vector3(0, h, 0), b + up, a + up], full)
		_face(st, [Vector3(0, -h, 0), a - up, b - up], full)
		_face(st, [a + up, b + up, b - up], [Color(1, 1, 0), Color(0, 1, 0), Color(0, 1, 1)])
		_face(st, [a + up, b - up, a - up], [Color(1, 0, 1), Color(0, 1, 1), Color(0, 0, 1)])
	return st.commit()

static func _face(st: SurfaceTool, p: Array, c: Array) -> void:
	st.set_normal((p[2] - p[0]).cross(p[1] - p[0]).normalized())
	for k in 3: st.set_color(c[k]); st.add_vertex(p[k])
