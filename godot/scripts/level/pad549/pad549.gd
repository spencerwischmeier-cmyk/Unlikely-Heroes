extends RefCounted
## pad549 (`--no-pad549` = off; PC only, nothing changes on phones or the web): the hoppers under the four small landing pads, two by the
## mast (models/mastkit/ms_yard_pad.glb) and two at the Crane Yard (models/yardkit/yd_pad.glb), and the pair under the mast's office
## (models/mastkit/ms_office.glb). Each was built upside down: 5 to 7 m wide at the bottom with its point against the deck, so a big plain pyramid hung there.
## It is turned over, wide under the deck and tapering into the clouds like the islands' undersides, and its paint shows riveted plates,
## corner angles, a stiffening band and grime. Same place and colour; the deck, rails and colliders are untouched.
## Called from routes_look.gd kit() with the names the surfaces had in the model.
const Device := preload("res://scripts/device.gd")
# model -> [its hopper's surface, the hopper's middle (x is mirrored: the office has one on each side)]
const PADS := { "ms_yard_pad.glb": ["k_paint_22314f", Vector2.ZERO], "yd_pad.glb": ["k_paint_2b3446", Vector2.ZERO],
	"ms_office.glb": ["k_paint_22314f", Vector2(2.3, -2.5)] }
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad549")

static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	var pad: Array = PADS.get(path.get_file(), [])
	if not ON or pad.is_empty() or Device.tier() != "pc" or Device.lite(): return
	var hop: String = pad[0]; var mid: Vector2 = pad[1]
	var at := names.find(hop)
	if at < 0 or at >= am.get_surface_count(): return
	var parts := []
	for i in am.get_surface_count(): parts.append([am.surface_get_arrays(i), am.surface_get_material(i)])
	var a: Array = parts[at][0]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var box := AABB(vs[0], Vector3.ZERO)
	for v in vs: box = box.expand(v)
	var top := box.end.y; var low := box.position.y; var up := 0.0; var down := 0.0
	for v in vs:
		if v.y > top - 0.1: up = maxf(up, absf(v.z - mid.y))
		elif v.y < low + 0.1: down = maxf(down, absf(v.z - mid.y))
	if up > down: return                             # the model has been put right
	for j in vs.size():                              # half a turn about x, so the faces still look outward
		vs[j] = Vector3(vs[j].x, top + low - vs[j].y, 2.0 * mid.y - vs[j].z)
		ns[j] = Vector3(ns[j].x, -ns[j].y, -ns[j].z)
	a[Mesh.ARRAY_VERTEX] = vs; a[Mesh.ARRAY_NORMAL] = ns; a[Mesh.ARRAY_TANGENT] = null
	var c := Color(hop.get_slice("_", 2))
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/pad549/pad549.gdshader")
	m.resource_name = hop
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("base", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("top", top); m.set_shader_parameter("low", low)
	m.set_shader_parameter("wide", down); m.set_shader_parameter("narrow", up)
	parts[at][1] = m
	am.clear_surfaces()
	for q in parts:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[0]); am.surface_set_material(am.get_surface_count() - 1, q[1])
