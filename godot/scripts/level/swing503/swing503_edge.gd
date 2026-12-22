extends Node
## swing503 edge probe (`--swing503-edge`, headless: --no-title --no-bots --no-cutscenes --no-capture --save=<x>; with and without
## `--no-swing503`). Every 0.5 m along the Roof Gardens east walkway's guarded edges (falls192: the south end z -40, x -55.5..-50,
## and the east lip x -50.1, z -40..-36.7), Vesk starts 2.5 m inside and does one move at the edge for 3 s, NO hook press:
##   walk (4.5 m/s), run, dash (tap), slide (dash held), jump (run, jump at the edge, held), dashjump (run, jump, air dash),
##   slidejump (slide, jump out of it)
## in 3 headings: straight out, and 35 deg either side. Each try: "fell" (1.5 m under the walkway, off it) or "held".
## A fall is tagged "to_hook" when it was a jump heading within 45 deg of hook 4 (the deliberate jump toward the hook that the
## curb lets go over), else "other"; and "left_to_hook" when his heading where he left the walkway was within 45 deg of the hook
## (a diagonal jump that slid along the south guard into the corner leaves over the east lip heading east). Prints one `[s503e] TRY` line per try and a `[s503e] SUM` line, then quits.
const Y := 8.8
const MOVES := ["walk", "run", "dash", "slide", "jump", "dashjump", "slidejump"]
const HEADS := [0.0, 35.0, -35.0]
var L: Node3D

func _ready() -> void:
	L = get_parent()
	print("[s503e] ready")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _run() -> void:
	await _frames(200)
	print("[s503e] start, hooks %d" % L.hooks.size())
	var pl = Game.player
	Game.input_locked = false
	pl.set_physics_process(true)
	var hook: Vector3 = Vector3(-44.0, 15.3, -40.0)
	for h in L.hooks:
		if (h as Node3D).global_position.distance_to(hook) < 1.0: hook = (h as Node3D).global_position
	var spots: Array = []   # [edge point, outward]
	for i in 11: spots.append([Vector3(-55.25 + 0.5 * i, Y, -39.95), Vector3(0, 0, -1)])
	for i in 7: spots.append([Vector3(-50.1, Y, -39.75 + 0.5 * i), Vector3(1, 0, 0)])
	var S := {n = 0, fell = 0, to_hook = 0, other = 0, x_hook = 0}
	var per := {}
	for sp in spots:
		for mv in MOVES:
			for hd in HEADS:
				var r: Dictionary = await _try(pl, sp[0], sp[1], mv, hd, hook)
				S.n += 1
				var k: String = "%s %s" % [mv, "south" if (sp[1] as Vector3).z < 0 else "east"]
				if not per.has(k): per[k] = [0, 0, 0]
				per[k][0] += 1
				if r.fell:
					S.fell += 1; per[k][1] += 1
					if r.to_hook: S.to_hook += 1; per[k][2] += 1
					else: S.other += 1
					if r.x_hook: S.x_hook += 1
				print("[s503e] TRY %s edge=%s out=%s head=%+.0f %s%s end=%s" % [mv, (sp[0] as Vector3).snapped(Vector3.ONE * 0.1), sp[1], hd, "FELL" if r.fell else "held", ((" to_hook" if r.to_hook else " other") + (" left_to_hook" if r.x_hook else " left_other") + " left_at=%s" % (r.xat as Vector3).snapped(Vector3.ONE * 0.1)) if r.fell else "", (r.end as Vector3).snapped(Vector3.ONE * 0.1)])
	for k in per: print("[s503e] PER %s tries %d fell %d (to_hook %d)" % [k, per[k][0], per[k][1], per[k][2]])
	print("[s503e] SUM tries %d fell %d to_hook %d other %d left_heading_to_hook %d swing503 %s" % [S.n, S.fell, S.to_hook, S.other, S.x_hook, preload("res://scripts/level/swing503/swing503.gd").ON])
	get_tree().quit()

func _try(pl, edge: Vector3, out: Vector3, mv: String, hd: float, hook: Vector3) -> Dictionary:
	var dir: Vector3 = out.rotated(Vector3.UP, deg_to_rad(hd))
	var start: Vector3 = edge - out * 2.5 + Vector3(0, 0.05, 0)
	var yaw := atan2(dir.x, dir.z)
	for a in ["move_forward", "jump", "dash", "hook"]: Input.action_release(a)
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}
	pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0; pl.slam = 0; pl.jumps = 0
	pl.face_yaw = yaw; pl.vis_off = Vector3.ZERO; pl.respawn_pos = start
	for i in 30:
		pl.global_position = start; pl.velocity = Vector3.ZERO; Game.cam.yaw = yaw
		await get_tree().physics_frame
	var t := 0.0; var fell := false; var jumped := false; var dashed := false; var jdir := Vector3.ZERO
	var xdir := Vector3.ZERO; var xat := Vector3.ZERO   # his heading where he left the walkway
	Input.action_press("move_forward")
	while t < 3.0:
		var dt := get_physics_process_delta_time()
		await get_tree().physics_frame
		t += dt
		Game.cam.yaw = yaw
		var to_edge: float = (edge - (pl.global_position as Vector3)).dot(out)
		if mv == "walk" and pl.grounded: pl.velocity.x = dir.x * 4.5; pl.velocity.z = dir.z * 4.5
		if (mv == "dash" or mv == "slide") and not dashed and t > 0.15: Input.action_press("dash"); dashed = true
		if mv == "dash" and dashed and t > 0.25: Input.action_release("dash")
		if mv == "slidejump" and not dashed and t > 0.15: Input.action_press("dash"); dashed = true
		if mv == "slidejump" and dashed and not jumped and to_edge < 1.0: Input.action_press("jump"); jumped = true; jdir = dir
		if (mv == "jump" or mv == "dashjump") and not jumped and pl.grounded and to_edge < 1.0: Input.action_press("jump"); jumped = true; jdir = dir
		if jumped and pl.velocity.y < 0.5 and Input.is_action_pressed("jump"): Input.action_release("jump")
		if mv == "dashjump" and jumped and not dashed and not pl.grounded and pl.velocity.y < 1.0: Input.action_press("dash"); dashed = true
		if mv == "dashjump" and dashed and pl.dash_t <= 0.0 and Input.is_action_pressed("dash") and t > 0.3: Input.action_release("dash")
		var gp: Vector3 = pl.global_position
		if xdir == Vector3.ZERO and (gp.x > -50.1 or gp.z < -39.95 or gp.x < -56.0):
			xdir = Vector3(pl.velocity.x, 0, pl.velocity.z).normalized(); xat = gp
		if gp.y < Y - 1.5: fell = true; break
	for a in ["move_forward", "jump", "dash", "hook"]: Input.action_release(a)
	var to_hook := false; var x_hook := false
	if fell and jumped:
		var hf := Vector3(hook.x - edge.x, 0, hook.z - edge.z).normalized()
		to_hook = jdir.dot(hf) > cos(deg_to_rad(45.0))
		if xdir != Vector3.ZERO:
			var hx := Vector3(hook.x - xat.x, 0, hook.z - xat.z).normalized()
			x_hook = xdir.dot(hx) > cos(deg_to_rad(45.0))
	return {fell = fell, to_hook = to_hook, x_hook = x_hook, xat = xat, end = pl.global_position}
