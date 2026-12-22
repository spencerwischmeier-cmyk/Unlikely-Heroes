extends Node
## draw309 logger (`--draw309-log[=secs]`, `--draw309-wait=<s>` (default 20), `--draw309-quit`, `--draw309-census`).
## Run under xvfb (GL compatibility as the CPU-side proxy), e.g.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --no-title --quality=pc ...
## Under software GL the PC level (`--draw309-pc`) draws at well under 1 fps: use `--draw309-wait-frames=N` and
## `--draw309-frames=N` (default 20) to count the window in frames.
## Every frame: the main viewport's objects / primitives / draw calls for the visible pass and the shadow pass
## (Viewport.get_render_info). Rows are booked per area (audio_director's area) and printed as averages and maxima.
## `--draw309-census`: at the end, every GeometryInstance3D that is visible in the tree and inside the camera frustum,
## booked by the script/node that owns it, with counts of: shadow casters, shadow-only meshes, meshes past their
## visibility_range_end, multimesh instances, and distinct materials.
var wait := 20.0
var secs := 30.0
var quit := false
var census := false
var shot := ""       # `--draw309-shot=<png>`: save the last frame of the window
var wf := 0          # `--draw309-wait-frames=N`: count the window in frames instead
var nf := 20         # `--draw309-frames=N`
var t := 0.0
var done := false
var rows := {}      # area -> [frames, vis_obj, vis_prim, vis_draw, sh_obj, sh_draw, max_draw, max_sh_draw]
var _dir: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--draw309-log="): secs = float(a.substr(14))
		if a.begins_with("--draw309-wait="): wait = float(a.substr(15))
		if a == "--draw309-quit": quit = true
		if a == "--draw309-census": census = true
		if a.begins_with("--draw309-shot="): shot = a.substr(15)
		if a.begins_with("--draw309-wait-frames="): wf = int(a.substr(22))
		if a.begins_with("--draw309-frames="): nf = int(a.substr(17))

func _area() -> String:
	if not is_instance_valid(_dir):
		_dir = null
		for n in get_tree().root.find_children("*", "Node", true, false):
			if n.get_script() and (n.get_script() as Script).resource_path.ends_with("audio_director.gd"): _dir = n; break
	return String(_dir.get("area")) if _dir else "?"

var _beat := 0
func _process(dt: float) -> void:
	t += dt
	_beat += 1
	if wf > 0:                       # frame windows (software GL draws the PC level at ~0.3 fps)
		if _beat < wf or done: return
	elif t < wait or done: return
	var vp := get_viewport()
	var a := _area() if Engine.get_process_frames() % 30 == 0 or not rows.has("_last") else String(rows["_last"])
	rows["_last"] = a
	var r: Array = rows.get(a, [0, 0, 0, 0, 0, 0, 0, 0])
	var vo := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	var vpr := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var vd := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var so := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	var sd := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	r[0] += 1; r[1] += vo; r[2] += vpr; r[3] += vd; r[4] += so; r[5] += sd; r[6] = maxi(r[6], vd); r[7] = maxi(r[7], sd)
	rows[a] = r
	if (wf > 0 and _beat >= wf + nf) or (wf <= 0 and t >= wait + secs):
		done = true; _report()
		if census: _census()
		if shot != "": get_viewport().get_texture().get_image().save_png(shot); print("[draw309] shot ", shot)
		if quit: get_tree().quit()

func _report() -> void:
	for a in rows:
		if a == "_last": continue
		var r: Array = rows[a]
		var n := float(maxi(1, r[0]))
		print("[draw309] AREA %s frames %d: visible objects %.0f, primitives %.0f, draw calls %.0f (max %d); shadow objects %.0f, shadow draw calls %.0f (max %d)" % [
			a, r[0], r[1] / n, r[2] / n, r[3] / n, r[6], r[4] / n, r[5] / n, r[7]])

static func owner_key(n: Node) -> String:
	var p := n.get_parent()
	var path := []
	while p and p.get_script() == null:
		if path.size() < 1 and not String(p.name).begins_with("@"): path.append(String(p.name))
		p = p.get_parent()
	var f: String = (p.get_script() as Script).resource_path.get_file() if p else "?"
	return "%s%s" % [f, ("/" + path[0]) if path.size() else ""]

## Book the geometry the camera would draw (in the frustum, inside its visibility range, on a drawn layer) per owner:
## nodes, draw calls (surfaces; a multimesh is one per surface), how many of them are tiny on a 1080p screen (under
## 1.5 px across), shadow casters within the sun's shadow distance (the shadow pass also takes off-screen ones;
## counted separately), shadow-only meshes, and distinct materials.
func _census() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var planes := cam.get_frustum()
	var cp := cam.global_position
	var px_k := 1080.0 / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))     # pixels per metre at 1 m (1080p tall)
	var sun_d := 0.0
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if (l as DirectionalLight3D).shadow_enabled and l.is_visible_in_tree(): sun_d = maxf(sun_d, (l as DirectionalLight3D).directional_shadow_max_distance)
	var by := {}   # key -> [nodes, draws, tiny, sh_cast, sh_only, offscreen_casters, mats]
	var mats_all := {}
	var tot := [0, 0, 0, 0, 0, 0]
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or (gi.layers & cam.cull_mask) == 0: continue
		var aabb := gi.global_transform * gi.get_aabb()
		var c := aabb.get_center(); var e := aabb.size * 0.5
		var inside := true
		for pl in planes:
			var rr := absf(pl.normal.x) * e.x + absf(pl.normal.y) * e.y + absf(pl.normal.z) * e.z
			if pl.distance_to(c) > rr: inside = false; break
		var d := c.distance_to(cp)
		var in_range := (gi.visibility_range_end <= 0.0 or d <= gi.visibility_range_end + gi.visibility_range_end_margin) and d >= gi.visibility_range_begin
		if not in_range: continue
		var so := gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var caster := gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < sun_d + e.length()
		var drawn := inside and not so
		if not drawn and not caster: continue
		var surf := 1
		var mesh: Mesh = null
		if gi is MeshInstance3D: mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh: mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if gi.has_meta(&"draw498"): continue   # its shadow is in a draw498 batch: draws nothing itself
		if mesh == null and gi is MeshInstance3D: continue
		if mesh: surf = maxi(1, mesh.get_surface_count())
		var k := owner_key(gi)
		var r: Array = by.get(k, [0, 0, 0, 0, 0, 0, {}])
		if drawn:
			r[0] += 1; r[1] += surf; tot[0] += 1; tot[1] += surf
			if e.length() * 2.0 * px_k / maxf(d, 0.1) < 1.5 and not (gi is MultiMeshInstance3D): r[2] += 1; tot[2] += 1
		if caster: r[3] += surf; tot[3] += surf
		if so: r[4] += 1; tot[4] += 1
		if caster and not inside: r[5] += surf; tot[5] += surf
		if gi is MeshInstance3D and mesh:
			for si in mesh.get_surface_count():
				var m: Material = (gi as MeshInstance3D).get_active_material(si)
				if m: (r[6] as Dictionary)[m.get_rid()] = true; mats_all[m.get_rid()] = true
		by[k] = r
	print("[draw309] CENSUS drawn nodes %d, draw calls %d (tiny %d), shadow-pass draws within %.0f m %d (off-screen %d), shadow-only %d, materials %d" % [tot[0], tot[1], tot[2], sun_d, tot[3], tot[5], tot[4], mats_all.size()])
	var ks := by.keys(); ks.sort_custom(func(x, y): return by[x][1] + by[x][3] > by[y][1] + by[y][3])
	for k in ks.slice(0, 45):
		var r3: Array = by[k]
		print("[draw309]   draws %5d nodes %5d tiny %4d | shadow draws %5d off-screen %5d shadow-only %4d | mats %4d  %s" % [r3[1], r3[0], r3[2], r3[3], r3[5], r3[4], (r3[6] as Dictionary).size(), k])
