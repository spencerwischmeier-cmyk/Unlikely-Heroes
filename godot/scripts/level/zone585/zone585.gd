extends "res://scripts/level/lod500/lod500.gd"
## zone585 (2026-12-22): lod500 for the wide groups that have a draw distance. `--no-zone585` = off. PC only.
## The look passes' small parts (look46/47/64/68, env361) are groups up to 100 m wide. The camera is usually inside them, so they were always
## drawn whole and in full, the pieces behind the camera included. lod500 left them alone because a draw distance is measured to the
## group's middle, and patches would have come and gone at other places. Here an empty stand-in with the group's own box and
## middle starts where the group ends (same distance, same margin), and the patches have it as their visibility parent: the engine
## draws them exactly while the stand-in is not in range, so they still come and go together, where the group did.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON585 := not OS.get_cmdline_user_args().has("--no-zone585")
const WIDE := 20.0            # m, radius: a smaller group gains nothing
static var _empty: MultiMesh

static func wanted() -> bool: return ON585 and ON and L511.on()

func _init() -> void:
	wait_s = 42.0             # after lod500 (26 s) and sph557 (34 s)
	min_tris = 5000

func _range_ok(g: MultiMeshInstance3D) -> bool:
	return g.visibility_range_end > 0.0 and g.visibility_range_begin <= 0.0 and g.visibility_parent.is_empty() and g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED \
		and not g.has_meta(&"pop222") and (g.global_transform * g.get_aabb()).size.length() * 0.5 > WIDE

## plain shapes have theirs from sph557; a mesh built in code gets them from lod511, the same mesh filled again
func _far(m: Mesh) -> Mesh:
	if m is ArrayMesh and not L511.made.has(m.get_instance_id()) and RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []).is_empty(): L511.far(m)
	return m

func _added(g: MultiMeshInstance3D, made: Array[MultiMeshInstance3D]) -> void:
	if _empty == null: _empty = MultiMesh.new(); _empty.transform_format = MultiMesh.TRANSFORM_3D
	var s := MultiMeshInstance3D.new(); s.name = "Past"; s.multimesh = _empty
	s.custom_aabb = g.get_aabb(); s.layers = 0; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visibility_range_begin = g.visibility_range_end; s.visibility_range_begin_margin = g.visibility_range_end_margin
	g.add_child(s)
	for n in made: n.visibility_parent = n.get_path_to(s)
