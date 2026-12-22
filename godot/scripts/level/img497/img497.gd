extends Node
## img497: the far city and the far flocks hold still under TAA on the PC (Forward+; phones and browsers unchanged).
## `--no-img497` = off, `--img497-log` prints what was done, `--img497-force` runs it on the compatibility renderer for
## stills. Numbers and stills: manager/img497/report.md.
##  - LINES  img495 keeps thin batched pieces a pixel wide but leaves SkyWorld out, and that is where atmos496 and env402
##           hang their balcony rails, washing lines and posts, 100 to 400 m off: a third of a pixel, so they came and went
##           as the view moved. Same line shader, same rule.
##  - BIRDS  a far gull's wings are flat triangles seen edge-on, so a flock flickered between a few dots and nothing. The
##           wings get at least a pixel of height on screen; up close nothing changes.
##  - RAILS  img495's flat line shader can't draw a thin piece that has a texture or a shader of its own, so the mast's,
##           the terrace's and the yard's textured railings and the painted steel lattice still broke up. Textured ones are
##           drawn with img496's shader (no close-up layer unless img496 adds one); the others keep their own shader with
##           the same one-pixel rule added at the end of its vertex step.
## What moves is not the problem: a shader's TIME, INSTANCE_CUSTOM and MultiMesh transforms all reach TAA as motion
## (img497_bench.gd --mode=mv). Set on the RenderingServer only, as img495 does, so scripts still read the original.
const I495 := preload("res://scripts/level/img495/img495.gd")
const I496 := preload("res://scripts/level/img496/img496.gd")
const FAR := ["SkyWorld", "Below84"]      # img495 leaves these out
const TAIL := """
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = img495_thin(VERTEX, img497_size, img497_mid, MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
"""
const Device := preload("res://scripts/device.gd")
const BIRD_SIG := "float sp = 9.0 + INSTANCE_CUSTOM.y * 4.0;"

static var _args := OS.get_cmdline_user_args()
var taken := {}                  # instance id -> the material it is drawn with
var stats := {lines = 0, batches = 0, flocks = 0}
var rail_stats := {textured = 0, own_shader = 0, batches = 0, left = 0}
var _copies := {}                # "material id | mesh id" -> ShaderMaterial or null
var _birds := {}                 # shader material id -> ShaderMaterial
var _shaders := {}               # shader code hash -> Shader with the one-pixel rule
var _crisp: Node = null          # img496's shaders, whether or not img496 is on
var _far: Array = []             # [node, children when last swept]
var _t := 0.0

static func wanted() -> bool:
	if _args.has("--no-img497"): return false
	if _args.has("--img497-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

## after pop222 has swapped its fading copies in, as img495 waits; then only when something new hangs in the sky
func _process(dt: float) -> void:
	_t += dt
	if _t < 6.0: return
	_t = 4.0
	if _far.is_empty():
		var p := get_parent().get_node_or_null("Pop222")
		if p != null and p.is_processing(): return
		for n: String in FAR:
			var f := get_parent().get_node_or_null(n)
			if f: _far.append([f, -1])
		if _far.is_empty(): set_process(false); return
	for e: Array in _far:
		if e[0].get_child_count() == e[1]: continue
		e[1] = e[0].get_child_count()
		sweep(e[0])
		if _args.has("--img497-log"): print("[img497] %s swept, far pieces so far: %s" % [e[0].name, stats])

## img495 has just gone through the level: what its flat shader couldn't draw
func rails(i495: Node) -> void:
	for g: GeometryInstance3D in i495.other:
		var mm := g as MultiMeshInstance3D
		if mm == null: continue
		var mesh := mm.multimesh.mesh
		var src: Material = g.material_override if g.material_override else mesh.surface_get_material(0)
		var n := I495._thin(mm, mesh.get_aabb())
		var key := "%d|%d" % [src.get_instance_id(), mesh.get_instance_id()] if src else ""
		if src and not _copies.has(key): _copies[key] = _held_copy(src, mesh.get_aabb())
		if src == null or _copies[key] == null or mesh.get_surface_count() != 1:
			rail_stats.left += n
			if _args.has("--img497-log"): print("[img497] left alone: %d in %s, %s" % [n, g.get_parent().name, I496.odd(src) if src is StandardMaterial3D else str(src)])
			continue
		_use(mm, _copies[key])
		i495.taken[g.get_instance_id()] = _copies[key]          # (img496 may draw it too: it reads size and mid from here)
		rail_stats["textured" if src is StandardMaterial3D else "own_shader"] += n; rail_stats.batches += 1
	if _args.has("--img497-log"): print("[img497] railings and rods: %s, %d shaders" % [rail_stats, _shaders.size()])

func _held_copy(src: Material, ab: AABB) -> ShaderMaterial:
	var line := ShaderMaterial.new()
	if src is StandardMaterial3D:
		if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or not _drawable(src): return null
		line.shader = I495.LINE
		line.set_shader_parameter("size", ab.size); line.set_shader_parameter("mid", ab.get_center())
		if _crisp == null: _crisp = I496.new()
		return _crisp.plain(src, line)
	var sm := src as ShaderMaterial
	if sm == null or sm.shader == null or sm.shader.code.contains("ALPHA"): return null
	var sh := _thin_shader(sm.shader.code)
	if sh == null: return null
	var m := sm.duplicate() as ShaderMaterial
	m.shader = sh
	for u in sm.shader.get_shader_uniform_list(): m.set_shader_parameter(u.name, sm.get_shader_parameter(u.name))
	m.set_shader_parameter("img497_size", ab.size); m.set_shader_parameter("img497_mid", ab.get_center())
	return m

## can img496's shader draw this material as it is? wall90's grime (multiplied, same mapping, no mask) and object mapping
## are fine here; anything else img496 calls odd is not
static func _drawable(s: StandardMaterial3D) -> bool:
	if s.detail_enabled and (s.detail_blend_mode != BaseMaterial3D.BLEND_MODE_MUL or s.detail_uv_layer != BaseMaterial3D.DETAIL_UV_1 \
		or s.detail_mask != null or s.detail_albedo == null or not s.normal_enabled): return false
	if not s.detail_enabled and not (s.uv1_triplanar and not s.uv1_world_triplanar): return I496.odd(s) == ""
	var bare := s.duplicate() as StandardMaterial3D
	bare.detail_enabled = false; bare.uv1_world_triplanar = true
	return I496.odd(bare) == ""

## the same shader with img495's one-pixel rule at the end of vertex()
func _thin_shader(code: String) -> Shader:
	var h := code.hash()
	if _shaders.has(h): return _shaders[h]
	_shaders[h] = null
	var at := code.find("void vertex()")
	if at < 0 or code.contains("img495_thin") or code.substr(at).contains("MODELVIEW_MATRIX ="): return null
	var depth := 0
	for i in range(code.find("{", at), code.length()):
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0:
				var sh := Shader.new()
				sh.code = code.substr(0, at) + "uniform vec3 img497_size = vec3(0.0);\nuniform vec3 img497_mid = vec3(0.0);\n#include \"res://scripts/level/img495/img495_thin.gdshaderinc\"\n" + code.substr(at, i - at) + TAIL + code.substr(i)
				_shaders[h] = sh
				break
	return _shaders[h]

func _exit_tree() -> void:
	if _crisp: _crisp.free(); _crisp = null

func sweep(n: Node) -> void:
	if n is MultiMeshInstance3D and not taken.has(n.get_instance_id()): _take(n)
	for c in n.get_children(): sweep(c)

func _take(g: MultiMeshInstance3D) -> void:
	var mesh: Mesh = g.multimesh.mesh if g.multimesh else null
	if mesh == null: return
	var src: Material = g.material_override if g.material_override else mesh.surface_get_material(0)
	if src is ShaderMaterial and src.shader and src.shader.code.contains(BIRD_SIG):
		_use(g, _bird(src)); stats.flocks += 1
	elif src is StandardMaterial3D and (mesh is BoxMesh or mesh is CylinderMesh or mesh is CapsuleMesh):
		var n := I495._thin(g, mesh.get_aabb())
		if n == 0: return
		var key := "%d|%d" % [src.get_instance_id(), mesh.get_instance_id()]
		if not _copies.has(key): _copies[key] = I495.thin_copy(src, mesh.get_aabb())
		if _copies[key] == null: return
		_use(g, _copies[key]); stats.lines += n; stats.batches += 1

func _use(g: MultiMeshInstance3D, m: ShaderMaterial) -> void:
	RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid())
	taken[g.get_instance_id()] = m
	preload("res://scripts/level/o631/o631_rs.gd").tell(g, m)

func _bird(src: ShaderMaterial) -> ShaderMaterial:
	var id := src.get_instance_id()
	if not _birds.has(id):
		var sh := Shader.new()
		sh.code = src.shader.code.replace(BIRD_SIG, """if (abs(PROJECTION_MATRIX[2][3]) > 0.5) {   // img497: a pixel high, front edge up, back edge down
		float img_px = -2.0 * MODELVIEW_MATRIX[3].z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * length(MODEL_MATRIX[1].xyz));
		VERTEX.y += sign(VERTEX.z) * (1.0 - 0.8 * step(0.5, side)) * 0.6 * min(img_px, 0.35);
	}
	""" + BIRD_SIG)
		var m := src.duplicate() as ShaderMaterial
		m.shader = sh
		for u in src.shader.get_shader_uniform_list(): m.set_shader_parameter(u.name, src.get_shader_parameter(u.name))
		_birds[id] = m
	return _birds[id]
