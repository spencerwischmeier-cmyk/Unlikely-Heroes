extends Node
## gap379 hole/crack scan (test tool).
##   1. `--gap379-shots=<dir>` (xvfb + gl_compatibility + --draw309-pc): the background turns pure magenta (sky, fog,
##      glow and grade off for the probe only), Vesk/HUD hidden, and from every route spot (the level's debug spots
##      and checkpoints, set on the floor under them) a player-height camera 4 m behind and 2.2 m up looks out in 4
##      directions (fov 90; `--gap379-dirs=n`), 10 deg down; spots within 10 m of a kept one are skipped. Saves <dir>/<spot>_<k>.png plus <dir>/cams.json (camera transform, fov, size).
##      Anything magenta that is NOT open sky is a hole into nothing: gap379_holes.py finds the small enclosed
##      magenta islands and thin magenta cracks and writes holes.json (frame, pixels in and around each hole).
##   2. `--gap379-locate=<holes.json>` (headless is fine): casts the camera ray through each hole's rim pixels and
##      prints what it hits (world point, collider path, nearest visible mesh), so a hole can be found and fixed.
## `--gap379-auto` runs both in one go (shots, then the python finder, then locate).
## `--gap379-wait=s` (default 40), `--gap379-only=spot,spot`, `--gap379-size=WxH` (480x270).
var args := OS.get_cmdline_user_args()
var gtime := 0.0

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func spots() -> Dictionary:
	var L = Game.level
	var out := {}
	var space := (L as Node3D).get_world_3d().direct_space_state
	var raw := {}
	for k in L.debug_spots: raw[String(k)] = L.debug_spots[k][0]
	var i := 0
	for c in L.checkpoints:
		raw["cp%02d" % i] = c.pos; i += 1
	var kept: Array = []     # spots closer than 10 m to a kept one add nothing new: skip them
	for k in raw:
		var p: Vector3 = raw[k]
		if kept.any(func(q): return q.distance_to(p) < 10.0): continue
		kept.append(p)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 4, 0), 1))
		if hit.is_empty(): continue
		out[k] = hit.position
	return out

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var wait := float(_arg("--gap379-wait", "40"))
	var shots := _arg("--gap379-shots")
	if shots != "" or args.has("--gap379-shots"): get_viewport().disable_3d = true
	while gtime < wait: await get_tree().physics_frame
	if _arg("--gap379-locate") != "": _locate(_arg("--gap379-locate"))
	elif shots != "":
		await _shots(shots)
		if args.has("--gap379-auto"):     # find the holes (python) and locate them in the same run
			var py := ProjectSettings.globalize_path("res://scripts/level/gap379/gap379_holes.py")
			var o := []
			OS.execute("python3", [py, shots, shots + "/holes.json"], o, true)
			print("[gap379] ", "".join(o).strip_edges().replace("\n", "\n[gap379] "))
			_locate(shots + "/holes.json")
	if not args.has("--gap379-stay"): get_tree().quit()

func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var sz := _arg("--gap379-size", "480x270").split("x")
	get_window().size = Vector2i(int(sz[0]), int(sz[1]))
	get_viewport().disable_3d = false
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	if Game.player: Game.player.set_physics_process(false); Game.player.visible = false
	# magenta void: the probe's own environment (the game's grade is untouched in normal runs)
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (we as WorldEnvironment).environment
		if e == null: continue
		e = e.duplicate(); (we as WorldEnvironment).environment = e
		e.background_mode = Environment.BG_COLOR; e.background_color = Color(1, 0, 1); e.background_energy_multiplier = 1.0
		e.fog_enabled = false; e.volumetric_fog_enabled = false; e.glow_enabled = false; e.adjustment_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 1.0; e.tonemap_white = 1.0
	var dirs := int(_arg("--gap379-dirs", "4"))
	var cam := Camera3D.new(); cam.fov = 90.0 if dirs <= 4 else 70.0; cam.far = 4000.0; cam.near = 0.1
	add_child(cam); cam.current = true
	var only := _arg("--gap379-only").split(",", false)
	var cams := {}
	var sp := spots()
	print("[gap379] %d route spots" % sp.size())
	for k in sp:
		if only.size() and not only.has(k): continue
		var p: Vector3 = sp[k]
		for d in dirs:
			var yaw := TAU * d / float(dirs)
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var eye := p - fwd * 4.0 + Vector3(0, 2.2, 0)
			cam.look_at_from_position(eye, eye + fwd * 10.0 + Vector3(0, -1.76, 0), Vector3.UP)
			cam.reset_physics_interpolation()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var name := "%s_%d" % [k, d]
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
			cams[name] = { "xf": var_to_str(cam.global_transform), "fov": cam.fov, "size": [get_viewport().size.x, get_viewport().size.y] }
	var fo := FileAccess.open(dir + "/cams.json", FileAccess.WRITE); fo.store_string(JSON.stringify(cams)); fo.close()
	print("[gap379] %d shots -> %s" % [cams.size(), dir])

func _ray(xf: Transform3D, fov: float, space: PhysicsDirectSpaceState3D, pix: Array, vs: Vector2) -> Dictionary:
	# the shot camera's ray through a pixel, worked out from its transform (Camera3D.project_ray_* goes through the
	# interpolated transform and this viewport's size, neither of which is the shot's); fov is vertical (keep height)
	var t := tan(deg_to_rad(fov) * 0.5)
	var v := Vector3((2.0 * (pix[0] + 0.5) / vs.x - 1.0) * t * vs.x / vs.y, -(2.0 * (pix[1] + 0.5) / vs.y - 1.0) * t, -1.0)
	var o := xf.origin; var d := (xf.basis * v).normalized()
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 400.0, 1))
	if hit.is_empty(): return {}
	return { "pos": hit.position, "dist": o.distance_to(hit.position), "col": hit.collider }

## per hole: the nearest rim hit (what surrounds it) and the inner rays (what the physics world has behind the void).
## SUSPECT = inner rays hit something no further than 3 m past the rim: the renderer shows void where the level has
## a surface (a mesh gap over a collider, a missing face). Inner rays that hit nothing or far beyond = open sky.
func _locate(file: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var cams: Dictionary = data.cams
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var outp := file.get_basename() + "_located.tsv"
	var fo := FileAccess.open(outp, FileAccess.WRITE)
	fo.store_line("id\tframe\tpx\tarea\tkind\tverdict\trim_hit\trim_dist\tinner_hits\tinner_dist\tcollider")
	var nsus := 0
	for h in data.holes:
		var c: Dictionary = cams[h.frame]
		var xf: Transform3D = str_to_var(c.xf)
		var vs := Vector2(c.size[0], c.size[1])
		var rim := {}
		for rp in h.rim:
			var r := _ray(xf, c.fov, space, rp, vs)
			if r.size() and (rim.is_empty() or r.dist < rim.dist): rim = r
		var ni := 0; var idist := 0.0; var icol := ""
		for ip in h.get("inner", []):
			var r := _ray(xf, c.fov, space, ip, vs)
			if r.is_empty(): continue
			ni += 1; idist += r.dist
			if icol == "" and r.col is Node: icol = str((r.col as Node).get_path()).right(90)
		if ni: idist /= ni
		var verdict := "sky"
		if rim.size() and ni and idist < rim.dist + 3.0: verdict = "SUSPECT"; nsus += 1
		elif ni: verdict = "far"
		var rp3: Vector3 = rim.pos if rim.size() else Vector3.ZERO
		fo.store_line("%d\t%s\t%s\t%d\t%s\t%s\t%.2f,%.2f,%.2f\t%.1f\t%d/%d\t%.1f\t%s" % [h.id, h.frame, str(h.c), h.area, h.kind, verdict,
			rp3.x, rp3.y, rp3.z, rim.get("dist", -1.0), ni, h.get("inner", []).size(), idist, icol])
	fo.close()
	print("[gap379] located %d holes, %d SUSPECT -> %s" % [data.holes.size(), nsus, outp])
