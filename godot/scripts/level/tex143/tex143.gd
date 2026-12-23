extends Node
## tex143: plain flat surfaces get proper materials (PC tier only; phones keep the old flat colours). `--no-tex143` turns it off.
## The audit (`--tex143-audit`, see tex143_audit.gd) lists StandardMaterial3Ds with no albedo texture, grouped by colour, ranked by
## world surface area. The biggest groups that the player sees from the routes are in TABLE below: each is keyed by its colour +
## metallic + roughness and gets one of the project's existing texture sets (paint, wood, brass, cloth, or a ground set), mapped
## world-space triplanar so the meshes need no UVs. The existing colour stays as the tint, so the palette does not change.
## The materials are edited in place (a few hundred nodes per frame, like crisp141), so sharing and batching are untouched.
## No new nodes, meshes or materials in the scene; no instance uniforms. `--tex143-stats` prints how many materials changed.
const Device := preload("res://scripts/device.gd")
const Mats := preload("res://scripts/mats.gd")
const PER_FRAME := 250
## "colour m<metallic> r<roughness>" -> [set, repeats per metre, normal depth, tint multiplier, optional wash toward white]
## Sets paint, wood, brass, cloth come from Mats.surface (light albedo, tinted); ground/* sets are mid-tone, so they get a lift.
const TABLE := {
	"33404d m0.75 r0.40": ["paint", 0.5, 0.7, 1.0],    # dark steel frames and trusses (the biggest group)
	"edf2f7 m0.60 r0.30": ["paint", 1.0, 0.5, 1.0],    # pale rails: tram rails, hand rails
	"8c99a8 m0.85 r0.35": ["paint", 0.6, 0.7, 1.0],    # steel beams
	"292b33 m0.50 r0.50": ["paint", 1.0, 0.6, 1.0],    # dark rail posts on the route bridges
	"1a242e m0.60 r0.30": ["paint", 0.8, 0.6, 1.0],
	"d9a342 m0.90 r0.30": ["brass", 0.8, 1.0, 1.0],    # brass fittings
	"f2b84d m1.00 r0.25": ["brass", 0.8, 1.0, 1.0],
	"8c5c3d m0.50 r0.70": ["wood", 0.7, 1.0, 1.0],     # the junkyard planter walls
	"e8b84a m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],    # the plaza's pale plank
	"c9a46a m0.10 r0.60": ["cloth", 1.2, 0.6, 1.0],    # the plaza stall's sacks
	"d9473f m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"e0533a m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"e8543c m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"2a8c8a m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"3c9a5c m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"f2a33a m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"faf2db m0.00 r0.50": ["paint", 0.6, 0.5, 1.0],    # pale painted plaza trim
	"f5f0e6 m0.00 r0.90": ["paint", 0.6, 0.5, 1.0],
	"1a1a1a m0.30 r0.60": ["rubber", 1.5, 0.8, 1.0],   # dark rubber and gaskets
	"141417 m0.20 r0.70": ["rubber", 1.5, 0.8, 1.0],
	"d93326 m0.00 r0.80": ["paint", 0.6, 0.5, 1.0],    # red painted yard parts
	"e6801f m0.00 r0.60": ["paint", 0.6, 0.5, 1.0],
	"8a5a3a m0.10 r0.60": ["painted_wood", 0.7, 1.0, 1.0],
	"8a5a3a m0.50 r0.75": ["wood", 0.8, 1.0, 1.0],
	"b4552f m0.50 r0.75": ["wood", 0.8, 1.0, 1.0],
	"9e8057 m0.00 r0.85": ["wood", 0.8, 1.0, 1.0],
	"806b5c m0.00 r0.95": ["ground/sandstone", 0.12, 1.0, 1.5],  # garden cliff and planter masonry
	"786152 m0.00 r0.95": ["ground/sandstone", 0.12, 1.0, 1.5],
	"9e6b5c m0.00 r0.85": ["paint", 0.4, 0.8, 1.0],   # pink brick tower (paint keeps the colour as it was)
	"dbc7a3 m0.00 r0.80": ["paint", 0.4, 0.8, 1.0],    # cream plaster walls
	"5ca84d m0.00 r0.75": ["cloth", 1.2, 0.6, 1.0],    # lawn and turf tops
	"66a852 m0.00 r0.75": ["cloth", 1.2, 0.6, 1.0],
	"54ad59 m0.00 r0.75": ["cloth", 1.2, 0.6, 1.0],
	"59ad52 m0.00 r0.75": ["cloth", 1.2, 0.6, 1.0],
}
static var _tex := {}

var _stack: Array = []
var _seen := {}
var _changed := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-tex143") and not Device.phone()

## tex500: a material still waiting for its texture. mat362 (0.5 s in, usually before this sweep is through) made the plaza's
## crates and boards rougher, so their key no longer matched and 96 pieces stayed flat paint. It now leaves these to this
## sweep first and takes them in its second pass. They keep their colour: painted boards (plank relief and gloss under
## the paint set's albedo) and sacking, not the brown wood set, which had never been seen on them. `--no-tex500` = the old order.
static var WAIT := on() and not OS.get_cmdline_user_args().has("--no-tex500")
static func waiting(m: Material) -> bool:
	return WAIT and m is StandardMaterial3D and _wants(m) and TABLE.has(_key(m))

static func _key(s: StandardMaterial3D) -> String:
	return "%s m%.2f r%.2f" % [s.albedo_color.to_html(false), s.metallic, s.roughness]

static func _wants(s: StandardMaterial3D) -> bool:
	return s.albedo_texture == null and not s.emission_enabled and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not s.vertex_color_use_as_albedo

static func install(L: Node3D) -> void:
	if not on(): return
	var n := new(); n.name = "Tex143"
	L.add_child(n)

func _ready() -> void:
	_stack.append(get_parent().get_instance_id())

func _process(_dt: float) -> void:
	var budget := PER_FRAME
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		budget -= 1
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D: _visit(n)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--tex143-stats"): print("[tex143] re-materialled ", _changed, " materials")
		set_process(false)

func _visit(g: MeshInstance3D) -> void:
	if g.material_override != null: _up(g.material_override)
	if g.mesh == null: return
	for i in g.mesh.get_surface_count():
		var m := g.get_surface_override_material(i)
		if m == null: m = g.mesh.surface_get_material(i)
		if m != null: _up(m)

const GLASS := "1a242e"      # g995: the plaza's dark glass (shop signs, doors) counts as metal too, but it doesn't rust

func _up(m: Material) -> void:
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if not (m is StandardMaterial3D): return
	var s: StandardMaterial3D = m
	if not _wants(s): return
	var key := _key(s)
	if not TABLE.has(key): return
	var e: Array = TABLE[key]
	_apply(s, e[0], e[1], e[2], e[3])
	if e.size() > 4: s.albedo_color = s.albedo_color.lerp(Color.WHITE, e[4])
	_changed += 1

static func _load(p: String) -> Texture2D:
	if not _tex.has(p): _tex[p] = load(p) if ResourceLoader.exists(p) else null
	return _tex[p]

static func _apply(s: StandardMaterial3D, set: String, scale: float, depth: float, lift: float) -> void:
	if set.begins_with("ground/"):
		var a := _load("res://textures/%s_albedo.png" % set)
		if a == null: return
		s.albedo_texture = a
		var n := _load("res://textures/%s_normal.png" % set)
		if n: s.normal_enabled = true; s.normal_texture = n; s.normal_scale = depth
		s.albedo_color = Color(minf(s.albedo_color.r * lift, 1.0), minf(s.albedo_color.g * lift, 1.0), minf(s.albedo_color.b * lift, 1.0))
		s.uv1_triplanar = true; s.uv1_world_triplanar = true; s.uv1_triplanar_sharpness = 4.0; s.uv1_scale = Vector3.ONE * scale
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return
	var boards := set == "painted_wood"
	var t: StandardMaterial3D = Mats.surface("wood" if boards else set, s.albedo_color, s.metallic, s.roughness, scale, true, depth)
	if t.albedo_texture == null: return
	if boards: t.albedo_texture = _load("res://textures/paint_albedo.png")
	for p in ["albedo_texture", "normal_enabled", "normal_texture", "normal_scale", "roughness_texture", "roughness_texture_channel", "roughness",
			"uv1_triplanar", "uv1_world_triplanar", "uv1_triplanar_sharpness", "uv1_scale", "texture_filter",
			"detail_enabled", "detail_blend_mode", "detail_uv_layer", "detail_albedo", "detail_normal"]:
		s.set(p, t.get(p))
	if set == "paint" and s.metallic >= 0.5 and s.albedo_color.to_html(false) != GLASS: Mats.G750.add(s)      # steel: the containers' wear
