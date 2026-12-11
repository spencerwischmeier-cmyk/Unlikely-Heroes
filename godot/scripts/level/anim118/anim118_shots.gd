extends Node
## anim118 still sequences with a free side camera (HUD hidden): a short step-off and a big drop.
## Saves <prefix>_<case>_<nn>.png then quits.
var spec := ""
var prefix := ""
var only: Array = []
var cam: Camera3D
var game: Node
var _running := false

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

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])

func _want(k: String) -> bool: return only.is_empty() or only.has(k)

func _run() -> void:
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	Game.input_locked = false
	if _want("short"): await _drop(pl, "short", 1.4, 3, 40)
	if _want("big"): await _drop(pl, "big", 9.0, 5, 80)
	if _want("poses"): await _poses(pl)
	get_tree().quit()

func _view(p: Vector3) -> void:
	cam.fov = 40.0; cam.current = true
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var at := p + Vector3(0, 0.8, 0)
	var best := at + Vector3(cos(pl_yaw), 0, -sin(pl_yaw)) * 5.0
	for i in 12:
		var a := pl_yaw + (0.0 if i == 0 else (i / 2 + 1) * 0.45 * (1.0 if i % 2 == 0 else -1.0))
		var c := at + Vector3(cos(a), 0.15, -sin(a)) * 5.0
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, c)).is_empty():
			best = c; break
	cam.global_position = best
	cam.look_at(at)
var pl_yaw := 0.0

## an open floor spot with `h` m of clear air above (and room around)
func _open_spot(h: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	for sp in [Vector3(0, 0, 40), Vector3(0, 0, 60), Vector3(-20, 0, 40), Vector3(20, 0, 40), Vector3(0, 0, 91), Vector3(0, 0, 20), Vector3(0, 0, 0), Vector3(30, 0, 60), Vector3(-30, 0, 60)]:
		var q := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 0.3, 0), sp + Vector3(0, h + 3.0, 0))
		var q2 := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 0.3, 0) + Vector3(5, 0, 0), sp + Vector3(5, h + 3.0, 0))
		var q3 := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 0.3, 0) + Vector3(-5, 0, 0), sp + Vector3(-5, h + 3.0, 0))
		if space.intersect_ray(q).is_empty() and space.intersect_ray(q2).is_empty() and space.intersect_ray(q3).is_empty():
			return sp
	return Vector3(0, 0.5, 91)

func _drop(pl: Node3D, nm: String, h: float, every: int, frames: int) -> void:
	var base := _open_spot(h) + Vector3(0, 0.5, 0)
	pl.global_position = base; pl.velocity = Vector3.ZERO
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	pl_yaw = pl.face_yaw
	var y0: float = pl.global_position.y
	pl.global_position = Vector3(base.x, y0 + h, base.z)
	pl.velocity = Vector3(sin(pl.face_yaw) * 3.5, 0, cos(pl.face_yaw) * 3.5)
	pl.grounded = false
	for f in frames:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		_view(pl.global_position)
		if f % every == 0:
			print("[anim118] %s f=%d y=%.2f vy=%.2f anim=%s" % [nm, f, pl.global_position.y, pl.velocity.y, pl.cur_anim])
			await _snap("%s_%02d" % [nm, f / every])

## poses: a clip frozen at a time, posed on the ground without physics (for choosing the airborne base pose)
func _poses(pl: Node3D) -> void:
	var base := _open_spot(3.0) + Vector3(0, 0.5, 0)
	pl.global_position = base; pl.velocity = Vector3.ZERO
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	pl_yaw = pl.face_yaw
	pl.set_physics_process(false)
	for c in [["jump", 0.0], ["jump", 0.2], ["jump", 0.5], ["fall", 0.0], ["fall", 1.0], ["fall", 2.5], ["idle", 0.0], ["land", 0.0], ["land", 0.25], ["glide", 0.3]]:
		pl.anim.play(c[0]); pl.anim.seek(c[1], true); pl.anim.advance(0.0)
		pl.anim.pause()
		_view(pl.global_position)
		for i in 3:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await _snap("pose_%s_%d" % [c[0], int(c[1] * 100)])
