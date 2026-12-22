extends Node
## Runner for `--hook81-test` (see zz_hook81.gd).
var names: Array = []
var cur := -1
var t := 0.0
var swings := 0
var last_press := -1.0
var swing_at := 0.0
var results: Array = []

func _ready() -> void:
	names = load("res://scripts/level/areas/zz_hook81.gd").CASES.keys()
	for k in ["--hook81-only="]:
		for a in OS.get_cmdline_user_args():
			if a.begins_with(k): names = a.substr(k.length()).split(",")

func _rel() -> void:
	for a in ["move_forward", "jump", "hook"]: Input.action_release(a)

func _physics_process(dt: float) -> void:
	var p: CharacterBody3D = Game.player
	if p == null: return
	var C: Dictionary = load("res://scripts/level/areas/zz_hook81.gd").CASES
	if cur >= 0 and t > 5.0:
		var c: Array = C[names[cur]]
		var pos := p.global_position
		var ok: bool = (c[4] as Rect2).grow(0.3).has_point(Vector2(pos.x, pos.z)) and pos.y > c[3] - 0.4 and pos.y < c[3] + 2.0
		print("[hook81-test] %s %s end=(%.1f, %.1f, %.1f) want y=%.1f in %s" % ["PASS" if ok else "FAIL", names[cur], pos.x, pos.y, pos.z, c[3], c[4]])
		results.append(ok); cur += 1; t = 0.0; swings = 0; last_press = -1.0; _rel()
		if cur >= names.size(): _done(); return
		_start(p)
		return
	if cur < 0:
		cur = 0; t = 0.0; _start(p); return
	t += dt
	if t < 0.0: p.velocity = Vector3.ZERO; return
	if t >= 0.0 and not Input.is_action_pressed("move_forward") and t < 0.2: Input.action_press("move_forward")
	if int(t * 10) != int((t - dt) * 10) and OS.get_cmdline_user_args().has("--trace"): print("  t=%.1f pos=%s hook=%s swing=%s" % [t, p.global_position, p.hook_target != null, p.swing_hook != null])
	var c2: Array = C[names[cur]]
	# press the hook whenever one is in reach (twice: the Pier C line is two hooks); let go early on the last swing
	if swings < 2 and p.swing_hook == null and p.hook_target != null and t > 0.05 and t > last_press + 0.1:
		Input.action_press("hook"); last_press = t; swings += 1; swing_at = t
	elif Input.is_action_pressed("hook") and t > last_press + 0.05: Input.action_release("hook")
	if swings >= 2 and p.swing_hook != null and c2[2] >= 0.0 and t >= swing_at + c2[2]: Input.action_press("jump")
	elif Input.is_action_pressed("jump") and p.swing_hook == null: Input.action_release("jump")

func _start(p: CharacterBody3D) -> void:
	var c: Array = load("res://scripts/level/areas/zz_hook81.gd").CASES[names[cur]]
	_rel()
	p.riding = false; p.swing_hook = null; p.vault_dur = 0.0; p.dash_cd = 0.0; p.h81 = {}
	p.global_position = c[0]; p.velocity = Vector3.ZERO; p.respawn_pos = c[0]
	p.face_yaw = c[1]; Game.cam.yaw = c[1]
	t = -0.4

func _done() -> void:
	_rel()
	print("[hook81-test] done: %d/%d passed" % [results.count(true), results.size()])
	get_tree().quit(1 if results.has(false) else 0); set_physics_process(false)   # flake499: a FAIL sets the exit code
