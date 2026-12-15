extends Node
## hornet456 logger (`--hornet456-log=<file>`, under xvfb with a real renderer): do Tin Hornets read against the sky?
## Every SAMPLE s of game time, on the frame just drawn, for each hornet on screen:
##   body    mean luminance of a disc over the hornet (its projected size, core 0.55 of it)
##   ring    mean luminance of a ring round it (1.6..2.4 of its size): what it is seen against
##   con     |body - ring| (displayed sRGB luminance, 0..1); "lost" when under LOST
##   bg      sky (nothing behind it for 400 m) or scen(ery)
##   sun     angle between the hornet and the sun as seen from the lens, degrees ("in the sun" under SUN_DEG)
##   aim     its shot tell is up; then also the aim line's own contrast: mean luminance of 5 points on the line's on-screen
##           path minus their neighbours a few px aside (negative = a dark line, positive = bright)
## Lines: "H <t> <zone> bg <sky|scen> sun <deg> px <radius> body <L> ring <L> con <c> aim <0|1> line <c>". SUM at exit.
## Tiny hornets (under 4 px) are counted, not scored.
const SAMPLE := 0.5
const LOST := 0.06
const SUN_DEG := 12.0
var path := "user://hornet456.log"
var f: FileAccess
var t := 0.0
var next_t := 1.0
var sums := {}            # key -> [n, con sum, lost]
var aim_sum := [0, 0.0, 0]
var crops := ""           # --hornet456-crops=<dir>: save the first 40 samples' surroundings (to check what is scored)
var n_crops := 0
var n_aimshots := 0  # aim samples, |line con| sum, line weaker than 0.04

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hornet456-log"): return true
	return false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hornet456-log="): path = a.get_slice("=", 1)
		if a.begins_with("--hornet456-crops="): crops = a.get_slice("=", 1); DirAccess.make_dir_recursive_absolute(crops)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# hornet456 %s on=%s" % [Time.get_datetime_string_from_system(), str(not OS.get_cmdline_user_args().has("--no-hornet456"))])
	process_priority = 1000

static func is_hornet(b: Node) -> bool:
	return b != null and b.get_script() != null and String(b.get_script().resource_path).ends_with("enemy_hornet.gd")

func _sun_dir() -> Vector3:
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var dl := l as DirectionalLight3D
		if dl.visible and dl.light_energy > 0.2 and dl.shadow_enabled: return dl.global_transform.basis.z.normalized()
	return Vector3.ZERO

func _lum(img: Image, x: int, y: int) -> float:
	var c := img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _disc(img: Image, c: Vector2, r0: float, r1: float) -> float:
	var s := 0.0; var n := 0
	var st := maxf(1.0, r1 / 8.0)
	var y := -r1
	while y <= r1:
		var x := -r1
		while x <= r1:
			var d := sqrt(x * x + y * y)
			if d >= r0 and d <= r1:
				var px := c + Vector2(x, y)
				if px.x >= 0 and px.y >= 0 and px.x < img.get_width() and px.y < img.get_height():
					s += _lum(img, int(px.x), int(px.y)); n += 1
			x += st
		y += st
	return s / maxf(1.0, n)

func _zone() -> String:
	var st: Node = Game.story
	if st and st.index >= 0 and st.index < st.zones.size(): return String(st.zones[st.index].get("id", "?"))
	return "?"

var busy := false
## gather where each hornet is drawn this frame (this node processes last), then read that same frame once it is drawn:
## an image read in _process is the PREVIOUS frame, and under --et-fast the camera moves a lot between frames
func _process(dt: float) -> void:
	t += dt
	if t < next_t or busy: return
	next_t = t + SAMPLE
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var hs := get_tree().get_nodes_in_group("bots").filter(func(b): return is_hornet(b) and not b.get("dead") and b.is_inside_tree())
	if hs.is_empty(): return
	var vr := get_viewport().get_visible_rect().size
	var sun := _sun_dir()
	var space := cam.get_world_3d().direct_space_state
	var zone := _zone()
	var todo: Array = []
	for b in hs:
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position
		if cam.is_position_behind(c): continue
		var sp := cam.unproject_position(c) / vr
		if sp.x < 0 or sp.y < 0 or sp.x >= 1 or sp.y >= 1: continue
		var dist := cam.global_position.distance_to(c)
		var rfrac := 0.5 / (dist * tan(deg_to_rad(cam.fov * 0.5))) * 0.5        # radius as a share of the screen height
		var dir := (c - cam.global_position).normalized()
		var q0 := PhysicsRayQueryParameters3D.create(cam.global_position, c - dir * 0.9); q0.collision_mask = 1
		if not space.intersect_ray(q0).is_empty():
			_add("hidden", 0.0, false); continue
		var q := PhysicsRayQueryParameters3D.create(c + dir * 1.2, c + dir * 400.0); q.collision_mask = 1
		var bg := "sky" if space.intersect_ray(q).is_empty() else "scen"
		var sun_deg := rad_to_deg(dir.angle_to(sun)) if sun != Vector3.ZERO else 180.0
		var aim: bool = b.get("aiming") == true
		var lpts: Array = []
		if aim:
			var al: Node3D = b.get("aim_line")
			if al and al.visible:
				var to: Vector3 = b.get("aim_at")
				for i in 5:
					var p: Vector3 = c.lerp(to, 0.15 + 0.15 * i)
					if cam.is_position_behind(p): continue
					lpts.append([cam.unproject_position(p) / vr, cam.unproject_position(p + (to - c).normalized() * 0.3) / vr])
		todo.append({sp = sp, r = rfrac, bg = bg, sun = sun_deg, aim = aim, lpts = lpts, zone = zone})
	if todo.is_empty(): return
	busy = true
	await RenderingServer.frame_post_draw
	busy = false
	if not is_inside_tree(): return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	var vs := Vector2(img.get_size())
	for e in todo: _score(img, vs, e)

func _score(img: Image, vs: Vector2, e: Dictionary) -> void:
	var sp: Vector2 = e.sp * vs
	var rpx: float = e.r * vs.y
	if rpx < 4.0:
		_add("tiny", 0.0, false); return
	var body := _disc(img, sp, 0.0, rpx * 0.55)
	var ring := _disc(img, sp, rpx * 1.6, rpx * 2.4)
	var con := absf(body - ring)
	var line := 0.0
	if e.aim and not (e.lpts as Array).is_empty():
		var s := 0.0; var n := 0
		for pp in e.lpts:
			var a2: Vector2 = pp[0] * vs
			var a3: Vector2 = pp[1] * vs
			var nrm := (a3 - a2).orthogonal().normalized() * 6.0
			if a2.x < 8 or a2.y < 8 or a2.x > vs.x - 8 or a2.y > vs.y - 8: continue
			s += _lum(img, int(a2.x), int(a2.y)) - 0.5 * (_lum(img, int(a2.x + nrm.x), int(a2.y + nrm.y)) + _lum(img, int(a2.x - nrm.x), int(a2.y - nrm.y))); n += 1
		if n > 0:
			line = s / n
			aim_sum[0] += 1; aim_sum[1] += absf(line)
			if absf(line) < 0.04: aim_sum[2] += 1
	if crops != "" and e.aim and n_aimshots < 4:
		img.save_png("%s/aim_%d_%s_line%03d.png" % [crops, n_aimshots, e.zone, int(line * 1000)]); n_aimshots += 1
	if crops != "" and n_crops < 40 and con < 0.1:   # (the weak ones: what loses a hornet)
		var rr := int(clampf(rpx * 3.0, 24.0, 200.0))
		var rect := Rect2i(Vector2i(sp) - Vector2i(rr, rr), Vector2i(rr * 2, rr * 2)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if rect.size.x > 8 and rect.size.y > 8:
			img.get_region(rect).save_png("%s/%03d_%s_%s_con%03d.png" % [crops, n_crops, e.zone, e.bg, int(con * 1000)]); n_crops += 1
	f.store_line("H %.1f %s bg %s sun %.0f px %.0f body %.3f ring %.3f con %.3f aim %d line %.3f" % [t, e.zone, e.bg, e.sun, rpx, body, ring, con, 1 if e.aim else 0, line])
	_add(e.bg, con, con < LOST)
	if e.sun < SUN_DEG: _add("sun", con, con < LOST)
	if ring > 0.85: _add("glare", con, con < LOST)

func _add(key: String, con: float, lost: bool) -> void:
	if not sums.has(key): sums[key] = [0, 0.0, 0]
	sums[key][0] += 1; sums[key][1] += con
	if lost: sums[key][2] += 1

var done := false
func _exit_tree() -> void:
	if f == null or done: return
	done = true
	for key in sums:
		var s: Array = sums[key]
		f.store_line("SUM %s n %d con %.3f lost %d" % [key, s[0], s[1] / maxf(1.0, s[0]), s[2]])
	f.store_line("SUM aim n %d line %.3f weak %d" % [aim_sum[0], aim_sum[1] / maxf(1.0, aim_sum[0]), aim_sum[2]])
	f.flush()
