extends RefCounted
## g810 (`--no-g810` = off, PC only): the docks' floor up close. Same places, nothing with a collider, no new props.
##   - look64's paving patches were see-through squares with a pale cross: now four relaid stones with sunk, dark joints (not on the
##     plaza: big dark-edged stones stood out too much on its cobbles)
##   - look64's drain grates (plaza too) were faint stripes one saw the floor through: now an iron grate over a dark pit
##   - Depot 7's lanes and striped mat were boxes 4 cm high: now worn paint on the floor
##   - containers and crate stacks on Piers A, B and C, in Container Row and the depot stood on a clean floor: grime gathers at their feet
## Pictures: textures/g810, made by g810_gen.py.
const Device := preload("res://scripts/device.gd")
const G935 := preload("res://scripts/level/g935/g935.gd")
const FOOT := "g810_foot"      # group: pieces that may stand on the docks' floor; their meta of the same name is [middle of the base, size]
const OUT := 0.5               # how far the grime reaches from a wall
const IN := 0.2                # and in under the edge: a crate stack's lids stick out further than its foot
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g810")

static func on() -> bool:
	return ON and not Device.lite()

static func _mat(key: String, c := Color.WHITE, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.resource_name = "g810_" + key
	m.albedo_texture = load("res://textures/g810/%s.png" % key); m.albedo_color = c; m.roughness = rough
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

# ------------------------------------------------------------------ look64's marks
## the material for one kind of mark, or null (off, or not one of ours). "slab810" = a paving patch on the docks
static func mark(kind: String) -> StandardMaterial3D:
	if not on() or not kind in ["slab810", "grate"]: return null
	kind = kind.trim_suffix("810")
	var m := _mat(kind, Color.WHITE, 0.92 if kind == "slab" else 0.55)
	m.normal_enabled = true; m.normal_texture = load("res://textures/g810/%s_n.png" % kind); m.normal_scale = 1.0
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.render_priority = 1 if kind == "slab" else 3      # under the grime, over the grime
	return m

## a patch's colour; `tone` is look64's own roll for it
static func stone(tone: float) -> Color:
	return Color(0.62, 0.58, 0.52) if tone < 0.4 else (Color(0.44, 0.43, 0.44) if tone < 0.75 else Color(0.56, 0.42, 0.35))

# ------------------------------------------------------------------ Depot 7's paint
## `rects`: the old boxes, [middle, size x, size z]; true if painted (else the caller lays its boxes)
static func paint(L: Node3D, key: String, rects: Array) -> bool:
	if not on(): return false
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tile := 4.0 if key == "lane" else 4.8      # one picture along the strip, in metres
	for r: Array in rects:
		var c: Vector3 = r[0]; var along: bool = r[1] >= r[2]
		var a := Vector3(r[1] / 2.0, 0, 0) if along else Vector3(0, 0, r[2] / 2.0)
		var b := Vector3(0, 0, r[2] / 2.0) if along else Vector3(-r[1] / 2.0, 0, 0)
		var u: float = c.x * 0.37 + c.z * 0.61      # not the same worn spots on each
		_quad(st, [c - a - b, c + a - b, c + a + b, c - a + b], [Vector2(u, 0), Vector2(u + a.length() * 2.0 / tile, 0), Vector2(u + a.length() * 2.0 / tile, 1), Vector2(u, 1)])
	st.generate_tangents()
	var mi := MeshInstance3D.new(); mi.name = "G810_" + key; mi.mesh = st.commit(); mi.material_override = _mat(key, Color.WHITE, 0.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; preload("res://scripts/level/g875/g875.gd").mark(mi, mi.material_override); L.add_child(mi)
	return true

static func _quad(st: SurfaceTool, p: Array, uv: Array, col := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP); st.set_uv(uv[i]); st.set_color(col[i]); st.add_vertex(p[i])

# ------------------------------------------------------------------ grime at the feet
## a container or crate stack is being built: `n` its node, `base` the middle of its underside in it
static func stands(n: Node3D, name_: String, base: Vector3, size: Vector3) -> void:
	if not on() or not name_ in ["container", "crates"]: return
	n.add_to_group(FOOT); n.set_meta(FOOT, [base, size])

## called when the docks are laid out: `islands` = the docks' ground plans (Rect2), `space` = the physics world
static func feet(L: Node3D, islands: Array, space: PhysicsDirectSpaceState3D) -> void:
	if not on(): return
	var rings := []      # [node, where, half width, half depth]
	for f: Node3D in L.get_tree().get_nodes_in_group(FOOT):
		if not L.is_ancestor_of(f): continue
		var d: Array = f.get_meta(FOOT); var x := f.global_transform; var p: Vector3 = x * (d[0] as Vector3)
		if not islands.any(func(r: Rect2): return r.has_point(Vector2(p.x, p.z))) or x.basis.y.normalized().y < 0.999: continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.05, 0), p - Vector3(0, 0.12, 0)))
		if hit.is_empty() or hit.collider is AnimatableBody3D or hit.normal.y < 0.99: continue
		if not is_equal_approx(snappedf(hit.position.y, 0.05), roundf(hit.position.y)): continue      # on a rack, a ramp or another container
		rings.append([f, Transform3D(x.basis.orthonormalized(), Vector3(p.x, hit.position.y + 0.03, p.z)), d[1].x * x.basis.x.length() / 2.0, d[1].z * x.basis.z.length() / 2.0])
	if G935.ON:
		for i in G935.WAIT:      # g935: two crate stacks are taken away again just after the build
			await L.get_tree().process_frame
			if preload("res://scripts/level/f1159/f1159.gd").gone(L): return
		if not is_instance_valid(L) or not L.is_inside_tree(): return
		space = L.get_world_3d().direct_space_state
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for r: Array in rings:
		if is_instance_valid(r[0]): n += 1; _ring(st, space, r[1], r[2], r[3])
	if n == 0: return
	var mi := MeshInstance3D.new(); mi.name = "G810_foot"; mi.mesh = st.commit()
	var m := _mat("foot", Color(0.035, 0.03, 0.035, 0.85), 1.0); m.vertex_color_use_as_albedo = true; m.render_priority = 2
	mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; preload("res://scripts/level/g875/g875.gd").mark(mi, mi.material_override); L.add_child(mi)
	if OS.get_cmdline_user_args().has("--g810-log"): print("[g810] feet: ", n, ", triangles: ", mi.mesh.get_faces().size() / 3)

## a band of grime round a w by d base, in pieces of about 0.6 m; none where the floor ends
static func _ring(st: SurfaceTool, space: PhysicsDirectSpaceState3D, x: Transform3D, w: float, d: float) -> void:
	var c := [Vector2(-w, -d), Vector2(w, -d), Vector2(w, d), Vector2(-w, d)]
	var u := x.origin.x * 0.31 + x.origin.z * 0.17
	for i in 4:
		var a: Vector2 = c[i]; var b: Vector2 = c[(i + 1) % 4]; var o := Vector2(b.y - a.y, a.x - b.x).normalized()
		var k := maxi(1, roundi(a.distance_to(b) / 0.6))
		for j in k:
			var p := a.lerp(b, float(j) / k); var q := a.lerp(b, float(j + 1) / k)
			var u2 := u + p.distance_to(q) / 4.0
			_piece(st, space, x, [p + o * OUT, q + o * OUT, q, p], [Vector2(u, 1), Vector2(u2, 1), Vector2(u2, 0), Vector2(u, 0)])
			_piece(st, space, x, [p, q, q - o * IN, p - o * IN], [Vector2(u, 0.02), Vector2(u2, 0.02), Vector2(u2, 0.02), Vector2(u, 0.02)])
			u = u2
		# round the corner
		var o2: Vector2 = Vector2((c[(i + 2) % 4] as Vector2).y - b.y, b.x - (c[(i + 2) % 4] as Vector2).x).normalized()
		for j in 3:
			var e := o.rotated(o.angle_to(o2) * j / 3.0) * OUT; var g := o.rotated(o.angle_to(o2) * (j + 1) / 3.0) * OUT
			_piece(st, space, x, [b + e, b + g, b, b], [Vector2(u, 1), Vector2(u + 0.06, 1), Vector2(u + 0.06, 0), Vector2(u, 0)])
			u += 0.06

static func _piece(st: SurfaceTool, space: PhysicsDirectSpaceState3D, x: Transform3D, p: Array, uv: Array) -> void:
	var v := p.map(func(q: Vector2): return x * Vector3(q.x, 0, q.y))
	for i in 2:
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(v[i] + Vector3(0, 0.02, 0), v[i] - Vector3(0, 0.12, 0)))
		if h.is_empty(): return
	_quad(st, v, uv)
