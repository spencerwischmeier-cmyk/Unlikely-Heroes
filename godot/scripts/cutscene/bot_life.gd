extends Node
## Cutscene life for prop bots (a roller.glb or hornet.glb model a scene moves with tweens). Add it as a child of the
## bot's root node: each frame it reads how far the bot moved and
##   roller  rolls its `ball` by the distance travelled (about the axis across the way it goes), leans its `cap` into the
##           roll, turns the cap toward where it's heading and bobs it a little while it rolls
##   hornet  buzzes its `wing_L` / `wing_R` (a fast flap the frame rate blurs) and bobs and sways in the air, banking into
##           its moves, so it never hangs there with no explanation
## Nothing else: the scene still decides where the bot goes. `--no-bot-life` turns it off.

var bot: Node3D
var ball: Node3D
var cap: Node3D
var wings: Array = []
var body: Node3D          # what bobs (the hornet's model root)
var t := randf() * 10.0
var prev := Vector3.INF
var vel := Vector3.ZERO
var tilt := 0.0
var cap_y0 := 0.0
var body_y0 := 0.0
var face_road := true     # the roller's cap turns to face where it rolls

static func add_to(b: Node3D) -> Node:
	if OS.get_cmdline_user_args().has("--no-bot-life"): return null
	var n = load("res://scripts/cutscene/bot_life.gd").new()
	b.add_child(n)
	return n

func _ready() -> void:
	bot = get_parent()
	ball = bot.find_child("ball", true, false)
	cap = bot.find_child("cap", true, false)
	for w in ["wing_L", "wing_R"]:
		var n: Node3D = bot.find_child(w, true, false)
		if n: wings.append(n)
	if cap: cap_y0 = cap.position.y
	if not wings.is_empty() and bot.get_child_count() > 0:
		body = bot.get_child(0) as Node3D
		if body: body_y0 = body.position.y

func _process(dt: float) -> void:
	if dt <= 0.0 or not is_instance_valid(bot): return
	t += dt
	var p := bot.global_position
	if prev == Vector3.INF: prev = p
	var v := (p - prev) / dt
	prev = p
	vel = vel.lerp(v, 1.0 - exp(-10.0 * dt))
	var sp := Vector2(vel.x, vel.z).length()
	if ball:
		var raw := Vector2(v.x, v.z).length()
		if raw > 0.02:
			var axis := Vector3(v.z, 0, -v.x).normalized()
			ball.global_rotate(axis, raw * dt / 0.55)
		tilt = lerpf(tilt, clampf(sp * 0.05, 0.0, 0.25), 1.0 - exp(-6.0 * dt))
		if cap:
			cap.rotation.x = tilt
			cap.position.y = cap_y0 + absf(sin(t * sp * 2.2)) * 0.035 * minf(1.0, sp / 3.0)
			if face_road and sp > 0.3:
				var yaw := atan2(vel.x, vel.z) - bot.global_rotation.y
				cap.rotation.y = lerp_angle(cap.rotation.y, yaw, 1.0 - exp(-8.0 * dt))
	if not wings.is_empty():
		for i in wings.size():
			var sx := 1.0 if i == 0 else -1.0
			(wings[i] as Node3D).rotation.z = sx * (0.15 + sin(t * 57.0 + i * 0.6) * 0.42)
		if body:
			# hovering: a bob and a sway, banked into the way it flies
			var local := bot.global_transform.basis.inverse() * vel
			body.position.y = body_y0 + sin(t * 3.1) * 0.06 + sin(t * 7.3) * 0.015
			body.rotation.z = lerpf(body.rotation.z, clampf(-local.x * 0.08, -0.35, 0.35) + sin(t * 2.3) * 0.05, 1.0 - exp(-5.0 * dt))
			body.rotation.x = lerpf(body.rotation.x, clampf(local.z * 0.06, -0.3, 0.3), 1.0 - exp(-5.0 * dt))
