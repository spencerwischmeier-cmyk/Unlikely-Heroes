extends Node
## shadow253: shadow cleanliness on the PC (Forward+ only; phone, web and gl_compatibility untouched).
## Found with shadow253_probe.gd (`--shadow253-probe [--shadow253-each]`):
##   - the sun's four cascades meet with a hard step (blend_splits was off), so the shadow edge sharpness and
##     any acne pattern jump at 16, 32 and 80 m from the camera, right along the route;
##   - reactive props and event props (React44/71/73 shrubs, tufts, crates, stall boards and awnings; Event78
##     lamp posts, lift columns, pinwheel masts) were built with cast_shadow OFF, so on the PC they stand on
##     the deck with no contact shadow and read as floating (peter-panning look) next to dressing that casts;
##   - flat ground markings (yard bay lines, hazard plates, painted rings: 2-3 cm slabs lying on the floor)
##     cast shadows of their own edges onto the floor they sit on: thin dark slivers and acne along every edge,
##     and shadow-pass draws for nothing.
## What it changes (logged with `--shadow253-log`, so the PC can A/B with `--no-shadow253`):
##   SUN    directional_shadow_blend_splits = true. Bias 0.1 / normal bias 1.2 / blur 1.5 / splits 0.1/0.2/0.5 /
##          fade 0.8 / pancake 20 are kept: normal bias 1.2 is already below the engine default 2.0 (less
##          peter-panning) and no acne shows in the probe's list; pc_settings only rewrites mode and max distance,
##          so this survives a settings change.
##   CAST   OFF -> ON for opaque, lit pieces of at least MIN_CAST m under the reactive/event prop owners (OWNERS),
##          skipping pop222's dithered pieces (their twin casts) and anything see-through.
##   GROUND ON -> OFF for opaque slabs thinner than FLAT m, lying level, that sit on a floor (a ray finds solid
##          ground within GAP m under them).
## No grade, tonemap, glow or rim changes; no new geometry.

const Device := preload("res://scripts/device.gd")
const OWNERS := ["React44", "React71", "React73", "Event78"]
const MIN_CAST := 0.8
const FLAT := 0.035
const GAP := 0.08

var _a := OS.get_cmdline_user_args()
var log_on := _a.has("--shadow253-log")
var L: Node3D
var stats := { cast_on = 0, ground_off = 0, late_cast_on = 0 }
var _seen := {}

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-shadow253"): return false
	if a.has("--shadow253-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	L = get_parent()
	# before the static batcher collects (two frames after it starts): batches copy their sources' cast flag
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not is_inside_tree(): return
	_sun()                                                     # main adds the sun after the level
	_props(false)
	_ground()
	if log_on: print("[shadow253] first pass %s" % stats)
	# props some owners build a little later (they are not batched, so a late flip still counts)
	for wait in [3.0, 10.0]:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, wait): return
		if not is_inside_tree(): return
		_props(true)
	if log_on: print("[shadow253] done %s" % stats)

func _sun() -> void:
	var m = Game.main if Game.main else L.get_parent()
	var sun: DirectionalLight3D = m.get("sun") if m else null
	if sun == null: return
	if log_on: print("[shadow253] sun directional_shadow_blend_splits %s -> true (bias %.2f, normal %.2f, blur %.2f, splits %.2f/%.2f/%.2f, fade %.2f, pancake %.0f kept)" % [sun.directional_shadow_blend_splits, sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_blur, sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3, sun.directional_shadow_fade_start, sun.directional_shadow_pancake_size])
	sun.directional_shadow_blend_splits = true

func _props(late: bool) -> void:
	for o in OWNERS:
		var root := L.get_node_or_null(o)
		if root == null: continue
		for g in root.find_children("*", "GeometryInstance3D", true, false):
			if _seen.has(g.get_instance_id()): continue
			var gi := g as GeometryInstance3D
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
			if not (gi is MeshInstance3D) or (gi as MeshInstance3D).mesh == null: continue
			if gi.has_meta(&"pop222") or gi.get_node_or_null("P222Shadow") != null: continue
			var mi := gi as MeshInstance3D
			if not _solid(mi): continue
			var sz := mi.get_aabb().size * mi.global_transform.basis.get_scale().abs()
			if maxf(sz.x, maxf(sz.y, sz.z)) < MIN_CAST: continue
			_seen[g.get_instance_id()] = true
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if late: stats.late_cast_on += 1
			else: stats.cast_on += 1
			if log_on: print("[shadow253]   cast OFF -> ON %s %s size %s" % [String(L.get_path_to(mi)), mi.mesh.get_class(), sz.snapped(Vector3.ONE * 0.01)])

## opaque, lit, every surface
func _solid(mi: MeshInstance3D) -> bool:
	var n := mi.mesh.get_surface_count()
	if n == 0: return false
	for i in n:
		var m: Material = mi.material_override
		if m == null: m = mi.get_surface_override_material(i)
		if m == null: m = mi.mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return false
		elif m is ShaderMaterial and (m as ShaderMaterial).shader:
			var code := (m as ShaderMaterial).shader.code
			if (code.contains("ALPHA") and not code.contains("ALPHA_SCISSOR")) or code.contains("unshaded"): return false
		elif m != null: return false
	return true

func _ground() -> void:
	var space := L.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.hit_from_inside = true                                   # a slab laid flush on the deck starts inside it
	var st: Array = [L]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.mesh == null or not mi.is_visible_in_tree(): continue
		if not (mi.mesh is BoxMesh or mi.mesh is CylinderMesh or mi.mesh is TorusMesh or mi.mesh is PlaneMesh or mi.mesh is QuadMesh): continue
		var b := mi.global_transform.basis
		if absf(b.y.normalized().y) < 0.995: continue           # lying level only
		var ab := mi.global_transform * mi.get_aabb()
		if ab.size.y > FLAT or minf(ab.size.x, ab.size.z) < 0.1: continue
		if not _solid(mi): continue
		var c := ab.get_center()
		q.from = Vector3(c.x, ab.position.y - 0.005, c.z)        # just under the slab: its own collider isn't the floor
		q.to = Vector3(c.x, ab.position.y - GAP, c.z)
		var hit := space.intersect_ray(q)
		if hit.is_empty(): continue                            # not on a floor: a thin shelf or catwalk plate keeps its shadow
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stats.ground_off += 1
		if log_on: print("[shadow253]   cast ON -> OFF (flat on floor) %s %s size %s" % [String(L.get_path_to(mi)), mi.mesh.get_class(), ab.size.snapped(Vector3.ONE * 0.01)])
