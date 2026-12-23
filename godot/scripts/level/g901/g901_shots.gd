extends Node
## g901 stills (`--g901-shots=<prefix>`, dev; xvfb + gl_compatibility + --quality=pc --draw309-pc): each view twice in one run,
## <prefix><view>_off.png and _on.png, without and with the small goods' shadows, and the shadow passes' draws and triangles.
## `--g901-view=a,b` = only those. VIEWS: name, what to look at (the batch's kit and which one), how far off.
const V := [["crates", "bazaar_mk_crate_stack"], ["barrels", "bazaar_mk_barrels"], ["sacks", "bazaar_mk_sacks"], ["spill", "terrace_mk_crate_spill"], ["jars", "bazaar_mk_jars"], ["stools", "bazaar_mk_stools"],
	["spice", "bazaar_mk_spice_sacks"], ["baskets", "terrace_mk_baskets"], ["wide", ""]]
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g901-shots="): return a.get_slice("=", 1)
	return ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var only: Array = []
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g901-view="): only = Array(a.get_slice("=", 1).split(","))
	RenderingServer.render_loop_enabled = false            # (llvmpipe: only the stills are drawn)
	if not await F.wait(self, 45.0): return
	var mine: Array = get_parent().get_node("MarketBuildUp").get_children().filter(func(g): return g.has_meta(&"g901"))
	var twins: Array = mine.map(func(g): return g.get_node_or_null("P222Shadow"))
	print("[g901] %d batches, %d with one shadow draw each" % [mine.size(), twins.filter(func(t): return t != null).size()])
	if OS.get_cmdline_user_args().has("--g901-count"):
		if not await F.wait(self, 60.0): return
		_count(mine); get_tree().quit(); return
	var cam := Camera3D.new(); add_child(cam); cam.fov = 60.0; cam.far = 600.0
	Game.player.visible = false
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, false)
	for v in V:
		if not only.is_empty() and not v[0] in only: continue
		var at := Vector3(-74, 0.5, 40)
		for g in mine:
			if v[1] != "" and String(g.name).ends_with(v[1]): at = g.global_transform * (g.get_meta("xforms")[0] as Transform3D).origin; break
		if v[1] == "": cam.global_position = Vector3(-62, 3.2, 40)
		else: cam.global_position = _clear(at + Vector3(0, 0.4, 0))
		cam.look_at(at + Vector3(0, 0.3, 0)); cam.make_current()
		if not await F.wait(self, 0.3): return
		for on in [false, true]:
			for i in mine.size():
				if twins[i]: twins[i].visible = on
				else: mine[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if on: print("[g901] shadow batches within reach: %d of %d, bias %s" % [twins.filter(func(t): return t and cam.global_position.distance_to((t.global_transform * t.multimesh.get_aabb()).get_center()) < t.visibility_range_end + t.visibility_range_end_margin).size(), twins.size(), str(twins[0].lod_bias) if twins[0] else "-"])
			cam.make_current()
			for k in 3: RenderingServer.force_draw(false, 0.016)
			get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [arg(), v[0], "on" if on else "off"])
			var T := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
			print("[g901] %s %s at %s from %s: shadow draws %d, triangles %d" % [v[0], "on" if on else "off", at.snapped(Vector3.ONE * 0.1), cam.global_position.snapped(Vector3.ONE * 0.1),
				RenderingServer.viewport_get_render_info(vp, T, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, T, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	get_tree().quit()

## `--g901-count` (headless will do): surfaces that cast within the sun shadow's reach of four spots, and how many of them are these
func _count(mine: Array) -> void:
	for g in mine:
		var t = g.get_node_or_null("P222Shadow")
		var tr := 0
		if t: for i in t.multimesh.mesh.get_surface_count(): tr += t.multimesh.mesh.surface_get_array_index_len(i) / 3
		print("[g901] %s x%d box %s: %s" % [g.name, g.multimesh.instance_count, (g.global_transform * g.get_aabb()).size.snapped(Vector3.ONE), "no batch" if t == null else "shadow %d tris, %d surfaces, to %.0f m" % [tr, t.multimesh.mesh.get_surface_count(), t.visibility_range_end]])
	for at: Vector3 in [Vector3(-68, 2, 40), Vector3(-80, 2, 36), Vector3(-95, 2, 40), Vector3(-62, 2, 30)]:
		var all := 0; var ours := 0; var tris := 0; var otris := 0
		for g: GeometryInstance3D in get_parent().find_children("*", "GeometryInstance3D", true, false):
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not g.is_visible_in_tree(): continue
			var m: Mesh = null; var k := 1
			if g is MeshInstance3D: m = g.mesh
			elif g is MultiMeshInstance3D and g.multimesh: m = g.multimesh.mesh; k = g.multimesh.instance_count
			if m == null: continue
			var b: AABB = g.global_transform * g.get_aabb()
			if b.size == Vector3.ZERO: b.position = g.global_position
			var d: float = at.distance_to(at.clamp(b.position, b.end))
			if d > 160.0 or (g.visibility_range_end > 0.0 and at.distance_to(b.get_center()) > g.visibility_range_end): continue
			var t := 0
			for i in m.get_surface_count(): t += (m.surface_get_array_index_len(i) if m is ArrayMesh else 36) / 3 * k
			all += m.get_surface_count(); tris += t
			if g in mine or g.get_parent() in mine: ours += m.get_surface_count(); otris += t
		print("[g901] at %s: %d casting surfaces, %d of them these (+%.1f%%); full triangles %d, these %d" % [at, all, ours, 100.0 * ours / maxi(all - ours, 1), tris, otris])

## 2.5 m off and 1.1 m up, on the side with the clearest view
func _clear(at: Vector3) -> Vector3:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var best := at + Vector3(3.4, 1.6, 0); var bd := -1.0
	for k in 12:
		var to := at + Vector3(cos(TAU * k / 12), 0.0, sin(TAU * k / 12)) * 2.5 + Vector3(0, 1.1, 0)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(to, at, 1))
		var d := 9.0 if h.is_empty() else (h.position as Vector3).distance_to(to)
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), to, 1)).is_empty(): d -= 5.0
		if d > bd: bd = d; best = to
	return best
