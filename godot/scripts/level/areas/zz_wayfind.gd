extends RefCounted
## Route cues for wayfinding (final world coordinates; the live part is systems/wayfinding.gd). Nothing here
## has a collider, so routes and traversal are untouched.
##   - Painted chevrons: rows of gold arrows on the floor at the way-in of the less obvious legs (Pier C to the
##     cargo lift, across the plaza to the lantern bridge, the terrace tiers, the gardens promenade to the
##     hooks, the dish deck to the dish rail, the yard gate to the conveyor). Each row belongs to the story
##     zones it leads to: dim paint the rest of the time, a light runs along it while its leg is current.
##   - Bunting: strings of gold-and-teal pennants over the way-ins that start with a move (rail, lift, hooks).
##   - Interactable glints: a soft amber halo round every swing hook and on the boarding end of every grind
##     rail, so the "Vesk can use this" amber reads from across a gap (fades out up close).
## Colour language (existing pieces keep theirs): amber/gold glow = grab/ride/swing (rails, hooks, ledge lips),
## red = locked or barrier, green = bounce pad, cyan = island edges and powered lifts, gold light shaft = goal.
## `--no-wayfinding` leaves it all out.

const M := preload("res://scripts/mats.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const GOLD := Color(1.0, 0.78, 0.28)
const TEAL := Color(0.2, 0.75, 0.72)

## [zones it leads to, from, to, count]; from/to on the floor (y is a guess, snapped to the floor at start)
const ROWS := [
	[["terrace"], Vector3(98.0, 6.0, -41.5), Vector3(91.0, 6.0, -38.5), 4],      # Pier C: to the cargo lift
	[["terrace"], Vector3(19.0, 0.0, 18.5), Vector3(11.0, 0.0, 22.5), 4],        # plaza east landing: head west
	[["terrace"], Vector3(-11.0, 0.0, 31.0), Vector3(-20.0, 0.0, 32.6), 4],      # plaza west gap: the lantern bridge
	[["gardens"], Vector3(-72.0, 0.0, 33.0), Vector3(-78.5, 0.0, 27.0), 3],      # terrace: the west gap to tier 2
	[["gardens"], Vector3(-84.0, 4.8, 5.0), Vector3(-81.0, 4.8, -2.0), 3],       # tier 3: over the glide gap
	[["mast_climb"], Vector3(-58.0, 8.8, -6.0), Vector3(-53.5, 8.8, -13.0), 3],  # gardens: onto the promenade
	[["mast_climb"], Vector3(-53.0, 8.8, -24.0), Vector3(-52.5, 8.8, -37.0), 5], # promenade: to the hooks
	[["yard_gate"], Vector3(20.0, 20.0, -45.5), Vector3(20.0, 20.0, -49.0), 3],  # dish deck: the dish rail
	[["yard_row"], Vector3(-5.0, 0.0, -104.0), Vector3(-15.0, 0.0, -104.0), 4],  # yard gate: the conveyor
]
## [a, b, height above the floor, zones]
const BUNTING := [
	[Vector3(89.5, 6.0, -42.5), Vector3(89.5, 6.0, -33.5), 3.8],     # over the cargo lift's pier end
	[Vector3(-56.0, 8.8, -38.5), Vector3(-49.5, 8.8, -38.5), 3.6],   # the promenade end, under the first hook
	[Vector3(16.3, 20.0, -50.8), Vector3(23.7, 20.0, -50.8), 3.6],   # the dish deck's rail edge
	[Vector3(-17.5, 0.0, -108.0), Vector3(-17.5, 0.0, -100.0), 4.0], # the conveyor mouth
]

static var chevron_mesh: ArrayMesh
static var shader: Shader

static func on() -> bool:
	return S.on() and not OS.get_cmdline_user_args().has("--no-wayfinding")

static func build(L) -> void:
	if not on(): return
	var live := Snap.new(); live.name = "WayfindCues"; L.add_child(live)
	var rows := []
	for r in ROWS:
		var mat := ShaderMaterial.new(); mat.shader = _shader()
		mat.set_shader_parameter("lit", 0.0)
		var row := { zones = r[0], mat = mat, lit = 0.0 }
		rows.append(row)
		var a: Vector3 = r[1]; var b: Vector3 = r[2]; var n: int = r[3]
		var yaw := atan2(b.x - a.x, b.z - a.z)
		for i in n:
			var u := float(i) / maxf(1.0, n - 1.0)
			var mi := MeshInstance3D.new(); mi.mesh = _chevron(); mi.material_override = mat
			mi.position = a.lerp(b, u) + Vector3(0, 0.05, 0); mi.rotation.y = yaw
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 70.0
			live.add_child(mi); live.snap.append(mi)
	for bt in BUNTING: _bunting(live, bt[0], bt[1], bt[2])
	_glints(L, live)
	L.set_meta("wayfind_rows", rows)

# ---------------------------------------------------------------- pieces
static func _shader() -> Shader:
	if shader: return shader
	shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.78, 0.28, 1.0);
uniform float lit = 0.0;
varying float along;
void vertex() {
	// distance along the way the chevron points, so a light runs down the row
	along = dot(NODE_POSITION_WORLD, normalize(MODEL_MATRIX[2].xyz));
}
void fragment() {
	float run = pow(0.5 + 0.5 * sin(along * 0.9 - TIME * 5.0), 6.0);
	vec3 paint = col.rgb * 0.62;
	ALBEDO = mix(paint, col.rgb * (1.1 + 0.9 * run), lit);
}
"""
	return shader

## a flat painted chevron pointing +Z, 1.3 m wide
static func _chevron() -> ArrayMesh:
	if chevron_mesh: return chevron_mesh
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var w := 0.65; var th := 0.32; var tip := 0.55
	# two bars meeting at the tip: outer edge (-w,0)->(0,tip)->(w,0), inner edge th behind it
	var o := [Vector3(-w, 0, -tip * 0.6), Vector3(0, 0, tip * 0.6), Vector3(w, 0, -tip * 0.6)]
	var ii := [o[0] - Vector3(0, 0, th), o[1] - Vector3(0, 0, th), o[2] - Vector3(0, 0, th)]
	for q in [[o[0], o[1], ii[1], ii[0]], [o[1], o[2], ii[2], ii[1]]]:
		st.add_vertex(q[0]); st.add_vertex(q[1]); st.add_vertex(q[2])
		st.add_vertex(q[0]); st.add_vertex(q[2]); st.add_vertex(q[3])
	chevron_mesh = st.commit()
	return chevron_mesh

static func _bunting(live: Node3D, a: Vector3, b: Vector3, h: float) -> void:
	# one mesh per string: a sagging line with pennants hanging off it, alternating gold and teal
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var len := a.distance_to(b)
	var n := maxi(4, int(len / 0.7))
	var side := (b - a).normalized()
	var nrm := side.cross(Vector3.UP).normalized()
	for i in n:
		var u0 := (i + 0.15) / n; var u1 := (i + 0.85) / n; var um := (i + 0.5) / n
		var p0 := _sag(a, b, h, u0); var p1 := _sag(a, b, h, u1); var pm := _sag(a, b, h, um) - Vector3(0, 0.45, 0)
		st.set_color(GOLD if i % 2 == 0 else TEAL)
		st.set_normal(nrm)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(pm)
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8; mat.emission_enabled = true; mat.emission = Color(0.25, 0.2, 0.1)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 90.0
	live.add_child(mi)
	# the cord and two little poles
	var cord := ImmediateMesh.new()
	cord.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for k in 13: cord.surface_add_vertex(_sag(a, b, h, k / 12.0))
	cord.surface_end()
	var cm := MeshInstance3D.new(); cm.mesh = cord; cm.material_override = M.std(Color(0.2, 0.18, 0.16), 0.0, 0.9)
	cm.visibility_range_end = 90.0
	live.add_child(cm)
	for e in [a, b]:
		var pole := CylinderMesh.new(); pole.top_radius = 0.04; pole.bottom_radius = 0.05; pole.height = h; pole.radial_segments = 6
		var pm := MeshInstance3D.new(); pm.mesh = pole; pm.material_override = M.std(Color(0.3, 0.3, 0.33), 0.6, 0.5)
		pm.position = e + Vector3(0, h * 0.5, 0); pm.visibility_range_end = 90.0
		live.add_child(pm)

static func _sag(a: Vector3, b: Vector3, h: float, u: float) -> Vector3:
	return a.lerp(b, u) + Vector3(0, h - 0.5 * sin(u * PI), 0)

## a soft amber halo on every swing hook and on each grind rail's boarding end
static func _glints(L, live: Node3D) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.8, 0.4, 0.9)); g.set_color(1, Color(1, 0.6, 0.2, 0.0))
	g.add_point(0.35, Color(1, 0.75, 0.3, 0.35))
	var tex := GradientTexture2D.new(); tex.gradient = g; tex.width = 64; tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex; mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 4.0; mat.distance_fade_max_distance = 14.0
	var quad := QuadMesh.new(); quad.size = Vector2(3.2, 3.2)
	var small := QuadMesh.new(); small.size = Vector2(1.8, 1.8)
	for h in L.hooks:
		_glint(live, quad, mat, (h as Node3D).global_position)
	for r in L.rails:
		if r.get("locked", false): continue
		var p0: Vector3 = (r.path as Node3D).global_transform * (r.curve as Curve3D).get_point_position(0)
		_glint(live, small, mat, p0 + Vector3(0, 0.1, 0))

static func _glint(live: Node3D, q: QuadMesh, mat: Material, p: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = mat; mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 160.0
	live.add_child(mi)

## snaps the chevrons onto whatever floor is under them once physics is up (floors get dressed by later passes)
class Snap extends Node3D:
	var snap: Array = []
	var frames := 0
	func _physics_process(_dt: float) -> void:
		frames += 1
		if frames < 2: return
		set_physics_process(false)
		var space := get_world_3d().direct_space_state
		for mi in snap:
			var p: Vector3 = mi.global_position
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p - Vector3(0, 3.0, 0), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty(): mi.visible = false; mi.set_meta("no_floor", true); continue
			mi.global_position = (hit.position as Vector3) + Vector3(0, 0.035, 0)
