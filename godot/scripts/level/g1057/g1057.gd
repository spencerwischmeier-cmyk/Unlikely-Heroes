extends RefCounted
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## g1057 (`--no-g1057` = off; PC only): the Dock Plaza and the bazaar at ground level, up close (manager/g1057/report.md).
##   doorway  the stone foot round the plaza's houses ran straight across their doors, so every door ended knee-high behind a
##            wall. The foot now stops either side of the door, with a worn sill in the gap. Colliders as before.
##   worn     the seven street moments (event509: the standpipe in its basin, the derrick, the bell post...) were plain colours
##            with no surface at all: cut stone and painted metal now, in the same colours.
##   core     leaf603's leaf balls showed a smooth green ball between the leaves from above; it is as dark as the depth of a bush.
##   paint    the plaza's yellow guide lanes lay over the cobbles like a sheet of cloth. The paint sits on the stones now, thin on
##            their rims, and leaves the joints between them open (the floor's own height picture, ground.gdshader g632).
##   collars  a grind rail's rods come straight up through a floor: a cast collar lies round each one there.
## No colliders, no random draws.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1057") and Device.tier() == "pc" and not Device.lite()
const M := preload("res://scripts/mats.gd")
const G871 := preload("res://scripts/level/g871/g871.gd")
static var LOG: bool = OS.get_cmdline_user_args().has("--g1057-log")

# ------------------------------------------------------------------ doorways
const SILL := 0.055
const DEEP := 0.1      # how far the foot reaches into the wall, so that nothing lies flush with it

## `foot` is the box of a house's stone foot, `out` how far it stands off the walls on every side. The door is on the side
## that `f` looks along (its z axis, on the wall's face), `door` to the right of f's middle; `half` is half the opening
static func doorway(foot: MeshInstance3D, out: float, f: Transform3D, door: float, half: float) -> void:
	if not ON or not foot.mesh is BoxMesh: return
	var s: Vector3 = (foot.mesh as BoxMesh).size
	var n := f.basis.z.round(); var r := f.basis.x.round()
	var mid := (f * Vector3(door, 0, 0) - foot.position).dot(r)
	var hw := absf(s.dot(r)) * 0.5; var hn := absf(s.dot(n)) * 0.5; var t := out + DEEP
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(a0: float, a1: float, n0: float, n1: float, y0: float, y1: float) -> void:
		var b := BoxMesh.new()
		b.size = (r * (a1 - a0) + n * (n1 - n0)).abs() + Vector3(0, y1 - y0, 0)
		st.append_from(b, 0, Transform3D(Basis.IDENTITY, r * (a0 + a1) * 0.5 + n * (n0 + n1) * 0.5 + Vector3(0, (y0 + y1) * 0.5, 0)))
	var y := s.y * 0.5
	put.call(-hw, mid - half, hn - t, hn, -y, y)
	put.call(mid + half, hw, hn - t, hn, -y, y)
	put.call(-hw, hw, -hn, -hn + t, -y, y)
	put.call(-hw, -hw + t, -hn + t, hn - t, -y, y)
	put.call(hw - t, hw, -hn + t, hn - t, -y, y)
	put.call(mid - half, mid + half, hn - t, hn + 0.06, -y, -y + SILL)
	foot.mesh = st.commit()

# ------------------------------------------------------------------ the street moments' materials
## event509's material `m` for `key`, with a surface
static func worn(key: String, m: Material) -> Material:
	if not ON or not m is StandardMaterial3D: return m
	var c: Color = m.albedo_color
	match key:
		"stone":
			var s := G871.wall(M.surface("paint", c, 0.0, 0.85, 0.5), "limestone")
			s.uv1_scale = Vector3.ONE * 0.8      # its basin is small: smaller stones than a house's
			s.albedo_color = Color((c.srgb_to_linear() * 1.85).linear_to_srgb(), 1.0)      # the picture's own average is 0.54: as light as it was
			return s
		"steel", "dark", "yellow", "orange", "red", "cream", "rust", "pipe": return M.surface("paint", c, m.metallic, m.roughness, 0.8)
	return m

# ------------------------------------------------------------------ rail rods through a floor
## `rods`: rod557's upper parts (cylinders, upright). Where one passes through a floor it gets a collar
static func collars(to: Node3D, rods: Array) -> void:
	if not ON or rods.is_empty(): return
	await to.get_tree().physics_frame
	if not is_instance_valid(to) or not to.is_inside_tree(): return
	var sp := to.get_world_3d().direct_space_state; var at: Array[Transform3D] = []
	for r in rods:
		if not is_instance_valid(r) or not (r as MeshInstance3D).mesh is CylinderMesh: continue
		var c := (r as MeshInstance3D).mesh as CylinderMesh
		var top: Vector3 = r.global_position + Vector3.UP * (c.height * 0.5 - 0.4)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (c.height - 0.4), 1)
		var h := sp.intersect_ray(q)
		while not h.is_empty() and not (h.collider is StaticBody3D and h.collider.get_parent() is MeshInstance3D):      # a crate can be smashed: on to the floor
			q.exclude = q.exclude + [h.rid]; h = sp.intersect_ray(q)
		if h.is_empty() or h.normal.y < 0.98: continue
		var w := lerpf(c.top_radius, c.bottom_radius, clampf((top.y + 0.4 - h.position.y) / c.height, 0.0, 1.0))
		at.append(Transform3D(Basis.from_scale(Vector3(w / 0.1, 1.0, w / 0.1)), h.position))
		if LOG: print("[g1057] collar %s r %.3f on %s" % [h.position.snapped(Vector3.ONE * 0.01), w, to.get_path_to(h.collider)])
	if at.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://scripts/level/look501/look501.gd")._lathe("g1057_collar", [0.205, 0.0, 0.21, 0.006, 0.21, 0.028, 0.2, 0.036, 0.148, 0.042, 0.138, 0.05, 0.132, 0.1, 0.122, 0.108, 0.092, 0.11], 24)
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	var g := MultiMeshInstance3D.new(); g.name = "G1057Collars"; g.multimesh = mm; g.material_override = (rods[0] as MeshInstance3D).material_override
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(g)

# ------------------------------------------------------------------ painted lanes on cobbles
const PAINT := """
shader_type spatial;
uniform sampler2DArray nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : filter_linear_mipmap, repeat_enable;
uniform vec4 paint : source_color = vec4(0.9, 0.72, 0.3, 1.0);
uniform float layer = 2.0;
uniform float tile_m = 3.5;
uniform float seed = 0.0;
uniform float depth = 1.3;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// the stones under it, laid out as ground.gdshader does (g632): two layouts that meet along a joint
	vec2 uv = wp.xz / tile_m + vec2(seed * 0.37, seed * 0.61);
	vec2 gx = dFdx(uv), gy = dFdy(uv);
	vec2 mp = wp.xz / 70.0 + seed * 0.13;
	float mac = texture(macro, mp).g;
	vec2 mg = vec2(texture(macro, mp + vec2(0.4 / 70.0, 0.0)).g, texture(macro, mp + vec2(0.0, 0.4 / 70.0)).g) - mac;
	float line = (mac - 0.5) * 0.4 / max(length(mg), 0.0004);
	mat2 T = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	bool second = line > 0.0;
	if (second) { mat2 R2 = T * 0.87; uv = R2 * uv + vec2(0.43, 0.19); gx = R2 * gx; gy = R2 * gy; }
	vec4 s = textureGrad(nrm, vec3(uv, layer), gx, gy);
	vec2 t = vec2(s.x * 2.0 - 1.0, 1.0 - s.y * 2.0);
	if (second) t = transpose(T) * t;
	float top = s.a * (1.0 - 0.9 * (1.0 - smoothstep(0.012, 0.026, abs(line))));

	vec2 q = wp.xz + wp.y * 3.1;
	float n = vn(q * 2.6) * 0.55 + vn(q * 9.0) * 0.3 + vn(q * 31.0) * 0.15;
	float rim = 1.0 - smoothstep(0.5, 0.82, top);      // worn first where feet and wheels catch a stone's edge
	n -= rim * 0.1;
	if (n < 0.34 || top < 0.4 + 0.12 * vn(q * 23.0)) discard;
	float edge = smoothstep(0.34, 0.46, n);
	vec3 c = paint.rgb * mix(0.74, 1.0, vn(q * 19.0));
	c = mix(c * 0.72, c, edge) * (1.0 - rim * 0.18);
	ALBEDO = c * 0.9;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	vec3 w = normalize(vec3(t.x * depth, sqrt(max(1.0 - dot(t, t), 0.05)), t.y * depth));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
}
"""
static var _paint: Shader

static var _lanes: Array = []      # [lane, colour]

## look183 paints its lanes before the ground is dressed: noted here, and repainted by lanes() when the floors have their stones
static func lane(mi: MeshInstance3D, c: Color) -> void:
	if ON: _lanes.append([mi, c])

static func lanes(ground: Node) -> void:
	var all := _lanes; _lanes = []
	for e in all: if is_instance_valid(e[0]): _repaint(ground, e[0], e[1])

static func _repaint(ground: Node, mi: MeshInstance3D, c: Color) -> void:
	if mi.mesh == null: return
	var b: AABB = mi.global_transform * mi.mesh.get_aabb(); var at := b.get_center()
	var floor_: MeshInstance3D = null; var size := INF
	for f: Dictionary in ground.floors:
		var r: Rect2 = f.rect
		if f.style != ground.COBBLE or not F1167.here(f.node) is MeshInstance3D or absf(float(f.top) - at.y) > 0.15: continue
		if not r.has_point(Vector2(at.x, at.z)) or r.get_area() >= size: continue
		floor_ = f.node; size = r.get_area()
	if LOG: print("[g1057] lane at %s, %s on %s" % [at.snapped(Vector3.ONE * 0.1), b.size.snapped(Vector3.ONE * 0.1), floor_])
	if floor_ == null: return
	if _paint == null: _paint = Shader.new(); _paint.code = PAINT
	var src: ShaderMaterial = ground.mats[ground.COBBLE]; var pm := ShaderMaterial.new(); pm.shader = _paint
	for k: String in ["nrm", "macro", "layer", "tile_m"]: pm.set_shader_parameter(k, src.get_shader_parameter(k))
	var sd: Variant = floor_.get_instance_shader_parameter("seed")
	pm.set_shader_parameter("seed", sd if sd != null else 0.0); pm.set_shader_parameter("paint", c)
	mi.material_override = pm
