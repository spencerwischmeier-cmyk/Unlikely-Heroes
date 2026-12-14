extends RefCounted
## foliage375: level 1's existing plants look full, not like cards (PC tier; phones and GL compat are untouched unless
## `--foliage375-force`). `--no-foliage375` leaves everything as it was. Nothing new is planted.
##   1. Two-sided cards lit from the wrong side. Godot flips a card's normal on its back face (cull_disabled), so the
##      grass tufts' straight-up normals pointed straight DOWN on every back-facing card (half of each tuft went dark),
##      and the leaf clumps' rounded "volume" normals pointed INTO the clump on back-facing cards (dark speckle). The
##      shaders now write the normal themselves, the same on both faces: leaf clumps keep their baked volume normal,
##      grass tufts get a rounded one (up, leaning out from the tuft's centre) instead of flat up.
##   2. Edge-on cards: a card seen edge-on is a hard line (grass tufts are three crossed cards). Blades and leaves now
##      thin out as their card turns edge-on to the camera (screen-space face normal), so no line is drawn.
##   3. Sameness: every leaf clump of a size tier is the same mesh, and many stood turned the same way, so neighbours
##      were copies. Each clump turns about its own up axis by a fixed hash of its position.
##   4. Flat bed rosettes: the gardens' leaf rosettes had every normal straight up (lit like the soil). Their normals
##      now lean out along each leaf.
## Shader edits are in place on the base resources, before anything draws or copies them (areas/aaa_foliage375.gd),
## with exact-text anchors that wind225, aa280 and sway300 don't touch. The rest runs from the late area file.
const LEAF := "res://shaders/leaf_clump.gdshader"
const GRASS := "res://shaders/grass_tuft.gdshader"
const TAG := "// foliage375"

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-foliage375"): return false
	return RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--foliage375-force")

static func log_on() -> bool:
	return OS.get_cmdline_user_args().has("--foliage375-log")

## [anchor, replacement] pairs; every anchor must be found exactly once or that shader is left alone
const LEAF_EDITS := [
	["varying vec3 wpos;", "varying vec3 wpos;\nvarying vec3 f375n;   " + TAG],
	["wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;", "wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\tf375n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;"],
	["float wid = leaf_width * (0.85 + 0.3 * fract(rnd * 7.3));", "float wid = leaf_width * (0.85 + 0.3 * fract(rnd * 7.3));\n\twid *= smoothstep(0.03, 0.15, abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)));"],
	["ALBEDO = c * ao;", "NORMAL = normalize(f375n);\n\tALBEDO = c * ao;"],
]
const GRASS_EDITS := [
	["varying vec3 org;", "varying vec3 org;\nvarying vec3 f375n;   " + TAG],
	["org = MODEL_MATRIX[3].xyz;", "org = MODEL_MATRIX[3].xyz;\n\tf375n = (MODELVIEW_MATRIX * vec4(normalize(vec3(VERTEX.x * (0.6 + 0.8 * UV.y), 1.0, VERTEX.z * (0.6 + 0.8 * UV.y))), 0.0)).xyz;"],
	["float w = 0.42 * (1.0 - pow(clamp(t, 0.0, 1.0), 1.4));", "float w = 0.42 * (1.0 - pow(clamp(t, 0.0, 1.0), 1.4));\n\tw *= smoothstep(0.05, 0.3, abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)));"],
	["ALBEDO = c;", "NORMAL = normalize(f375n);\n\tALBEDO = c;"],
]

## early: patch the two shader resources (load() hands every later user the same, patched resource)
static func patch_shaders() -> int:
	var n := 0
	for pair in [[LEAF, LEAF_EDITS], [GRASS, GRASS_EDITS]]:
		var sh: Shader = load(pair[0])
		if sh == null or sh.code.contains(TAG): continue
		var c := sh.code
		var ok := true
		for e in pair[1]:
			if c.count(e[0]) != 1: ok = false; break
		if not ok:
			push_warning("[foliage375] %s: anchor text changed, left alone" % pair[0])
			continue
		for e in pair[1]: c = c.replace(e[0], e[1])
		sh.code = c
		n += 1
	if log_on(): print("[foliage375] shaders patched: %d" % n)
	return n

## late: clump yaw + rosette normals (the grass is seeded a few physics frames later, but it only needs the shader)
static func run(L: Node) -> void:
	var t0 := Time.get_ticks_usec()
	var turned := 0; var ros := 0
	var rounded := {}
	for mmi in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: continue
		var m: Material = (mmi as MultiMeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.code.contains("float outer = info.x;"):
			turned += _turn(mm)
		elif _is_rosette(mm.mesh):
			if not rounded.has(mm.mesh): rounded[mm.mesh] = _rounded(mm.mesh)
			mm.mesh = rounded[mm.mesh]
			ros += mm.instance_count
	if log_on(): print("[foliage375] clumps turned %d, rosettes rounded %d (%d meshes), %.1f ms" % [turned, ros, rounded.size(), (Time.get_ticks_usec() - t0) / 1000.0])

static func _turn(mm: MultiMesh) -> int:
	for i in mm.instance_count:
		var xf := mm.get_instance_transform(i)
		var o := xf.origin
		var h := hash(Vector3i(roundi(o.x * 20.0), roundi(o.y * 20.0), roundi(o.z * 20.0)))
		var a := float(h % 6283) / 1000.0
		xf.basis = xf.basis * Basis(Vector3.UP, a)       # about the clump's own up axis (its scale stays as it was)
		mm.set_instance_transform(i, xf)
	return mm.instance_count

## garden_kit._make_leaf_mesh: 5 leaves x 2 triangles, 30 vertices, every normal straight up
static func _is_rosette(mesh: Mesh) -> bool:
	if not (mesh is ArrayMesh) or mesh.get_surface_count() != 1: return false
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if v.size() != 30 or arr[Mesh.ARRAY_NORMAL] == null: return false
	for nr in (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array):
		if nr.y < 0.999: return false
	var ab := mesh.get_aabb()
	return ab.size.y > 0.1 and ab.size.y < 0.4 and maxf(ab.size.x, ab.size.z) > 0.5

static func _rounded(mesh: ArrayMesh) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nr := PackedVector3Array(); nr.resize(v.size())
	for i in v.size():
		var p := v[i]
		var out := Vector3(p.x, 0, p.z)
		nr[i] = (Vector3.UP + out.normalized() * minf(out.length() * 2.2, 0.75)).normalized() if out.length() > 0.001 else Vector3.UP
	arr[Mesh.ARRAY_NORMAL] = nr
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mesh.surface_get_material(0))
	return m
