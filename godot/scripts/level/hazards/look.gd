extends RefCounted
## Shared meshes and materials for the fight-space hazards (scripts/systems/hazards.gd). Everything is built
## once per key and reused by every hazard, so twenty-odd hazards cost a handful of materials (phones).
## State changes (a fuse flickering, a vent glowing hot) swap between shared materials instead of editing
## per-instance ones.

const M := preload("res://scripts/mats.gd")
const H523 := preload("res://scripts/level/haz523/haz523.gd")     # haz523: rounder round parts on PC

static var _mesh := {}
static var _mat := {}

static func box(size: Vector3) -> BoxMesh:
	var k := "box%s" % size
	if not _mesh.has(k):
		var m := BoxMesh.new(); m.size = size; _mesh[k] = m
	return _mesh[k]

static func cyl(r_top: float, r_bot: float, h: float, sides := 14) -> Mesh:
	var k := "cyl%.3f|%.3f|%.3f|%d" % [r_top, r_bot, h, sides]
	if not _mesh.has(k) and H523.ON: _mesh[k] = H523.cyl(r_top, r_bot, h)
	if not _mesh.has(k):
		var m := CylinderMesh.new(); m.top_radius = r_top; m.bottom_radius = r_bot; m.height = h
		m.radial_segments = sides; m.rings = 1; _mesh[k] = m
	return _mesh[k]

static func torus(inner: float, outer: float, rings := 24, sides := 6) -> TorusMesh:
	var k := "tor%.3f|%.3f|%d" % [inner, outer, rings]
	if not _mesh.has(k):
		var m := TorusMesh.new(); m.inner_radius = inner; m.outer_radius = outer; m.rings = rings; m.ring_segments = sides; H523.torus(m); _mesh[k] = m
	return _mesh[k]

static func ball(r: float) -> SphereMesh:
	var k := "ball%.3f" % r
	if not _mesh.has(k):
		var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = 12; m.rings = 6; H523.ball(m); _mesh[k] = m
	return _mesh[k]

static func quad() -> QuadMesh:
	if not _mesh.has("quad"):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); _mesh["quad"] = q
	return _mesh["quad"]

## named materials (theme colours are baked into the name, e.g. "paint:#c0563a")
static func mat(key: String) -> Material:
	if _mat.has(key): return _mat[key]
	var m: Material
	var parts := key.split(":")
	var kind := parts[0]
	var col := Color.from_string(parts[1], Color.WHITE) if parts.size() > 1 else Color.WHITE
	match kind:
		"paint": m = M.paint(col)
		"metal": m = M.metal(col)
		"wood": m = M.wood(col)
		"hazard": m = M.hazard()
		"rubber": m = M.rubber(col)
		"brass": m = M.brass()
		"cloth": m = M.cloth(col)
		"rust": m = M.std(col, 0.5, 0.75)
		"stone": m = M.std(col, 0.0, 0.85)
		"glow": m = M.glow(col, float(parts[2]) if parts.size() > 2 else 3.0)
		"puff":
			# soft additive billboard for steam / water spray particles
			var s := StandardMaterial3D.new()
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			s.vertex_color_use_as_albedo = true
			s.albedo_color = col
			s.albedo_texture = _soft()
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
		_: m = M.std(col)
	_mat[key] = m
	return m

static var _soft_tex: GradientTexture2D
static func _soft() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		_soft_tex = GradientTexture2D.new(); _soft_tex.gradient = g; _soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5); _soft_tex.fill_to = Vector2(1.0, 0.5); _soft_tex.width = 32; _soft_tex.height = 32
	return _soft_tex

static var _fade: Gradient
static func fade() -> Gradient:
	if _fade == null:
		_fade = Gradient.new(); _fade.set_color(0, Color(1, 1, 1, 0.85)); _fade.set_color(1, Color(1, 1, 1, 0.0))
	return _fade

static var _grow: Curve
static func grow() -> Curve:
	if _grow == null:
		_grow = Curve.new(); _grow.add_point(Vector2(0, 0.4)); _grow.add_point(Vector2(1, 1.0))
	return _grow

## a mesh piece under `parent`
static func piece(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = material; mi.position = pos
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
