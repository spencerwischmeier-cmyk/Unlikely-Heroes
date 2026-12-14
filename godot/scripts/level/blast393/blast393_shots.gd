extends Node
## blast393 stills and timing (dev). With --no-title --no-bots --no-cutscenes --no-capture --fixed-fps 30.
##   `--blast393-shots=<prefix>` (a real renderer: xvfb + gl_compatibility): one blast in Dock Plaza's busiest patch of
##       flags, bunting, plants and lamps. Saves <prefix>_before.png (the frame before), <prefix>_t012/_t030/_t070.png
##       (0.12 / 0.3 / 0.7 s after), 1280x720. Run once with --no-blast393 for the before set (same view, same blast).
##   `--blast393-cost` (headless is fine): 24 blasts (size 1.0) at the same spot 1.5 s apart, then prints the mean
##       process frame time in the second after each blast and blast393's own script time. Run with and without
##       --no-blast393 for the pair.
## Quits when done.
const B := preload("res://scripts/level/blast393/blast393.gd")
const FIXED := Vector3(18.4, 2.5, 40.0)        # wind225_shots' plaza patch (flags, bunting, plants, lamps)
const CAM_OFF := Vector3(-9.0, 3.2, -7.5)
var L: Node
var prefix := ""
var cost := false
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--blast393-shots="): prefix = a.substr(17)
		if a == "--blast393-cost": cost = true
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

## the plaza's busiest 8 m patch of pushable things (separate pieces count fully, grass a little), on its floor
func _spot() -> Vector3:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--b393-at="):
			var v := a.substr(10).split(",")
			return Vector3(float(v[0]), float(v[1]), float(v[2]))
	var b = B.inst
	if b == null: return FIXED
	b._build_reg()
	var isl: Rect2 = L.islands.get("plaza", Rect2(-22, 14, 44, 32))
	var fy: float = float(L.heights.get("plaza", 0.0))
	var near: Array = []
	for e: Array in b._reg:
		var bx: AABB = e[0]
		if bx.grow(12.0).has_point(Vector3(clampf(bx.get_center().x, isl.position.x, isl.end.x), fy + 1.0, clampf(bx.get_center().z, isl.position.y, isl.end.y))): near.append(e)
	var best := []
	var x := isl.position.x + 2.0
	while x < isl.end.x - 1.0:
		var z := isl.position.y + 2.0
		while z < isl.end.y - 1.0:
			var c := Vector3(x, fy + 0.4, z)
			var sl := { c = c, age = 0.0, amp = 1.0, R = 9.5, reach = PackedFloat32Array([9.8, 9.8, 9.8, 9.8, 9.8, 9.8, 9.8, 9.8]) }
			var sc := 0.0
			for e: Array in near:
				var bx: AABB = e[0]
				var p := Vector3(clampf(c.x, bx.position.x, bx.end.x), clampf(c.y, bx.position.y, bx.end.y), clampf(c.z, bx.position.z, bx.end.z))
				if B.weight(sl, p) > 0.05: sc += 0.1 if String(e[1]) == "grass_tuft" else 1.0
			best.append([sc, c])
			z += 3.0
		x += 3.0
	best.sort_custom(func(p, q): return p[0] > q[0])
	print("[blast393] busiest plaza spots: ", best.slice(0, 5))
	if best.is_empty(): return FIXED
	var c: Vector3 = best[0][1]
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.5, 0), c + Vector3(0, -3, 0))
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	return (h.position as Vector3) + Vector3(0, 0.4, 0) if not h.is_empty() else c

## 10-13 m off, 3-5 m up, with a clear line to the blast
func _cam_at(c: Vector3) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var best := c + CAM_OFF; var bs := -1e9
	for i in 16:
		var a := i * TAU / 16.0
		for dist: float in [10.0, 13.0]:
			for up: float in [3.0, 5.0]:
				var p := c + Vector3(cos(a), 0, sin(a)) * dist + Vector3(0, up, 0)
				var sc := 0.0
				for t: Vector3 in [c + Vector3(0, 1.2, 0), c + Vector3(0, 0.3, 0), p.lerp(c, 0.5)]:
					var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, t))
					if h.is_empty() or (h.position as Vector3).distance_to(t) < 1.0: sc += 1.0
				sc -= absf(dist - 11.0) * 0.05
				if sc > bs: bs = sc; best = p
	return best

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(200)
	var c := _spot()
	Game.player.global_position = c + Vector3(3.0, 1.0, 3.0)      # (react props wake near Vesk)
	await _frames(30)
	if OS.get_cmdline_user_args().has("--b393-burst"):
		await _burst(c)
	elif cost:
		await _cost(c)
	else:
		await _shots(c)
	get_tree().quit()

func _shots(c: Vector3) -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 62.0; L.add_child(cam); cam.current = true
	cam.global_position = _cam_at(c)
	cam.look_at(c + Vector3(0, 1.4, 0))
	# the blast goes off between the camera and the patch (~6 m out), so the near flags, bunting and props are in reach
	var f := -cam.global_transform.basis.z; f.y = 0.0
	var mid := cam.global_position + f.normalized() * 6.0
	var q := PhysicsRayQueryParameters3D.create(mid + Vector3(0, 2, 0), mid + Vector3(0, -8, 0))
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if not h.is_empty(): c = (h.position as Vector3) + Vector3(0, 0.4, 0)
	print("[blast393] camera %s, blast at %s" % [cam.global_position.snapped(Vector3.ONE * 0.1), c.snapped(Vector3.ONE * 0.1)])
	Game.player.visible = false
	await _frames(45)
	await _save("before")
	FX.explosion(c, 1.0)
	var at := 0
	for e: Array in [[4, "t012"], [9, "t030"], [21, "t070"]]:
		await _frames(int(e[0]) - at); at = int(e[0])
		await _save(String(e[1]))
	var b = B.inst
	print("[blast393] shots at %s (%s) -> %s_*.png; %s" % [c.snapped(Vector3.ONE * 0.1), "on" if b else "off", prefix, b.history if b else []])

func _save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_width() != 1280: img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	img.save_png("%s_%s.png" % [prefix, tag])

func _cost(c: Vector3) -> void:
	var sum := 0.0; var n := 0
	var quiet_sum := 0.0; var qn := 0
	for k in 24:
		FX.explosion(c + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 1.0)
		for f in 45:
			await _frames(1)
			var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			if f < 30: sum += ms; n += 1
			else: quiet_sum += ms; qn += 1
	var b = B.inst
	print("[blast393] cost (%s): process %.3f ms/frame in the second after a blast, %.3f ms in the quiet half-second after; blast393 script %s us total over %s blasts (%s live frames)" % [
		"on" if b else "off", sum / maxf(1, n), quiet_sum / maxf(1, qn), b.stats.cost_us if b else 0, b.stats.blasts if b else 0, b.stats.frames_live if b else 0])
	if b: print("[blast393] stats ", b.stats)

## `--blast393-cost --b393-burst`: 8 rounds of 6 explosions (size 1.0, 2-7 m apart) on one tick, as a fight's multi-kill;
## prints the time of the 6 calls themselves, the worst process frame in the 5 frames after, and blast393's worst frame
func _burst(c: Vector3) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 393
	var calls: Array = []; var peaks: Array = []
	for r in 8:
		var t0 := Time.get_ticks_usec()
		for i in 6:
			var a := rng.randf() * TAU
			FX.explosion(c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, 3.5), 1.0)
		calls.append((Time.get_ticks_usec() - t0) / 1000.0)
		var pk := 0.0
		for f in 5:
			await _frames(1)
			pk = maxf(pk, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		peaks.append(pk)
		await _frames(55)
	calls.sort(); peaks.sort()
	var b = B.inst
	print("[blast393] burst (%s): 6 explosions on one tick x8: the calls %s ms (median %.2f, worst %.2f); worst process frame after %s ms; blast393 worst frame %s us, total %s us; %s" % [
		"on" if b else "off", calls.map(func(v): return snappedf(v, 0.01)), calls[4], calls[7], peaks.map(func(v): return snappedf(v, 0.1)),
		b.stats.peak_us if b else 0, b.stats.cost_us if b else 0, b.stats if b else {}])
	if b:
		var fu: Array = b.frame_us.duplicate(); fu.sort()
		if not fu.is_empty(): print("[blast393] frames with blast work: %d, median %d us, p90 %d us, over 1 ms %d" % [fu.size(), fu[fu.size() / 2], fu[int(fu.size() * 0.9)], fu.filter(func(v): return v > 1000).size()])
		for k in b.job_us:
			var a: Array = b.job_us[k]; a.sort()
			print("[blast393] %s: %d jobs, median %d us, p90 %d us, max %d us" % [k, a.size(), a[a.size() / 2], a[int(a.size() * 0.9)], a[-1]])
