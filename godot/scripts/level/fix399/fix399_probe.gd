extends Node
## fix399 dev probe (`--fix399-probe=<prefix>`, xvfb + `--fixed-fps 30`, with --no-title --no-bots --no-cutscenes --no-capture).
## Freezes a camera where the game camera is, then sets off blasts in front of it at 1.5 / 2.5 / 4 m, a little below the centre
## (where a bot dies next to Vesk): "kill" = a bot death burst in a crate's material + the clearing-kill big moment (final_blow),
## "crate" = a big crate smash. Saves the frame before each blast and FRAMES frames after it as <prefix><case>_<NN>.png
## (fix399_scan.py turns them into covered / white fractions). Particle seeds are fixed so on and off runs throw the same.
const FRAMES := 14
const CASES := [["kill", 1.5], ["kill", 2.5], ["kill", 4.0], ["crate", 1.5], ["crate", 2.5], ["crate", 4.0],
	["lens", 0.6], ["lens", 0.9], ["fuse", 2.0], ["fuse", 3.0]]   # fix399b: a Plated Roller at the lens / its fuse blast (die(true) + plated smash)

func _f(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void: _run.call_deferred()

func _mats() -> Array:
	for c in get_tree().get_nodes_in_group("crate"):
		var m = c.get("chunk_mats")
		if m is Array and not (m as Array).is_empty(): return m
	return [FX.load_chunk_mat()]

## dev: hide one family of what a blast draws, to see which part fills the picture
func _hide(cat: String) -> void:
	var fx := FX
	var meshes := {chunk = fx.get("_chunk_mesh"), spark = fx.get("_spark_mesh"), fire = fx.get("_fire_mesh")}
	for c in fx.get_children():
		if c is CPUParticles3D and (c as CPUParticles3D).emitting:
			var m: Mesh = (c as CPUParticles3D).mesh
			var bm := (c as CPUParticles3D).material_override as BaseMaterial3D
			var mix: bool = bm != null and bm.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and m == meshes.fire
			if cat == "smoke" and mix: c.visible = false
			elif cat == "fire" and m == meshes.fire and not mix: c.visible = false
			elif meshes.has(cat) and cat != "fire" and m == meshes[cat]: c.visible = false
		if cat == "light" and c is OmniLight3D: c.visible = false
		if cat == "ring" and c is MeshInstance3D: c.visible = false
	var X = preload("res://scripts/systems/fx59.gd").I
	if X and cat in ["pop", "fxring", "decal"]:
		var arr: Array = X.pops if cat == "pop" else (X.rings if cat == "fxring" else X.decals)
		for d in arr:
			if d.node.visible: print("[f399] hide %s scale %s at %s" % [cat, d.node.scale, d.node.global_position]); d.node.visible = false
	if cat == "fx59":
		for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			if n.get_parent() and String(n.get_parent().get_script().resource_path if n.get_parent().get_script() else "").ends_with("fx59.gd"): n.visible = false; n.set_meta("f399h", true)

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
	var variants := [""]
	for x in OS.get_cmdline_user_args(): if x.begins_with("--f399-hide="): variants = Array(x.substr(12).split(","))
	var jobs := []
	for ci in CASES.size():
		if only != "" and not only.contains(",%d," % ci): continue
		for v in variants: jobs.append([ci, v])
	for job in jobs:
		var ci: int = job[0]; var hide: String = job[1]
		var kind: String = CASES[ci][0]; var d: float = CASES[ci][1]
		var spot := cam.global_position + fw * d + Vector3(0, -0.6, 0)
		var tag := "%s%d_%s%.1f%s" % [prefix, ci, kind, d, ("_" + hide) if hide != "" else ""]
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(tag + "_00.png")
		var before := {}
		for c in FX.get_children(): before[c] = true
		var bot: Node3D = null
		if kind in ["lens", "fuse"]:
			seed(4242 + ci)     # (death variants and burst throws pick at random: same pick on and off)
			bot = load("res://scripts/enemy_roller.gd").new(); bot.set("plated", true)
			add_child(bot); bot.global_position = spot + Vector3(0, -0.2, 0)
			bot.set_physics_process(false)
			await _f(12)
			if kind == "lens":
				var c399 := preload("res://scripts/level/fix399/fix399.gd")
				if c399.ONB: c399.bot_near(bot)
				await _f(2)
		if kind == "lens": pass
		elif kind == "fuse":
			Game.combat_event.emit("plated_smash", bot.global_position)
			seed(5151 + ci)
			bot.call("die", true)
		elif kind == "kill":
			FX.death_burst(spot, 1.0, mats)
			preload("res://scripts/systems/fx59.gd").big_moment(spot, 1.0, false)
		else:
			FX.explosion(spot, 0.8, mats)
		var i := 0
		for c in FX.get_children():
			if c is CPUParticles3D and "use_fixed_seed" in c and (c as CPUParticles3D).emitting and (c as CPUParticles3D).visible:
				c.set("use_fixed_seed", true); c.set("seed", 1000 + i); (c as CPUParticles3D).restart(); i += 1
		if hide != "": _hide(hide)
		var nf := FRAMES
		for x in OS.get_cmdline_user_args(): if x.begins_with("--f399-frames="): nf = int(x.substr(14))
		for k in nf:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [tag, k + 1])
		print("[f399] case %s done (%d emitters seeded)" % [tag, i])
		if bot and is_instance_valid(bot): bot.queue_free()
		await _f(60)
	print(preload("res://scripts/level/fix399/fix399.gd").report())
	print("[f399] done")
	get_tree().quit()
