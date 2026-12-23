extends Node
## atmos495 survey stills (`--atmos495-shots=<dir>`, dev; xvfb + gl_compatibility + `--quality=pc --draw309-pc
## --no-title --no-cutscenes --no-bots`). Changes nothing in the game. For every story zone (duplicate rects once) it
## finds the island edge outward from the level's middle (2 m steps, a ray down each step) and takes:
##   out   at the edge, looking out at the horizon (tilt +2)
##   up    from the zone's middle, looking out and up (tilt +38)
##   down  at the edge, looking out and down over the cloud sea (tilt -26)
##   side  at the edge, looking along the rim (out turned 75 deg)
##   boss  (zones before the arena) toward the Crane Bot arena
##   look  sky429's four lookouts (toward the far districts)
## Each still is <dir>/<zone>_<kind>.png (960x540 window); a second frame 4 s later gives `motion` = share of 1/4-size
## pixels that changed by more than 6/255 (what moves in the view). <dir>/views.tsv lists camera, direction, motion.
## `--atmos495-only=<kind>,..` keeps those kinds; `--atmos495-zones=a,b` those zones. <dir>/done.txt when finished.
var L: Node3D
var dir := ""
const F := preload("res://scripts/level/flake265/flake265.gd")
const ARENA := Vector3(0, 12, -84)
## kind `look`: sky429's four lookouts (sky429_shots.gd VIEWS), where the far districts fill the view:
## [Vesk's spot (camera 2.2 m over it), outward (x, z), tilt, fov]
const LOOKS := {
	"dish_out": [Vector3(17, 20.1, -31), Vector2(-0.61, -0.79), 10.0, 70.0],
	"west_out": [Vector3(-44, 0.1, 40), Vector2(-1, 0.1), 0.0, 70.0],
	"pier_out": [Vector3(64, 6.1, -38), Vector2(1, 0.15), 0.0, 70.0],
	"junk_out": [Vector3(20, 0.5, 110), Vector2(0.5, 0.86), -4.0, 70.0],
	"smoke_near": [Vector3(-20, 18.0, -150), Vector2(-0.5, -0.87), 4.0, 50.0],   # (check) in the air, toward the district at (-60, 8, -230)
	"docks_up": [Vector3(64, 6.1, -38), Vector2(1, 0.3), 14.0, 70.0],   # (atmos497) Pier A's end, up toward the gulls over the docks
}
var kinds := ["out", "up", "down", "side", "boss", "look"]
var zones_only: Array = []
var pair := OS.get_cmdline_user_args().has("--atmos495-pair")   # each view twice: <name>_off.png (atmos495 hidden) then <name>.png

var node_name := "Atmos495"                                      # `--atmos495-node=<name>`: whose pieces the pair hides (Atmos496)

func _atm(v: bool) -> void:
	var a := L.get_node_or_null(node_name)
	if a and a.has_method("set_shown"): a.set_shown(v)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--atmos495-only="): kinds = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--atmos495-zones="): zones_only = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--atmos495-node="): node_name = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _cam() -> Camera3D:
	var cam: Camera3D = get_node_or_null("ShotCam")
	if cam == null:
		cam = Camera3D.new(); cam.name = "ShotCam"; add_child(cam); cam.far = 4000.0
	return cam

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return L.get_world_3d().direct_space_state.intersect_ray(q)

## the island edge from c along o: last step with ground under it
func _edge(c: Vector3, o: Vector3) -> Vector3:
	var last := c; var miss := 0
	for i in 60:
		var p := c + o * (2.0 * i)
		var h := _ray(p + Vector3(0, 8, 0), p + Vector3(0, -10, 0))
		if h.is_empty():
			miss += 1
			if miss >= 2: break
		else:
			miss = 0; last = Vector3(p.x, (h.position as Vector3).y, p.z)
	return last

func _wait(sec: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		if not await F.frame(self): return false
	return true

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

static func _motion(a: Image, b: Image) -> float:
	var x := a.duplicate() as Image; var y := b.duplicate() as Image
	var w := x.get_width() / 4; var hh := x.get_height() / 4
	x.resize(w, hh, Image.INTERPOLATE_BILINEAR); y.resize(w, hh, Image.INTERPOLATE_BILINEAR)
	var n := 0
	for j in hh:
		for i in w:
			var ca := x.get_pixel(i, j); var cb := y.get_pixel(i, j)
			if maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) > 6.0 / 255.0: n += 1
	return float(n) / float(w * hh)

func _shot(name_: String, from: Vector3, dir_: Vector3, tilt: float, fov := 70.0) -> bool:
	if FileAccess.file_exists("%s/%s.png" % [dir, name_]) and (not pair or FileAccess.file_exists("%s/%s_off.png" % [dir, name_])):
		return true                  # resume: a killed run (memory) picks up where it stopped
	if pair and OS.get_cmdline_user_args().has("--atmos495-tight"):
		return await _shot_tight(name_, from, dir_, tilt, fov)
	if pair:
		_atm(false)
		if not await _shot1(name_ + "_off", from, dir_, tilt, fov): return false
		_atm(true)
	return await _shot1(name_, from, dir_, tilt, fov)

## (atmos508) `--atmos495-tight`: the pair three frames apart (on, then off), so moving things barely move between them;
## `--atmos495-fov=<deg>` narrows every view
func _shot_tight(name_: String, from: Vector3, dir_: Vector3, tilt: float, fov: float) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--atmos495-fov="): fov = float(a.get_slice("=", 1))
	var cam := _cam(); cam.fov = fov; cam.current = true
	cam.global_position = from
	var o := Vector3(dir_.x, 0, dir_.z).normalized()
	cam.look_at(from + o * 100.0 + Vector3(0, tan(deg_to_rad(tilt)) * 100.0, 0))
	_atm(true)
	if not await _wait(1.2): return false
	var a: Image = await _grab()
	if OS.get_cmdline_user_args().has("--atmos495-draws"):
		print("[atmos495draws] %s draws %d objects %d prims %d" % [name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	_atm(false)
	for i in 3: if not await F.frame(self): return false
	var b: Image = await _grab()
	_atm(true)
	a.save_png("%s/%s.png" % [dir, name_]); b.save_png("%s/%s_off.png" % [dir, name_])
	print("[atmos495shots] %s tight pair, change %.4f" % [name_, _motion(a, b)])
	return true

func _shot1(name_: String, from: Vector3, dir_: Vector3, tilt: float, fov := 70.0) -> bool:
	var cam := _cam(); cam.fov = fov; cam.current = true
	cam.global_position = from
	var o := Vector3(dir_.x, 0, dir_.z).normalized()
	cam.look_at(from + o * 100.0 + Vector3(0, tan(deg_to_rad(tilt)) * 100.0, 0))
	if not await _wait(1.2): return false
	if OS.get_cmdline_user_args().has("--atmos495-log"):
		for e in L.find_children("Atmos495Smoke*", "CPUParticles3D", true, false):
			var pe := e as CPUParticles3D
			var sp := cam.unproject_position(pe.global_position)
			print("[atmos495shots] %s %s at %s px %s behind %s vis %s emit %s life %.1f amt %d scale %.2f-%.2f speed %.2f mesh %s" % [name_, pe.name,
				pe.global_position.snapped(Vector3.ONE * 0.1), sp.snapped(Vector2.ONE), cam.is_position_behind(pe.global_position), pe.is_visible_in_tree(),
				pe.emitting, pe.lifetime, pe.amount, pe.scale_amount_min, pe.scale_amount_max, pe.speed_scale, (pe.mesh as QuadMesh).size])
	var a: Image = await _grab()
	a.save_png("%s/%s.png" % [dir, name_])
	if OS.get_cmdline_user_args().has("--atmos495-draws"):   # (atmos508) what the frame drew: a layer must add no draws
		print("[atmos495draws] %s draws %d objects %d prims %d" % [name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if not await _wait(4.0): return false
	var b: Image = await _grab()
	var m := _motion(a, b)
	var row := "%s\t%s\t%s\t%.1f\t%.4f" % [name_, str(from.snapped(Vector3.ONE * 0.1)), str(o.snapped(Vector3.ONE * 0.01)), tilt, m]
	var vp := dir + "/views.tsv"
	var vf := FileAccess.open(vp, FileAccess.READ_WRITE) if FileAccess.file_exists(vp) else FileAccess.open(vp, FileAccess.WRITE)
	if vf.get_length() == 0: vf.store_string("name\tcam\tdir\ttilt\tmotion\n")
	vf.seek_end(); vf.store_string(row + "\n"); vf.close()
	print("[atmos495shots] %s motion %.4f" % [name_, m])
	return true

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for i in 4000:
		if not await F.frame(self): return
		var S0: Node = L.get_node_or_null("Sky208")
		if i > 120 and (S0 == null or S0.stats.ready): break
		if Time.get_ticks_msec() - t0 > 150000: break         # the traffic is settled enough for stills by then
	print("[atmos495shots] start after %d ms" % (Time.get_ticks_msec() - t0))
	if not await _wait(2.0): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = Vector3(0, -400, 0)
	# (atmos508) `--atmos495-ring=<bearing>,<bearing>..` (degrees) with `--atmos495-ring-y=<m>`: views from above the
	# middle of the sky city's tower ring, out along each bearing, instead of the zone views
	var ring := ""; var ring_y := 70.0; var ring_tilt := -7.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--atmos495-ring="): ring = a.get_slice("=", 1)
		if a.begins_with("--atmos495-ring-y="): ring_y = float(a.get_slice("=", 1))
		if a.begins_with("--atmos495-ring-tilt="): ring_tilt = float(a.get_slice("=", 1))   # (atmos510) look up from the islands' level
	if ring != "":
		var sw := L.find_child("SkyWorld", false, false) as Node3D
		var c: Vector3 = sw.to_global(Vector3(0, ring_y, -10)) if sw else Vector3(0, ring_y, 0)
		var n508 := L.get_node_or_null("Atmos508")                  # (during the panic) until the ring's cut has spread
		for i in 90:
			if n508 == null: break
			var st: Dictionary = n508.get("stats")
			if int(st.towers) > 0 and (int(st.out) >= 100 or (int(st.out) == 0 and not n508.is_processing())): break   # cut spread, or lit again
			if not await _wait(1.0): return
		print("[atmos495shots] ring: atmos508 ", n508.get("stats") if n508 else "off")
		for b in ring.split(","):
			var r := deg_to_rad(float(b))
			var o: Vector3 = (sw.global_transform.basis * Vector3(sin(r), 0, -cos(r))) if sw else Vector3(sin(r), 0, -cos(r))
			if not await _shot("ring_%s" % b, c, o, ring_tilt): return
		var dn := FileAccess.open(dir + "/done.txt", FileAccess.WRITE); dn.store_string("done\n"); dn.close()
		get_tree().quit(0); return
	var zs: Array = Game.level.zones if Game.level and "zones" in Game.level else []
	var cs: Array = []; var ids: Array = []; var seen := {}
	var mid := Vector3.ZERO
	for z in zs:
		var r: Rect2 = z.rect
		var key := str(r)
		if seen.has(key): continue
		seen[key] = true
		cs.append(Vector3(r.get_center().x, float(z.get("y", 0.0)), r.get_center().y)); ids.append(String(z.id))
		mid += cs[-1]
	mid /= maxf(1.0, cs.size())
	var arena_i := ids.find("yard")       # the Crane Yard arena zone
	for k in cs.size():
		var id: String = ids[k]
		if not zones_only.is_empty() and not zones_only.has(id): continue
		var c: Vector3 = cs[k]
		var o := Vector3(c.x - mid.x, 0, c.z - mid.z)
		if o.length() < 5.0: o = Vector3(0, 0, 1)
		o = o.normalized()
		var g := _ray(c + Vector3(0, 6, 0), c + Vector3(0, -6, 0))
		if not g.is_empty(): c.y = (g.position as Vector3).y
		var e := _edge(c, o)
		var up := Vector3(0, 2.2, 0)
		if kinds.has("out") and not await _shot(id + "_out", e + up - o * 2.0, o, 2.0): return
		if kinds.has("up") and not await _shot(id + "_up", c + up, o, 38.0): return
		if kinds.has("down") and not await _shot(id + "_down", e + up, o, -26.0): return
		if kinds.has("side"):
			var s := o.rotated(Vector3.UP, deg_to_rad(75.0))
			if not await _shot(id + "_side", e + up - o * 1.0, s, 3.0): return
		if kinds.has("boss") and (arena_i < 0 or k < arena_i):
			var to := ARENA - c
			if Vector2(to.x, to.z).length() > 30.0:
				var tilt := rad_to_deg(atan2(ARENA.y - (c.y + 2.2), Vector2(to.x, to.z).length()))
				if not await _shot(id + "_boss", c + up, to, tilt, 62.0): return
	if kinds.has("look"):
		for v in LOOKS:
			var lv: Array = LOOKS[v]
			var o2 := Vector3((lv[1] as Vector2).x, 0, (lv[1] as Vector2).y).normalized()
			if not await _shot("look_" + v, (lv[0] as Vector3) + Vector3(0, 2.2, 0) - o2 * 3.0, o2, float(lv[2]), float(lv[3])): return
	var d := FileAccess.open(dir + "/done.txt", FileAccess.WRITE); d.store_string("done\n"); d.close()
	get_tree().quit(0)
