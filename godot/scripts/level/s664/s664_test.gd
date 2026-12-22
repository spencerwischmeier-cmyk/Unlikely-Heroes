extends Node
## `--s664-test` (dev, headless; with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60): from eight sides and
## two heights Vesk flies at each crane drum with forward held; then a run and a double jump off Pier C's edge at its crane.
## A try fails when he gets inside the drum. The drawn drums are found by their towers, so `--no-s664` can be measured too.
const CRANES := [[Vector3(89.6, 4.5, 13.2), 1.0], [Vector3(111.5, 4.5, 47.5), 1.0], [Vector3(145.5, 3.0, 40.0), 11.0 / 12.0], [Vector3(112.0, 9.0, -38.0), 1.0]]   # plinth top, size

func _ready() -> void: _go.call_deferred()

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

## [got inside, nearest to the axis at the drum's height]
func _fly(c: Vector3, k: float, from: Vector3, secs: float, jumps: Array) -> Array:
	var p = Game.player
	p.global_position = from; p.velocity = Vector3.ZERO
	var d := c - from
	Game.cam.yaw = atan2(d.x, d.z)
	await _ticks(2)
	Input.action_press("move_forward")
	var near := 99.0
	for i in int(secs * 60.0):
		if jumps.has(i): Input.action_press("jump")
		elif jumps.has(i - 8): Input.action_release("jump")
		await get_tree().physics_frame
		var y: float = p.global_position.y - c.y
		if y > -0.3 and y < 2.6 * k: near = minf(near, Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length())
	Input.action_release("move_forward"); Input.action_release("jump")
	return [near < 3.0 * k, near]

func _go() -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	await _ticks(900)
	var bad := 0; var n := 0
	for ci in CRANES.size():
		var c: Vector3 = CRANES[ci][0]; var k: float = CRANES[ci][1]
		var inside := 0; var near := 99.0; var tried := 0
		for h in [0.4, 1.8]:
			for a in 8:
				var from: Vector3 = c + Vector3(sin(TAU * a / 8), 0, cos(TAU * a / 8)) * 5.0 + Vector3.UP * (h + 1.2)
				var q := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.45; cap.height = 1.8
				q.shape = cap; q.transform.origin = from + Vector3.UP; q.collision_mask = Game.player.collision_mask; q.exclude = [Game.player.get_rid()]
				if not Game.level.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): continue   # something stands there
				var r := await _fly(c, k, from, 0.8, [])
				tried += 1; inside += int(r[0]); near = minf(near, r[1])
		print("[s664] crane %d: inside %d of %d tries, nearest %.2f m from the axis (drum %.2f)" % [ci + 1, inside, tried, near, 3.25 * k])
		bad += inside; n += tried
	var e := await _fly(CRANES[3][0], 1.0, Vector3(100.0, 6.1, -38.0), 3.0, [40, 62])
	print("[s664] run and double jump off Pier C: %s, nearest %.2f m" % ["inside" if e[0] else "stays out", e[1]])
	print("[s664] %s (%d of %d inside)" % ["PASS" if bad == 0 and not e[0] else "FAIL", bad + int(e[0]), n + 1])
	get_tree().quit(0 if bad == 0 and not e[0] else 1)
