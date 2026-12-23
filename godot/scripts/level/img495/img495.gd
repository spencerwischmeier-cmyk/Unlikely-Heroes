extends Node
## img495: three image-quality gaps on the PC (Forward+; phones and browsers unchanged). `--no-img495` turns it all off
## (single parts: --no-img495-shadows, --no-img495-lines, --no-img495-tex); `--img495-log` prints what was done;
## `--img495-force` runs it on the compatibility renderer for stills. Numbers and stills: manager/img495/report.md.
##  - SHADOWS  the dressing of env361 to env477 is batched with shadows off, so its crates, awnings, tarps, ducts and
##             pipes sat on lit walls and decks with no shadow. Each batch gets one shadows-only copy per mesh holding
##             only the pieces big enough to notice and not lying flat on a surface (cast(), called by CBatch.flush).
##  - LINES    aa280 keeps thin straight pieces at least a pixel wide, but only single MeshInstance3Ds: pipes, rods and
##             rails batched in MultiMeshes, and the long built cables, broke into dashes past 15 to 60 m.
##             img495_line.gdshader does the same per instance. It is set on the RenderingServer only, so scripts that
##             read a piece's material (hit surfaces, colour passes) still see the original.
##  - TEXTURES the windows, awning stripes and tin sheets env361's kit paints in code were 48x72 / 64x8 / 32x8 pixels:
##             soft smears up close. tex_k() has them painted four times finer.
const Device := preload("res://scripts/device.gd")
const G993 := preload("res://scripts/level/g993/g993.gd")      # puddles and glass keep the sky
const LINE: Shader = preload("res://scripts/level/img495/img495_line.gdshader")
const CABLES := ["Life147Cables", "L47_cables", "MastCables"]
const SKIP := ["SkyWorld", "Below84", "Panic"]     # far scenery and scripted traffic

static var _args := OS.get_cmdline_user_args()
static var ON := not _args.has("--no-img495")
static var log_on := _args.has("--img495-log")
static var stats := {"shadow_batches": 0, "shadow_pieces": 0, "shadow_tris": 0}

static func wanted(part: String) -> bool:
	if not ON or _args.has("--no-img495-" + part): return false
	if _args.has("--img495-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

# ------------------------------------------------------------------ textures
## how many times finer the kit paints its small code-made textures
static func tex_k() -> int:
	return 4 if wanted("tex") else 1

# ------------------------------------------------------------------ shadows
static var _two: ShaderMaterial
const TWO := "shader_type spatial;\nrender_mode cull_disabled;\nvoid vertex() { VERTEX += NORMAL * 0.0001; }"     # (moves its vertices so it keeps its own shadow pass: gl_compatibility draws a plain two-sided material's shadow one-sided)

## shadows-only copies of a CBatch's bigger pieces (B: the batch about to flush, in world space, under `host`)
static func cast(host: Node3D, B, vis_end: float) -> void:
	if not wanted("shadows") or not host.is_inside_tree() or String(host.name).ends_with("_sky"): return     # (far islets: past the sun shadow)
	var space := host.get_world_3d().direct_space_state
	var by := {}         # mesh id + sides -> [mesh, two-sided, [transforms]]
	for k in B.xfs:
		var sm := B.mats[k] as StandardMaterial3D
		if sm == null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
		var mesh: Mesh = B.meshes[k]
		var ab := mesh.get_aabb()
		var two := sm.cull_mode != BaseMaterial3D.CULL_BACK
		var key := "%d%s" % [mesh.get_instance_id(), two]
		for x: Transform3D in B.xfs[k]:
			if not _casts(space, ab, x): continue
			if not by.has(key): by[key] = [mesh, two, []]
			by[key][2].append(x)
	for key in by:
		var a: Array = by[key][2]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = by[key][0]; mm.instance_count = a.size()
		for i in a.size(): mm.set_instance_transform(i, a[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "Img495Shadow"
		if by[key][1]:
			if _two == null: _two = ShaderMaterial.new(); _two.shader = Shader.new(); _two.shader.code = TWO
			mi.material_override = _two
		mi.set_meta("xforms", a)              # look272 hides a Depot 7 container's pieces by it: the shadow goes with them
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 8.0
		host.add_child(mi, true)
		stats.shadow_batches += 1; stats.shadow_pieces += a.size()
		stats.shadow_tris += a.size() * mm.mesh.get_faces().size() / 3 if log_on else 0

## big enough to notice (a 0.25 x 0.5 m piece, or a pipe 9 cm by 1 m), and not a panel lying flat on a wall or floor
static func _casts(space: PhysicsDirectSpaceState3D, ab: AABB, x: Transform3D) -> bool:
	var b := x.basis
	var len := [ab.size.x * b.x.length(), ab.size.y * b.y.length(), ab.size.z * b.z.length()]
	var s := len.duplicate(); s.sort()
	if not ((s[1] >= 0.25 and s[2] >= 0.5) or (s[1] >= 0.09 and s[2] >= 1.0)): return false
	if s[0] >= 0.06: return true
	var ax := len.find(s[0])
	var n := b[ax]
	if ab.size[ax] < 1e-4 or n.length() < 1e-4: n = b[(ax + 1) % 3].cross(b[(ax + 2) % 3])
	n = n.normalized() * 0.15
	var c := x * ab.get_center()
	for d in [n, -n]:
		var q := PhysicsRayQueryParameters3D.create(c, c + d, 1)
		q.hit_from_inside = true
		if not space.intersect_ray(q).is_empty(): return false
	return true

# ------------------------------------------------------------------ lines
var _keep: Array = []       # the line materials (the RenderingServer only holds their RIDs)
var _copies := {}           # "material id | mesh id" -> ShaderMaterial
var _t := 0.0
var n_lines := 0
var n_nodes := 0
var skipped := {}
var other: Array = []    # thin batches the line shader can't draw (textured, or with a shader of their own): img497 holds those
var taken := {}          # instance id -> the line material it is drawn with

func _ready() -> void:
	if not wanted("lines"): set_process(false)

## once pop222 has swapped in its fading copies (it starts after pc126 and the batcher are done)
func _process(dt: float) -> void:
	_t += dt
	var p := get_parent().get_node_or_null("Pop222")
	if _t < 6.0 or (p != null and p.is_processing() and _t < 200.0): return
	set_process(false)
	var ts := Time.get_ticks_usec()
	for c in get_parent().get_children():
		if not is_instance_valid(c): continue
		if SKIP.has(String(c.name)): continue
		if c is GeometryInstance3D: _line(c); G993.take(c)
		for g in c.find_children("*", "GeometryInstance3D", true, false):
			if preload("res://scripts/level/load498/load498.gd").due(ts):      # load498: a few ms a frame
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				ts = Time.get_ticks_usec()
			if is_instance_valid(g): _line(g); G993.take(g)
	var i497 := get_parent().get_node_or_null("Img497")
	if i497: i497.rails(self)
	other.clear()
	if log_on: print("[img495] lines: %d thin pieces in %d batches and cables, %d materials; left alone %s; shadows %s" % [n_lines, n_nodes, _keep.size(), skipped, stats])

func _line(g: GeometryInstance3D) -> void:
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var mesh: Mesh = null
	var n := 0
	var tube := 0.0
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh == null or not (mesh is BoxMesh or mesh is CylinderMesh or mesh is CapsuleMesh): return
		n = _thin(g as MultiMeshInstance3D, mesh.get_aabb())
		if n == 0: return
	elif g is MeshInstance3D and (CABLES.has(String(g.name)) or String(g.name).begins_with("MastCable")):      # i656: a mesh a cable
		mesh = (g as MeshInstance3D).mesh
		if mesh == null or mesh.get_surface_count() != 1: return
		tube = _tube_r(mesh); n = 1
		if tube <= 0.0: return
	else: return
	var src: Material = g.material_override
	if src == null: src = mesh.surface_get_material(0)
	var m: ShaderMaterial = null
	if tube > 0.0 and src is ShaderMaterial: m = _cable_copy(src, tube)
	elif src is StandardMaterial3D: m = _shared_copy(src, mesh, tube)
	if m == null:
		var why := "own shader" if src is ShaderMaterial else "textured or see-through"
		skipped[why] = int(skipped.get(why, 0)) + n; other.append(g); return
	RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid())
	preload("res://scripts/level/o631/o631_rs.gd").tell(g, m)
	taken[g.get_instance_id()] = m      # (img496 draws these with its own shader, keeping them a pixel wide)
	n_lines += n; n_nodes += 1

static func _thin(g: MultiMeshInstance3D, ab: AABB) -> int:
	var xs = g.get_meta("xforms") if g.has_meta("xforms") else null
	var mm := g.multimesh
	var gs := g.global_transform.basis
	var n := 0
	for i in (xs.size() if xs is Array else mm.instance_count):
		var b: Basis = gs * ((xs[i] if xs is Array else mm.get_instance_transform(i)) as Transform3D).basis
		var e := [ab.size.x * b.x.length(), ab.size.y * b.y.length(), ab.size.z * b.z.length()]; e.sort()
		if e[1] > 0.0 and e[1] <= 0.15 and e[2] >= e[1] * 8.0: n += 1
	return n

func _shared_copy(s: StandardMaterial3D, mesh: Mesh, tube: float) -> ShaderMaterial:
	var key := "%d|%d" % [s.get_instance_id(), mesh.get_instance_id()]
	if not _copies.has(key):
		_copies[key] = thin_copy(s, mesh.get_aabb(), tube)
		if _copies[key]: _keep.append(_copies[key])
	return _copies[key]

## the line shader with a flat opaque StandardMaterial3D's values (null: it has something the line shader doesn't draw)
static func thin_copy(s: StandardMaterial3D, ab := AABB(-Vector3.ONE * 0.5, Vector3.ONE), tube := 0.0) -> ShaderMaterial:
	var fade := s.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL \
		or (s.cull_mode != BaseMaterial3D.CULL_BACK and tube <= 0.0) or s.albedo_texture or s.emission_enabled or s.normal_enabled or s.rim_enabled \
		or s.clearcoat_enabled or s.backlight_enabled or s.roughness_texture or s.metallic_texture or s.detail_enabled or s.ao_enabled \
		or s.anisotropy_enabled or s.heightmap_enabled or s.subsurf_scatter_enabled or s.grow or s.next_pass != null or s.stencil_mode != BaseMaterial3D.STENCIL_MODE_DISABLED \
		or s.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or s.diffuse_mode != BaseMaterial3D.DIFFUSE_BURLEY or s.specular_mode != BaseMaterial3D.SPECULAR_SCHLICK_GGX \
		or not (fade or s.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED): return null
	var m := ShaderMaterial.new(); m.shader = LINE
	m.render_priority = s.render_priority
	m.set_shader_parameter("albedo", s.albedo_color)
	m.set_shader_parameter("vcol", 1.0 if s.vertex_color_use_as_albedo else 0.0)
	m.set_shader_parameter("vcol_srgb", 1.0 if s.vertex_color_is_srgb else 0.0)
	m.set_shader_parameter("rough", s.roughness); m.set_shader_parameter("metal", s.metallic); m.set_shader_parameter("spec", s.metallic_specular)
	if fade: m.set_shader_parameter("p222_fade", Vector2(s.distance_fade_max_distance, s.distance_fade_min_distance))
	m.set_shader_parameter("size", ab.size); m.set_shader_parameter("mid", ab.get_center()); m.set_shader_parameter("tube", tube)
	return m

## a swaying cable's own shader, widened along its normals after the sway
func _cable_copy(src: ShaderMaterial, tube: float) -> ShaderMaterial:
	if src.shader == null: return null
	var code := src.shader.code
	var at := code.find("void vertex()")
	if at < 0: return null
	var end := -1
	var depth := 0
	for i in range(code.find("{", at), code.length()):
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0: end = i; break
	if end < 0: return null
	code = code.substr(0, end) + """
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) {   // img495: at least a pixel wide
		float img_z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
		VERTEX += NORMAL * clamp(img_z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) - %f, 0.0, %f);
	}
""" % [tube, tube * 7.0] + code.substr(end)
	var sh := preload("res://scripts/level/o618/once618.gd").of(code)      # one shader for the same text (o694: the warm-up draws this very one)
	var m := src.duplicate() as ShaderMaterial
	m.shader = sh
	for u in src.shader.get_shader_uniform_list(): m.set_shader_parameter(u.name, src.get_shader_parameter(u.name))
	_keep.append(m)
	return m

## radius of a built cable: the short edge of its long triangles is a side of the ring (about the radius for 6 sides)
static func _tube_r(mesh: Mesh) -> float:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n := ix.size() if ix.size() else v.size()
	var s := []
	for t in range(0, n / 3, maxi(1, n / 3 / 200)):
		var p := v[ix[t * 3] if ix.size() else t * 3]; var q := v[ix[t * 3 + 1] if ix.size() else t * 3 + 1]; var r := v[ix[t * 3 + 2] if ix.size() else t * 3 + 2]
		var e := minf(p.distance_to(q), minf(q.distance_to(r), r.distance_to(p)))
		if e > 1e-4: s.append(e)
	s.sort()
	var m: float = s[s.size() / 2] if s.size() else 0.0
	return m / 1.1 if m < 0.2 else 0.0
