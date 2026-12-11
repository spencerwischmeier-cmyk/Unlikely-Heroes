extends Node
## enemy122 contact-sheet tool (see areas/zzzzzzzzzzzzzz_enemy122.gd).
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

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	return im

func _sheet(imgs: Array, nm: String) -> void:
	var out := Image.create(W * 3, H * 3, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 3) * W, (i / 3) * H))
	out.save_png("%s_%s.png" % [prefix, nm])
	print("[enemy122] ", nm)

func _run() -> void:
	main = get_tree().current_scene
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	for kind in ["roller", "plated", "crew", "hornet"]:
		if not only.is_empty() and not only.has(kind) and not (kind == "plated" and only.has("roller")): continue
		await _scenario(kind, pl, "move")
		if kind == "crew": continue
		await _scenario(kind, pl, "hit")
		await _scenario(kind, pl, "death")
	get_tree().quit()

func _spot(at: Vector3, bearing: float, dist: float, h := 0.5) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var best := at + Vector3(sin(bearing), 0, cos(bearing)) * dist + Vector3(0, h, 0)
	for i in 12:
		var a := bearing + (i / 2 + 1) * 0.52 * (1.0 if i % 2 == 0 else -1.0) if i > 0 else bearing
		var c := at + Vector3(sin(a), 0, cos(a)) * dist + Vector3(0, h, 0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, c)).is_empty(): return c
	return best

func _foes() -> Array:
	return get_tree().get_nodes_in_group("bots")

func _clear() -> void:
	for b in _foes(): if is_instance_valid(b): b.queue_free()
	for c in get_tree().get_nodes_in_group("crews"): if is_instance_valid(c): c.queue_free()
	await _phys(3)

func _first_bot() -> Node3D:
	var l := _foes()
	return l[0] if l.size() > 0 else null

func _scenario(kind: String, pl: Node3D, what: String) -> void:
	await _clear()
	game.combat.hull = 99
	var base: Vector3 = pl.global_position
	var fwd := Vector3(0, 0, -1)
	var sp: Vector3 = base + fwd * (7.0 if what == "move" else 5.5)
	var b: Node3D = main.spawn_bot(kind, sp)
	if kind == "crew": await _phys(2)
	await _phys(2)
	var imgs: Array = []
	var step := 10 if what == "move" else (3 if what == "hit" else 3)
	if kind == "hornet": step = 14 if what == "move" else step
	# settle: roller drops in from a cable and wakes
	var wait := 150 if kind != "hornet" else 90
	if what != "move": wait += 30
	if what == "move" and kind != "hornet": wait = 60
	await _phys(wait)
	var bot: Node3D = _first_bot()
	if bot == null:
		print("[enemy122] no bot for ", kind); return
	var dir: Vector3 = bot.global_position - pl.global_position; dir.y = 0; dir = dir.normalized()
	for i in 9:
		if what != "move" and i == 1:
			if not is_instance_valid(bot): break
			if what == "hit": bot.damage(1.0, bot.center() - dir * 0.4, dir)
			else:
				bot.hp = 0.5; bot.damage(5.0 if kind == "hornet" else 1.0, bot.center() - dir * 0.4, dir)
		if is_instance_valid(bot):
			var c: Vector3 = bot.center()
			var side := Vector3(-dir.z, 0, dir.x)
			var bearing := atan2(side.x, side.z)
			var dist := 4.6 if what == "move" else (3.0 if kind != "hornet" else 4.2)
			cam.global_position = _spot(c, bearing, dist, 0.9 if kind != "hornet" else 0.3)
			cam.fov = 50; cam.look_at(c + Vector3(0, 0.1, 0))
			cam.current = true
		imgs.append(await _grab())
		await _phys(step)
	_sheet(imgs, "%s_%s" % [kind, what])
