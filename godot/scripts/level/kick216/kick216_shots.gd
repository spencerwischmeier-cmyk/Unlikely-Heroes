extends Node
## kick216 dev stills (`--kick216-shots=<prefix>`, xvfb + gl_compatibility, --fixed-fps 30, --no-bots --no-title --no-cutscenes):
## finds a spot of each floor (gravel, stone, tile, wood, metal, grass) by asking the audio director's surface lookup at
## sample points, drops Vesk 4 m onto it with kick216 off and then on, and saves the frame 4 frames after he lands:
## <prefix>_<surface>_off.png / _on.png. Then a dash on the gravel and grass spots (<prefix>_<surface>_dash.png). Quits after.
var prefix := ""
var K: Node
var pl
var spots := {}
const WANT := ["gravel", "stone", "tile", "wood", "metal", "grass"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kick216-shots="): prefix = a.get_slice("=", 1)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _save(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, name_])
	print("[kick216-shots] ", name_)

func _floor(x: float, z: float, y0: float) -> Variant:
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 30, z), Vector3(x, y0 - 30, z), 1))
	if h.is_empty() or (h.normal as Vector3).y < 0.9: return null
	return h.position

func _clear(p: Vector3) -> bool:
	var ss := get_viewport().world_3d.direct_space_state
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if not ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1, 0), p + Vector3(0, 1, 0) + d * 3.0, 1)).is_empty(): return false
	return ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, 6, 0), 1)).is_empty()

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl = Game.player
	K = get_parent().get_node_or_null("Kick216")
	await _frames(240)
	var rng := RandomNumberGenerator.new(); rng.seed = 216
	var isl: Dictionary = Game.level.get("islands") if Game.level.get("islands") is Dictionary else {}
	var heights: Dictionary = Game.level.get("heights") if Game.level.get("heights") is Dictionary else {}
	var keys := isl.keys()
	for tries in 900:
		if spots.size() >= WANT.size(): break
		var k = keys[rng.randi() % keys.size()]
		var r: Rect2 = isl[k]
		var x := rng.randf_range(r.position.x + 2, r.end.x - 2); var z := rng.randf_range(r.position.y + 2, r.end.y - 2)
		var p = _floor(x, z, float(heights.get(k, 0.0)))
		if p == null or not _clear(p): continue
		pl.global_position = p + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
		await get_tree().physics_frame; await get_tree().physics_frame
		var s: String = K._surface() if K else ""
		if s in WANT and not spots.has(s): spots[s] = p; print("[kick216-shots] %s at %s (%s)" % [s, p, k])
	for s in WANT:
		if not spots.has(s): continue
		for on in [false, true]:
			K.do_land = on
			await _drop(spots[s])
			await _save("%s_%s" % [s, "on" if on else "off"])
	K.do_land = true
	for s in ["gravel", "grass", "stone"]:
		if not spots.has(s): continue
		pl.global_position = spots[s] + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
		await _frames(40)
		Input.action_press("dash"); await get_tree().physics_frame; Input.action_release("dash")
		await _frames(5)
		await _save("%s_dash" % s)
	get_tree().quit()

func _drop(p: Vector3) -> void:
	pl.global_position = p + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
	await _frames(45)
	pl.global_position = p + Vector3(0, 4.0, 0); pl.velocity = Vector3.ZERO
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if pl.grounded and i > 3: break
	await _frames(4)
