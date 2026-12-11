extends Node
## fix129 still tool: `--fix129-shots=<prefix>[,only=death,lane,hornet]` (xvfb, gl_compatibility, --no-title --no-cutscenes --no-bots --save=<name>).
## death: a Roller forced into the "pop" death, 9 frames; lane: the Junkyard fight lane from the Plated Roller camera, plus a list of
## particle emitters and untextured meshes near Vesk; hornet: a hornet over the scrap heap.
var spec := ""
var prefix := ""
var only: Array = []
var cam: Camera3D
var game: Node
var main: Node
var _running := false
const W := 480
const H := 270

func _ready() -> void:
	process_priority = 900
	var parts := spec.split(",only=")
	prefix = parts[0]
	if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	if _running or prefix == "": return
	game = get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or Engine.get_physics_frames() < 200: return
	_running = true
	_run()

func _phys(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _grab(full := false) -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if not full: im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	return im

func _sheet(imgs: Array, nm: String) -> void:
	var out := Image.create(W * 3, H * 3, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 3) * W, (i / 3) * H))
	out.save_png("%s_%s.png" % [prefix, nm])
	print("[fix129] ", nm)

func _run() -> void:
	main = get_tree().current_scene
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	game.combat.hull = 99
	if only.is_empty() or only.has("death"): await _death()
	if only.has("lane"): await _lane(pl)
	if only.has("vent"): await _vent(pl)
	if only.has("heap"): await _heap(pl)
	if only.has("props"): _props(pl)
	if only.is_empty() or only.has("fire"): await _fire()
	if only.is_empty() or only.has("hornet"): await _hornet(pl)
	get_tree().quit()

func _clear() -> void:
	for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
	await _phys(3)

func _death() -> void:
	await _clear()
	var pl: Node3D = game.player
	var b: Node3D = main.spawn_bot("roller", pl.global_position + Vector3(0, 0, -5.5))
	await _phys(180)
	var bot: Node3D = get_tree().get_nodes_in_group("bots")[0]
	bot.death_mode = "pop"
	var dir: Vector3 = bot.global_position - pl.global_position; dir.y = 0; dir = dir.normalized()
	var imgs: Array = []
	for i in 9:
		if i == 1 and is_instance_valid(bot):
			bot.hp = 0.5; bot.damage(1.0, bot.center() - dir * 0.4, dir)
		var c: Vector3 = bot.center() if is_instance_valid(bot) else _last
		_last = c
		var side := Vector3(-dir.z, 0, dir.x)
		cam.global_position = c + side * 4.6 + Vector3(0, 0.9, 0)
		cam.fov = 50; cam.look_at(c + Vector3(0, 0.1, 0)); cam.current = true
		imgs.append(await _grab())
		await _phys(3)
	_sheet(imgs, "roller_pop")
var _last := Vector3.ZERO

func _lane(pl: Node3D) -> void:
	await _clear()
	var base: Vector3 = pl.global_position
	var imgs: Array = []
	for n in get_tree().root.find_children("*", "GPUParticles3D", true, false) + get_tree().root.find_children("*", "CPUParticles3D", true, false):
		var p: Node3D = n
		if p.global_position.distance_to(base) < 60.0 and p.get_parent() != FX:
			var mt: Material = p.material_override
			if mt == null and p.get("draw_pass_1") != null: mt = p.draw_pass_1.material
			if mt == null and p.get("mesh") != null: mt = p.mesh.material
			print("[fix129] particles ", p.get_path(), " @", p.global_position, " vis=", p.is_visible_in_tree(), " emit=", p.emitting, " mat=", (mt.get_class() + " " + str(mt.get("albedo_color")) + " " + str(mt.get("blend_mode"))) if mt else "none")
	# 4 views around the lane
	for i in 6:
		var a := -0.6 + i * 0.25
		var d := Vector3(sin(a), 0, -cos(a))
		cam.global_position = base + Vector3(0, 1.8, 0) + d * -0.5
		cam.fov = 60; cam.look_at(base + Vector3(0, 1.0, 0) + d * 8.0); cam.current = true
		await _phys(2)
		imgs.append(await _grab())
	while imgs.size() < 9: imgs.append(imgs[0])
	_sheet(imgs, "lane")

func _fire() -> void:
	await _clear()
	var f := Vector3(-14.2, 1.0, 144.5)
	var imgs: Array = []
	for v in [[4.0, 0.3, 1.2], [7.0, 0.3, 1.5], [2.5, 1.0, 1.3], [4.0, 2.0, 1.4], [10.0, 1.0, 2.0], [5.0, 3.0, 1.5]]:
		cam.global_position = f + Vector3(v[0] * 0.7, v[2], v[0] * 0.7) * 1.0
		cam.fov = 55; cam.look_at(f + Vector3(0, 0.7, 0)); cam.current = true
		await _phys(20)
		imgs.append(await _grab())
	for i in 3: imgs.append(imgs[i])
	_sheet(imgs, "fire")

func _hornet(pl: Node3D) -> void:
	await _clear()
	var b: Node3D = main.spawn_bot("hornet", pl.global_position + Vector3(0, 0, -5.5))
	await _phys(90)
	var bot: Node3D = get_tree().get_nodes_in_group("bots")[0]
	var dir: Vector3 = bot.global_position - pl.global_position; dir.y = 0; dir = dir.normalized()
	var imgs: Array = []
	var meshes: Array = get_tree().root.find_children("*", "MeshInstance3D", true, false)
	for i in 9:
		var c: Vector3 = bot.center()
		for mm in meshes:
			if not is_instance_valid(mm): continue
			var m: MeshInstance3D = mm
			if m.is_ancestor_of(bot) or bot.is_ancestor_of(m) or not m.visible or m.mesh == null: continue
			var box: AABB = m.global_transform * m.get_aabb()
			if box.size.length() < 60.0 and box.grow(-0.15).has_point(c): print("[fix129] hornet ", i, " ", c, " inside ", m.get_path(), " box ", box)
		var pgy: float = pl_y()
		print("[fix129] hornet ", i, " pos ", c, " player ", game.player.global_position)
		var side := Vector3(-dir.z, 0, dir.x)
		cam.global_position = c + side * 4.2 + Vector3(0, 0.3, 0)
		cam.fov = 50; cam.look_at(c + Vector3(0, 0.1, 0)); cam.current = true
		imgs.append(await _grab())
		await _phys(14)
	_sheet(imgs, "hornet_move")

## lists the visible meshes within 14 m of the fight lane whose surface has no albedo texture (name, resource, colour)
func _props(pl: Node3D) -> void:
	var c0: Vector3 = pl.global_position + Vector3(0, 0, -5.0)
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		if not g.is_visible_in_tree(): continue
		var box: AABB = g.global_transform * g.get_aabb()
		if box.get_center().distance_to(c0) > 14.0 or box.size.length() > 12.0: continue
		var mats: Array = []
		if g.material_override: mats.append(g.material_override)
		elif g is MeshInstance3D and g.mesh:
			for i in g.mesh.get_surface_count():
				var m: Material = g.get_surface_override_material(i)
				if m == null: m = g.mesh.surface_get_material(i)
				mats.append(m)
		for m in mats:
			if m is StandardMaterial3D and m.albedo_texture == null and not m.vertex_color_use_as_albedo:
				print("[fix129] notex ", g.get_path(), " mesh=", g.mesh.resource_path if g is MeshInstance3D and g.mesh else "", " col=", m.albedo_color, " box=", box.position, box.size, " scene=", _scene_of(g))
func _scene_of(n: Node) -> String:
	var p := n
	while p != null:
		if p.scene_file_path != "": return p.scene_file_path
		p = p.get_parent()
	return ""

func pl_y() -> float: return game.player.global_position.y

func _vent(pl: Node3D) -> void:
	await _clear()
	var vents: Array = get_tree().root.find_children("Hazard_vent*", "Node3D", true, false)
	if vents.is_empty(): print("[fix129] no vent"); return
	var v: Node3D = vents[0]
	print("[fix129] vent ", v.get_path(), " ", v.global_position)
	var imgs: Array = []
	v.hiss(0.05)
	for i in 9:
		var c: Vector3 = v.global_position + Vector3(0, 1.2, 0)
		cam.global_position = c + Vector3(5.0, 0.2, 3.0)
		cam.fov = 55; cam.look_at(c); cam.current = true
		await _phys(10)
		imgs.append(await _grab())
	_sheet(imgs, "vent")

func _heap(pl: Node3D) -> void:
	await _clear()
	var b: Node3D = main.spawn_bot("hornet", pl.global_position + Vector3(0, 0, -5.5))
	await _phys(60)
	var bot: Node3D = get_tree().get_nodes_in_group("bots")[0]
	var imgs: Array = []
	for i in 9:
		bot.global_position = Vector3(-12.0 + i * 0.3, 3.0, 131.0)
		bot.velocity = Vector3.ZERO
		await _phys(25)
		var c: Vector3 = bot.center()
		print("[fix129] heap hornet ", c, " lift ", bot.get_meta("f129_lift", 0.0))
		cam.global_position = c + Vector3(0, 0.3, 4.5)
		cam.fov = 50; cam.look_at(c); cam.current = true
		imgs.append(await _grab())
	_sheet(imgs, "heap")
