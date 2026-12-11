extends Node
## `--crowd256-shots=<prefix>` (xvfb, gl_compatibility): <prefix>_carry.png (an evacuee with luggage on the move, side view, feet and
## ground in frame), <prefix>_run.png (someone fleeing), <prefix>_walk.png (a calm walker), <prefix>_ramp.png (a walker where the walk grid
## steps or slopes), then quits. Dev tool; the same file run with `--no-crowd256` gives the "before" stills.
var prefix := ""
var crowd: Node
var cam: Camera3D
var _running := false
var t := 0.0

func _ready() -> void: process_priority = 900

func _process(dt: float) -> void:
	t += dt
	if _running or prefix == "": return
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv else null
		return
	if Game.player == null or crowd.get("ready_") != true or t < 8.0: return
	_running = true
	_run()

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])
	print("[crowd256-shots] ", nm)

func _zone_cell(name_: String) -> Vector3:
	for z in crowd.zones:
		if z.name == name_:
			var ly: Dictionary = crowd.layers[z.layer]
			var c: Vector2i = crowd._random_cell(ly, z.rect, 80)
			if c.x >= 0: return crowd._world(ly, c)
	return Vector3.INF

## follow one person from the side until `ok` holds for `need` frames, then take the shot
func _shoot(nm: String, pick: Callable, area: String, calm: bool, secs := 60.0) -> bool:
	var pl: Node3D = Game.player
	crowd.calm = calm
	var at := _zone_cell(area)
	if at != Vector3.INF: pl.global_position = at + Vector3(0, 0.3, 0)
	var who: Dictionary = {}
	var el := 0.0
	var ok_frames := 0
	var ang := 0.0
	while el < secs:
		await get_tree().process_frame
		var dt := minf(get_process_delta_time(), 0.05)
		el += dt
		if calm == false:
			ang += dt * 0.6
			crowd.bots.clear(); crowd.bots.append(pl.global_position + Vector3(cos(ang), 0, sin(ang)) * 9.0)
			crowd.bot_t = 0.3
		if who.is_empty() or not pick.call(who):
			who = {}
			for p in crowd.people:
				if p.active and p.node.visible and p.pos.distance_to(pl.global_position) < 24.0 and pick.call(p): who = p; break
			ok_frames = 0
			continue
		ok_frames += 1
		var n: Node3D = who.node
		pl.global_position = n.global_position + Vector3(0, 0.2, 7.0)
		if ok_frames > 14:
			var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
			var right := Vector3(fwd.z, 0, -fwd.x)
			cam.fov = 38; cam.current = true
			cam.global_position = n.global_position + right * 3.6 + fwd * 0.6 + Vector3(0, 0.55, 0)
			cam.look_at(n.global_position + Vector3(0, 0.55, 0) + fwd * 0.3)
			await _snap(nm)
			return true
	print("[crowd256-shots] no person for ", nm)
	return false

func _run() -> void:
	var pl: Node3D = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	cam = Camera3D.new(); get_parent().add_child(cam)
	for h in get_tree().get_nodes_in_group("hud"): if h is CanvasItem: h.visible = false
	await _shoot("carry", func(p): return p.luggage != null and p.luggage.visible and p.state != "queue", "pier_a_evac", false)
	await _shoot("run", func(p): return p.state == "walk" and p.flee_from != Vector3.ZERO and p.luggage == null, "plaza", false)
	await _shoot("walk", func(p): return p.state == "walk" and p.flee_from == Vector3.ZERO and p.luggage == null, "plaza", true)
	await _shoot("ramp", func(p): return p.state == "walk" and _sloped(p), "terrace", true)
	get_tree().quit()

func _sloped(p: Dictionary) -> bool:
	var ly: Dictionary = crowd.layers[p.layer]
	var c: Vector2i = crowd._cell(ly, p.pos)
	if crowd._walk_at(ly, c) == 0: return false
	var h: float = ly.hgt[c.y * ly.w + c.x]
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if crowd._walk_at(ly, c + d) != 0 and absf(ly.hgt[(c.y + d.y) * ly.w + c.x + d.x] - h) > 0.08: return true
	return false
