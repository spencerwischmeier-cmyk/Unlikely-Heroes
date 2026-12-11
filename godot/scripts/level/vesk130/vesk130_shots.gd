extends Node
## vesk130 still sequences: scripted stick input on a flat run-way, a free side camera, HUD hidden.
## Saves <prefix>_<case>_<nn>.png (every STEP physics frames) then quits. Cases: start stop reverse turn90 runwalk strafe slope
var spec := ""
var prefix := ""
var only: Array = []
var cam: Camera3D
var game: Node
var _running := false
const STEP := 4
# case -> [[frames, stick(x,y), aim], ...]; stick y>0 = forward (+z, camera yaw 0)
const CASES := {
	"start": [[40, Vector2(0, 0), false], [48, Vector2(0, 1), false]],
	"stop": [[70, Vector2(0, 1), false], [48, Vector2(0, 0), false]],
	"reverse": [[70, Vector2(0, 1), false], [56, Vector2(0, -1), false]],
	"turn90": [[70, Vector2(0, 1), false], [56, Vector2(1, 0), false]],
	"runwalk": [[70, Vector2(0, 1), false], [60, Vector2(0, 0.45), false]],
	"strafe": [[40, Vector2(0, 1), true], [30, Vector2(-1, 0), true], [30, Vector2(1, 0), true], [30, Vector2(0, -1), true]],
}

func _ready() -> void:
	process_priority = 900
	process_physics_priority = -200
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

func _runway() -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	for sp in [Vector3(0, 0, 20), Vector3(0, 0, 40), Vector3(-20, 0, 40), Vector3(20, 0, 40), Vector3(0, 0, 60), Vector3(30, 0, 60), Vector3(-30, 0, 60), Vector3(0, 0, 0)]:
		var ok := true
		for dz in range(-14, 20, 2):
			var q := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 1.5, dz), sp + Vector3(0, -2.0, dz))
			var h := space.intersect_ray(q)
			if h.is_empty() or absf(h.position.y - 0.0) > 0.4 and dz == -14: ok = false; break
			q = PhysicsRayQueryParameters3D.create(sp + Vector3(0, 1.0, dz), sp + Vector3(0, 1.0, dz + 2))
			if not space.intersect_ray(q).is_empty(): ok = false; break
		if ok: return sp
	return Vector3(0, 0, 40)

func _run() -> void:
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl = game.player
	Game.input_locked = false
	var base := _runway()
	print("[vesk130] runway at ", base)
	for nm in CASES:
		if not (only.is_empty() or only.has(nm)): continue
		await _case(pl, nm, base)
	_stick(Vector2.ZERO)
	get_tree().quit()

func _stick(v: Vector2) -> void:
	for a in [["move_left", maxf(-v.x, 0)], ["move_right", maxf(v.x, 0)], ["move_back", maxf(-v.y, 0)], ["move_forward", maxf(v.y, 0)]]:
		if a[1] > 0.0: Input.action_press(a[0], a[1])
		else: Input.action_release(a[0])

func _case(pl, nm: String, base: Vector3) -> void:
	_stick(Vector2.ZERO)
	pl.global_position = base + Vector3(0, 0.6, -6 if nm != "stop" else -10); pl.velocity = Vector3.ZERO
	pl.face_yaw = 0.0; pl.cam.yaw = 0.0; pl.aim_hold = 0.0
	for i in 70:
		pl.cam.yaw = 0.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var n := 0; var f := 0
	for seg in CASES[nm]:
		_stick(seg[1])
		for i in seg[0]:
			pl.cam.yaw = 0.0
			if seg[2]: pl.aim_hold = 0.9
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			var at: Vector3 = pl.global_position + Vector3(0, 0.9, 0)
			cam.fov = 38.0; cam.current = true
			cam.global_position = at + Vector3(5.5, 0.4, 0)
			cam.look_at(at)
			f += 1
			if f % STEP == 0:
				await _snap("%s_%02d" % [nm, n]); n += 1
	_stick(Vector2.ZERO)
