extends RefCounted
## g1076 (2026-12-23, PC only, `--no-g1076` = off): windows and glass, worst 5.
##  - market547's `Fit` hangs rust runs and grime on the drawn walls, windows included. on_pane() tells it where the wall is glass, and
##    the stain fades out there: the tram car, the junkyard's shack, the greenhouses and a market window had rust across their panes.
##  - rubber(): the tram car's and the gondolas' panes sit in dark rubber, not in a glowing pale blue rim (cab514).
##  - roof(): the small greenhouses' whole roof is glass; one slope and the corner panes were still tan board (g936 found some by hand).
##  - part(): the site office's window clear of the door; frames round the mast office's three bare panes (routes_look kit()).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1076") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g1076-log")

## is this what a window is made of?
static func glass(m: Material) -> bool:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return sh != null and (sh.resource_path.ends_with("/front502.gdshader") or sh.resource_path.ends_with("/greenhouse.gdshader") or sh.code.contains("uniform float glare"))
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return b.resource_name == "cx_glass" or (b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and b.albedo_texture == null and b.albedo_color.a < 0.6 and b.roughness < 0.15)
	return false

## the old plate behind a vehicle's window: only its rim shows, and it glowed pale blue round every pane (dashes, from afar).
## It is the rubber the glass sits in now
static var _rubber: StandardMaterial3D
static func rubber(old: Material) -> Material:
	if not ON: return old
	if _rubber == null:
		_rubber = StandardMaterial3D.new(); _rubber.resource_name = old.resource_name
		_rubber.albedo_color = Color(0.035, 0.038, 0.045); _rubber.roughness = 0.75
	return _rubber

## one material's part of a kit model, before anything reshapes it (routes_look.gd kit())
static func part(path: String, mat: String, st: SurfaceTool) -> SurfaceTool:
	if not ON: return st
	match path.get_file().get_basename() + " " + mat:
		"yd_site_office k_glow_ffd9a0", "yd_site_office k_paint_eee2c8": return _slide(st)
		"ms_office k_paint_24405e": return _frames(st)
	return st

## the site office upstairs: the left window and its frame stood 45 cm over the door. Into the free wall beside it
const DOOR_WINDOW := AABB(Vector3(-1.6, 3.5, 1.0), Vector3(1.6, 1.2, 0.5))
static func _slide(st: SurfaceTool) -> SurfaceTool:
	var a := st.commit_to_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n := 0
	for i in v.size():
		if DOOR_WINDOW.has_point(v[i]): v[i].x -= 0.55; n += 1
	if n == 0: push_warning("[g1076] the site office has changed, left as it is"); return st
	a[Mesh.ARRAY_VERTEX] = v
	return _tool(a)

## the mast office, back wall downstairs: three panes stood on the bare plates. The front's dark frame round each, and a sill
static func _frames(st: SurfaceTool) -> SurfaceTool:
	var a := st.commit_to_arrays()
	if a[Mesh.ARRAY_TEX_UV] != null or a[Mesh.ARRAY_COLOR] != null or a[Mesh.ARRAY_INDEX] == null: push_warning("[g1076] the mast office has changed, left as it is"); return st
	for x: float in [-3.0, 0.0, 3.0]:
		for s: float in [-1.0, 1.0]:
			_bar(a, Vector3(x + s * 0.745, 1.9, -4.75), Vector3(0.11, 1.0, 0.13))
			_bar(a, Vector3(x, 1.9 + s * 0.545, -4.75), Vector3(1.6, 0.11, 0.13))
		_bar(a, Vector3(x, 1.33, -4.78), Vector3(1.76, 0.05, 0.2))
	return _tool(a)

static func _tool(a: Array) -> SurfaceTool:
	var out := SurfaceTool.new(); out.create_from_arrays(a, Mesh.PRIMITIVE_TRIANGLES)
	return out

static func _bar(a: Array, at: Vector3, size: Vector3) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for ax in 3:
		var u := Vector3.ZERO; u[(ax + 1) % 3] = size[(ax + 1) % 3] * 0.5
		var w := Vector3.ZERO; w[(ax + 2) % 3] = size[(ax + 2) % 3] * 0.5
		for s: float in [-1.0, 1.0]:
			var f := Vector3.ZERO; f[ax] = s
			var o := at + f * size[ax] * 0.5; var k := v.size()
			v.append_array(PackedVector3Array([o - u - w, o + u - w, o + u + w, o - u + w])); n.append_array(PackedVector3Array([f, f, f, f]))
			ix.append_array(PackedInt32Array([k, k + 2, k + 1, k, k + 3, k + 2] if s > 0.0 else [k, k + 1, k + 2, k, k + 2, k + 3]))      # the front is clockwise
			if a[Mesh.ARRAY_TANGENT] != null:
				var t := u.normalized(); var ts: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
				for i in 4: ts.append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0]))
				a[Mesh.ARRAY_TANGENT] = ts
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix

## is this triangle of the bought greenhouse (its own units) on the outside of its four roof slopes? g936's shader draws the panes only
static func roof(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var n := (c - a).cross(b - a).normalized(); var m := (a + b + c) / 3.0
	return n.y > 0.5 and n.y < 0.96 and m.y > 0.3 and (absf(m.x) * 0.5 + m.y * 0.86 > 0.655 or absf(m.z) * 0.62 + m.y * 0.78 > 0.615)
