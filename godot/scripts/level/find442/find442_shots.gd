extends Node
## find442 stills (`--find442-shots=<dir>`, xvfb GL compat, with --no-title --no-bots --no-cutscenes --no-capture
## --save=<scratch>; `--find442-at=<washer id>` (default w3), `--find442-dist=<m>` (default 11)): stands Vesk DIST m from
## the washer with the camera turned away, then turns it to face the washer (the first sighting) and saves
## <dir>/NN.png every 0.1 s for 1.5 s. Run once with and once with --no-find442 for the pair. Quits after.
var dir := ""
var at := "w3"
var dist := 11.0
var probe := false     # `--find442-probe`: every washer/page in turn (headless ok): turned to face it, is it spotted within 1.5 s?

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--find442-shots="): dir = a.substr(16)
		if a.begins_with("--find442-at="): at = a.substr(13)
		if a.begins_with("--find442-dist="): dist = float(a.substr(15))
		if a == "--find442-probe": probe = true
	_run.call_deferred()

func _place(pos: Vector3, yaw: float) -> void:
	var pl: Node3D = Game.player
	pl.global_position = pos; pl.velocity = Vector3.ZERO
	if "face_yaw" in pl: pl.face_yaw = yaw
	if Game.cam and "yaw" in Game.cam:
		Game.cam.yaw = yaw; Game.cam.pitch = -0.12
		if Game.cam.has_method("snap"): Game.cam.snap(pl)

func _run() -> void:
	if dir != "": DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(10.0).timeout
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if probe:
		var f442: Node = Game.level.get_node_or_null("Find442")
		var ids := []
		for it in col.items: ids.append([it.id, (it.node as Node3D).global_position])
		for e in ids:
			var r = await _face(e[1])
			if r == null: print("[find442-probe] %s no open spot %.0f m" % [e[0], dist]); continue
			var n0: int = f442.stats.spotted
			var t0 := Time.get_ticks_msec()
			var got := false
			while Time.get_ticks_msec() - t0 < 1500:
				await get_tree().process_frame
				if f442.stats.spotted > n0: got = true; break
			print("[find442-probe] %s %s after %.2f s" % [e[0], "SPOTTED" if got else "missed", (Time.get_ticks_msec() - t0) / 1000.0])
		get_tree().quit(); return
	var tgt := Vector3.INF
	for it in col.items: if it.id == at: tgt = (it.node as Node3D).global_position
	if tgt == Vector3.INF: print("[find442-shots] no ", at); get_tree().quit(); return
	if await _face(tgt) == null: print("[find442-shots] no open spot"); get_tree().quit(); return
	for n in 16:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [dir, n])
		await get_tree().create_timer(0.1).timeout
	print("[find442-shots] done ", dir)
	get_tree().quit()

## stands Vesk dist m off tgt (an open floor spot with a clear line), turned away, then turns him to face it
func _face(tgt: Vector3):
	# a floor spot dist m off, on the side with the most open line to the washer
	var space := Game.player.get_world_3d().direct_space_state
	var best := Vector3.INF
	for k in 16:
		var a := k * TAU / 16.0
		var p := tgt + Vector3(sin(a), 0, cos(a)) * dist
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p + Vector3(0, -8, 0), 1)
		var h := space.intersect_ray(q)
		if h.is_empty(): continue
		var f: Vector3 = h.position
		var los := PhysicsRayQueryParameters3D.create(f + Vector3(0, 1.6, 0), tgt, 1)
		if not space.intersect_ray(los).is_empty(): continue
		if absf(f.y - tgt.y) > 4.0: continue
		best = f; break
	if best == Vector3.INF: return null
	var face := atan2(tgt.x - best.x, tgt.z - best.z)
	_place(best + Vector3(0, 0.2, 0), face + PI)
	await get_tree().create_timer(1.5).timeout
	_place(best + Vector3(0, 0.2, 0), face)
	return best
