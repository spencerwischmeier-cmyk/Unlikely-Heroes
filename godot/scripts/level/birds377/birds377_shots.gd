extends Node
## birds377 stills (dev: `--birds377-shots=<dir>`, under xvfb + gl_compatibility + --draw309-pc (else Device.lite() is on), with --no-title --no-bots --no-cutscenes
## --no-capture --liberate=all; with or without --no-birds377). On the root. The 3D view is switched off while the level
## settles (llvmpipe draws a freed level at ~1 fps), then for each group below: a camera of its own 7 m off the group,
## a still of the birds sitting, Vesk put 1.2 m from them, and a still every 3rd drawn frame for 36 frames (each drawn frame
## is at most 0.05 s of bird time) from a camera that follows the first bird off, then (with the fix) its landing.
const SRC := preload("res://scripts/level/birds377/birds377_src.gd")
const GROUPS := [["plaza_pigeons", Vector3(-18.4, 3.2, 54.5)], ["docks_gulls", Vector3.INF], ["mast_life70", Vector3(22.9, 9.6, -39.7)]]
var dir := ""
var t := 0.0
var busy := false
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--birds377-shots="): dir = a.substr(17)
	if dir == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(dir)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if busy: return
	t += dt
	if t < 1.0: return
	get_viewport().disable_3d = true
	if t < 38.0: return
	busy = true
	_run()

func _snap(name_: String) -> void:
	cam.current = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])

func _birds_near(c: Vector3, r: float) -> Array:
	var out: Array = []
	for v in SRC.collect(Game.level):
		if v.kind == "perch" and (v.n as Node3D).global_position.distance_to(c) < r: out.append(v)
	return out

func _run() -> void:
	cam = Camera3D.new(); cam.fov = 40.0; get_tree().root.add_child(cam)
	var p = Game.player
	for g in GROUPS:
		var c: Vector3 = g[1]
		if c == Vector3.INF:
			var b3 = SRC.node(Game.level, "Birds377")
			if b3 == null or b3.mine.is_empty(): continue
			c = (b3.mine[0].n as Node3D).global_position
		var vs := _birds_near(c, 5.0)
		if vs.is_empty(): print("[birds377-shots] none at ", g[0]); continue
		var b0: Node3D = vs[0].n
		c = b0.global_position
		# Vesk out of the way (12 m), our camera 7 m off the group, a little above
		var side := Vector3(1, 0, 0.4).normalized()
		p.velocity = Vector3.ZERO; p.global_position = c + side * 12.0 + Vector3(0, 0.5, 0)
		cam.global_position = c - side.rotated(Vector3.UP, 1.2) * 3.6 + Vector3(0, 1.4, 0)
		cam.look_at(c + Vector3(0, 0.4, 0))
		get_viewport().disable_3d = false
		for i in 6: await get_tree().process_frame
		await _snap("%s_0_sitting" % g[0])
		p.global_position = c + Vector3(1.2, 0.1, 0)
		var k := 0
		for i in 36:
			await get_tree().process_frame
			if i % 3 == 2:
				var bp := b0.global_position
				# trail it: 4 m back from where it is, a little over and to the side
				var back := cam.global_position - bp
				if back.length() > 4.5: cam.global_position = bp + back.normalized() * 4.5
				cam.look_at(bp + Vector3(0, 0.2, 0))
				k += 1
				await _snap("%s_1_off_%02d" % [g[0], k])
		# with the fix: follow it to where it lands
		var b3 = SRC.node(Game.level, "Birds377")
		if b3 != null:
			var rec = null
			for b in b3.birds: if b.n == b0: rec = b
			if rec != null:
				get_viewport().disable_3d = true
				var w := 0
				while rec.st != 0 and w < 900: await get_tree().process_frame; w += 1
				var at: Vector3 = b0.global_position
				cam.global_position = at + Vector3(2.4, 1.3, 1.8); cam.look_at(at + Vector3(0, 0.2, 0))
				get_viewport().disable_3d = false
				for i in 4: await get_tree().process_frame
				await _snap("%s_2_landed" % g[0])
		get_viewport().disable_3d = true
	print("[birds377-shots] done")
	get_tree().quit()
