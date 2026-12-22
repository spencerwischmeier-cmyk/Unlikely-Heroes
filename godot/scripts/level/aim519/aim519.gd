extends RefCounted
## aim519 (`--no-aim519` leaves it out; PC only): the lines and rings that say where a hit will land.
##   - aim lines (a hornet's shot, the Crane Bot's rivet fan) were six-sided rods 4 to 5 cm wide that broke up at range;
##     now a smooth beam with a soft edge (shaders/aim519.gdshader), as wide as before.
##   - the ring where the Crane Bot's magnet will land, the inner ring when it slams twice, and the dark ring under
##     them were squashed hoops with 40 and 48 corners; now flat, round, with a crisp line on both edges.
## Same places, sizes, colours and timing: the owners still set colour and opacity on their own materials.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-aim519") and preload("res://scripts/device.gd").tier() == "pc" and _room()

## f666 (`--no-f666`): each beam keeps its colour in a per-instance shader value. The OpenGL renderer (a PC with no Vulkan falls back to it)
## has room for about 250 pieces with such values, the level's steel and ground use them all up, and a beam that gets none isn't drawn at all:
## the rivet fan showed only the dark lines behind it. There the plain rods stay. Forward+ has room for 4096 (the level uses about 930).
static func _room() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility" or OS.get_cmdline_user_args().has("--no-f666")
const SEG := 128
static var _beam: ShaderMaterial

## A line whose rod mesh is built; call tint() whenever its colour is set.
static func line(mi: MeshInstance3D) -> void:
	if not ON: return
	if _beam == null: _beam = ShaderMaterial.new(); _beam.shader = load("res://shaders/aim519.gdshader")
	(mi.mesh as CylinderMesh).radial_segments = 12
	mi.material_override = _beam

static func tint(mi: MeshInstance3D, src: StandardMaterial3D) -> void:
	if ON: mi.set_instance_shader_parameter("tint", src.albedo_color)

## The slam ring between two radii. `mat` keeps its colour and opacity; the ring's own strength is in its vertices.
static func ring(mi: MeshInstance3D, mat: StandardMaterial3D, r0: float, r1: float) -> void:
	if not ON: return
	var e := 0.055      # the line on each edge
	mi.mesh = _flat([[r0, 1.0], [r0 + e, 1.0], [r0 + e + 0.01, 0.86], [r1 - e - 0.01, 0.86], [r1 - e, 1.0], [r1, 1.0]])
	mat.vertex_color_use_as_albedo = true

## The dark ring under it: solid beneath the red, fading out to both sides.
static func ink(mi: MeshInstance3D, mat: StandardMaterial3D, r0: float, r1: float) -> void:
	if not ON: return
	var w := (r1 - r0) * 0.13
	mi.mesh = _flat([[r0, 0.0], [r0 + w, 1.0], [r1 - w, 1.0], [r1, 0.0]])
	mat.vertex_color_use_as_albedo = true

## A flat ring facing up, from [radius, opacity] steps, inside to outside.
static func _flat(steps: Array) -> ArrayMesh:
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	var k := steps.size()
	for i in SEG + 1:
		var d := Vector3(cos(TAU * i / SEG), 0, sin(TAU * i / SEG))
		for s in steps:
			v.append(d * float(s[0])); nr.append(Vector3.UP); c.append(Color(1, 1, 1, s[1]))
	for i in SEG:
		for j in k - 1:
			var a := i * k + j
			ix.append_array([a, a + 1, a + k, a + 1, a + k + 1, a + k])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
