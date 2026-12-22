extends Node
## shadow613 A/B (`--shadow613-shots=<prefix>`, dev; xvfb + --draw309-pc --pop222-force --shadow498-force): at each view the triangles and draws
## of a frame with shadow498's shadows off, cast as before, and cast in patches; `--shadow613-png` also saves the last two as pictures.
const EXTRA := [["freight_mid", Vector3(29.0, 2.4, 33.0), Vector3(29, 0.6, 24)], ["station", Vector3(-14, 2.6, 60), Vector3(-22, 0.5, 66)], ["row_doors", Vector3(48, 2.2, -28), Vector3(54, 1.4, -34)]]
const NEAR := 14.0
var cam: Camera3D
static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shadow613-shots="): return a.get_slice("=", 1)
	return ""
var who := "Shadow613"           # the piece to compare (o634_shots.gd reuses all this)
var prefix := arg()
func _views() -> Array: return preload("res://scripts/level/shadow498/shadow498_shots.gd").VIEWS + EXTRA
func _new(r: Array) -> Array: return r[3].get_children()          # what casts instead of the batch
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()
func _go() -> void:
	var P := get_parent(); var png := OS.get_cmdline_user_args().has("--shadow613-png")
	RenderingServer.render_loop_enabled = false
	while P.get_node_or_null(who) == null or not P.get_node(who).done: await get_tree().process_frame
	var N: Node = P.get_node(who)
	await get_tree().create_timer(2.0).timeout
	get_tree().paused = true
	cam = Camera3D.new(); add_child(cam); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.fov = 60.0; cam.far = 600.0; Game.player.visible = false
	var vp := get_viewport()
	var px := 0.5                          # the PC's detail setting (pc126); `--shot-px=1` for another
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shot-px="): px = a.get_slice("=", 1).to_float()
	vp.mesh_lod_threshold = px * DisplayServer.window_get_size().x / 1920.0      # far versions are picked by the picture's width: judge as at 1080p
	var views: Array = _views()
	for r in N.rows:                                   # and one close to the middle piece of each batch
		var g: MultiMeshInstance3D = r[0]; var o: Vector3 = (g.global_transform * g.multimesh.get_instance_transform(g.multimesh.instance_count / 2)).origin
		views.append(["at_" + String(g.name).right(14), o + Vector3(2.2, 1.9, 2.6), o + Vector3(0, 0.3, 0)])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shadow613-views="): views = views.filter(func(v): return Array(a.get_slice("=", 1).split(",")).has(v[0]))
	var all: Array = []                    # only what stands near a view is drawn (llvmpipe): [instance, its box, node]
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false): if g.is_visible_in_tree() and not g is Label3D: all.append([g.get_instance(), g.global_transform * g.get_aabb(), g])
	var ours := {}
	for r in N.rows:
		ours[r[1].get_instance_id()] = true
		for c in _new(r): ours[c.get_instance_id()] = true
	if not png: _count(N, all, views); return
	print("[cost]\tview\ttris off\ttris before\ttris patches\tdraws off\tbefore\tpatches")
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2]); cam.make_current()
		var tr := []; var dr := []
		var box := AABB(v[2] - Vector3.ONE * NEAR, Vector3.ONE * NEAR * 2.0)
		for e in all: if is_instance_valid(e[2]) and not ours.has(e[2].get_instance_id()): RenderingServer.instance_set_layer_mask(e[0], e[2].layers if png and box.intersects(e[1]) and e[1].size.length() < 160.0 else 0); RenderingServer.instance_geometry_set_cast_shadows_setting(e[0], e[2].cast_shadow if png and box.intersects(e[1]) and e[1].size.length() < 160.0 else 0)
		for k in 3:
			N.use(k == 2)
			if k == 0: for r in N.rows: r[1].visible = r[1] == r[0]; r[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if r[1] == r[0] else r[1].cast_shadow
			await get_tree().process_frame; await get_tree().process_frame      # moves and visibility reach the renderer with the frame
			for i in 3: RenderingServer.force_draw(false, 0.016)
			var t := 0; var d := 0
			for ty in [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW]:
				t += vp.get_render_info(ty, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME); d += vp.get_render_info(ty, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			tr.append(t); dr.append(d)
			if png: vp.get_texture().get_image().save_png("%s%s_%s.png" % [prefix, v[0], ["none", "before", "after"][k]])
		print("[cost]\t%d ms\t%s\t%d\t%d\t%d\t%d\t%d\t%d" % ([Time.get_ticks_msec(), v[0]] + tr + dr))
	get_tree().quit()

## Triangles sent to the shadow maps. The engine's own counter counts a MultiMesh whose mesh has far versions once, not once a piece,
## so each caster is drawn alone and its number is multiplied by its pieces where needed.
func _count(N: Node, all: Array, views: Array) -> void:
	for e in all: if is_instance_valid(e[2]) and e[2].name != &"Past": RenderingServer.instance_set_visible(e[0], false)      # (Past decides if the patches show)
	N.use(true)
	await get_tree().process_frame; await get_tree().process_frame
	var set_: Array = []             # [instance, pieces to multiply by, row, patch?]
	for i in N.rows.size():
		var r: Array = N.rows[i]
		for n in [r[1]] + _new(r):
			if n.name == &"Past": continue
			var m: ArrayMesh = n.multimesh.mesh; var far := false
			for q in m.get_surface_count(): far = far or not (RenderingServer.mesh_get_surface(m.get_rid(), q).get("lods", []) as Array).is_empty()
			set_.append([n.get_instance(), n.multimesh.instance_count if far else 1, i, n != r[1]])
			RenderingServer.instance_set_visible(n.get_instance(), false)
			RenderingServer.instance_geometry_set_cast_shadows_setting(n.get_instance(), RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var closeups := OS.get_cmdline_user_args().has("--shadow613-close")
	print("[lod] window %d wide, detail setting %.3f" % [DisplayServer.window_get_size().x, get_viewport().mesh_lod_threshold])
	print("[cost]\tview\ttris before\tpatches\tdraws before\tpatches")
	cam.make_current()
	views = views.filter(func(v): return v[0] != "hedge" and (not String(v[0]).begins_with("at_") or closeups))
	var sum := []; for r in N.rows: sum.append([0, 0, 0, 0])
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2])
		await get_tree().process_frame; await get_tree().process_frame
		var none := _frame(); var t := [0, 0]; var d := [0, 0]; var per: Array = N.rows.map(func(_r): return [0, 0, 0, 0])
		for c: Array in set_:
			RenderingServer.instance_set_visible(c[0], true); var f := _frame(); RenderingServer.instance_set_visible(c[0], false)
			var k := int(c[3]); var x: int = (f.x - none.x) * c[1]
			t[k] += x; d[k] += f.y - none.y; per[c[2]][k] += x; per[c[2]][k + 2] += f.y - none.y; sum[c[2]][k] += x; sum[c[2]][k + 2] += f.y - none.y
		if OS.get_cmdline_user_args().has("--shot-rows"): for i in per.size(): print("[at]\t%s\t%s\t%d\t%d\t%d\t%d" % ([v[0], N.rows[i][0].name] + per[i]))
		print("[cost]\t%s\t%d\t%d\t%d\t%d\t(%d ms)" % [v[0], t[0], t[1], d[0], d[1], Time.get_ticks_msec()])
	for i in N.rows.size(): print("[row]\t%s\t%d\t%d\t%.1f\t%.1f" % [N.rows[i][0].name, sum[i][0] / views.size(), sum[i][1] / views.size(), float(sum[i][2]) / views.size(), float(sum[i][3]) / views.size()])
	get_tree().quit()

func _frame() -> Vector2i:
	RenderingServer.force_draw(false, 0.016); RenderingServer.force_draw(false, 0.016)
	var o := Vector2i.ZERO; var vp := get_viewport()
	for ty in [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW]:
		o += Vector2i(vp.get_render_info(ty, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), vp.get_render_info(ty, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	return o
