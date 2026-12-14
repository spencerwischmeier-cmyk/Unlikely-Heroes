extends Node
## fix399 dev probe (`--fix399-probe=<prefix>`, xvfb + `--fixed-fps 30`, with --no-title --no-bots --no-cutscenes --no-capture).
## Freezes a camera where the game camera is, then sets off blasts in front of it at 1.5 / 2.5 / 4 m, a little below the centre
## (where a bot dies next to Vesk): "kill" = a bot death burst in a crate's material + the clearing-kill big moment (final_blow),
## "crate" = a big crate smash. Saves the frame before each blast and FRAMES frames after it as <prefix><case>_<NN>.png
## (fix399_scan.py turns them into covered / white fractions). Particle seeds are fixed so on and off runs throw the same.
const FRAMES := 14
const CASES := [["kill", 1.5], ["kill", 2.5], ["kill", 4.0], ["crate", 1.5], ["crate", 2.5], ["crate", 4.0]]

func _f(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void: _run.call_deferred()

func _mats() -> Array:
	for c in get_tree().get_nodes_in_group("crate"):
		var m = c.get("chunk_mats")
		if m is Array and not (m as Array).is_empty(): return m
	return [FX.load_chunk_mat()]

func _run() -> void:
	var prefix: String = get_meta("prefix")
	await _f(150)
	var gc := get_viewport().get_camera_3d()
	if gc == null: print("[f399] no camera"); get_tree().quit(); return
	var cam := Camera3D.new(); cam.fov = gc.fov; cam.near = gc.near; cam.far = gc.far
	add_child(cam); cam.global_transform = gc.global_transform; cam.current = true
	if Game.player: Game.player.set_physics_process(false)
	var mats := _mats()
	print("[f399] probe on=%s cam=%s mats=%d" % [preload("res://scripts/level/fix399/fix399.gd").ON, cam.global_position, mats.size()])
	var fw := -cam.global_basis.z
	var only := ""
	for x in OS.get_cmdline_user_args(): if x.begins_with("--f399-cases="): only = "," + x.substr(13) + ","
	for ci in CASES.size():
		if only != "" and not only.contains(",%d," % ci): continue
		var kind: String = CASES[ci][0]; var d: float = CASES[ci][1]
		var spot := cam.global_position + fw * d + Vector3(0, -0.6, 0)
		var tag := "%s%d_%s%.1f" % [prefix, ci, kind, d]
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(tag + "_00.png")
		var before := {}
		for c in FX.get_children(): before[c] = true
		if kind == "kill":
			FX.death_burst(spot, 1.0, mats)
			preload("res://scripts/systems/fx59.gd").big_moment(spot, 1.0, false)
		else:
			FX.explosion(spot, 0.8, mats)
		var i := 0
		for c in FX.get_children():
			if c is CPUParticles3D and "use_fixed_seed" in c and (c as CPUParticles3D).emitting and (c as CPUParticles3D).visible:
				c.set("use_fixed_seed", true); c.set("seed", 1000 + i); (c as CPUParticles3D).restart(); i += 1
		for k in FRAMES:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [tag, k + 1])
		print("[f399] case %s done (%d emitters seeded)" % [tag, i])
		await _f(60)
	print(preload("res://scripts/level/fix399/fix399.gd").report())
	print("[f399] done")
	get_tree().quit()
