extends Node
## Headless movement probe (`--move-probe`): drives Vesk's real controller with scripted input on a test
## pad far out in the sky and prints numbers for the moments that decide whether movement feels fluid:
##   start      ms from pressing forward to first motion and to 90% run speed
##   stop       ms from letting go to standing still
##   reverse    180 at full run: lowest speed and ms until running the other way at 90%
##   turn90     90 at full run: lowest speed and ms until heading within 10 degrees
##   land       hop with the stick held: speed in the air vs 0.1 s after landing
##   longland   long jump (dash + jump): speed at touchdown, 0.15 s and 0.3 s after
##   dash       ground dash: ms for the speed to settle back to run speed
##   carry      18 m/s launch (a rail end / ramp / swing exit) with the stick held: speed after 0.4 s in air
##   step       running into lips 0.12..0.40 m high without jumping: over or stopped, lowest speed
##   glance     running at 30 degrees into a wall: share of speed kept along it
##   coyote     ground jump still given 0.05 / 0.10 / 0.14 s after running off a ledge
##   buffer     jump pressed 0.10 s before landing (double jump spent) fires on touchdown
##   vault      dash/slide/run into a waist-high crate: over and speed kept; a railing over a drop: not vaulted
## Compare with the flow fixes off: add `--no-move-flow` (and `--no-vault`).
##   godot --headless --path . -- --no-title --no-bots --no-capture --no-cutscenes --move-probe

var on := OS.get_cmdline_user_args().has("--move-probe")
var O := Vector3(-4000, 300, -4000)
var p: CharacterBody3D
var cam: Node3D
var yaw0 := 0.0
var out: Array = []
const RUN := 8.4
const ACTS := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "hook", "fire", "melee"]

func _ready() -> void:
	if not on: set_physics_process(false); return
	_go.call_deferred()

func _go() -> void:
	for i in 180:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	while Game.player == null or Game.cam == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	p = Game.player; cam = Game.cam
	Game.input_locked = false
	_build()
	await _frames(4)
	await _start(); await _stop(); await _reverse(); await _turn90(); await _land(); await _longland()
	await _dash(); await _carry(); await _steps(); await _glance(); await _coyote(); await _buffer(); await _vault()
	print("[move-probe] ---- results (flow %s, vault %s) ----" % ["off" if p.get("_no_flow") else "on", "off" if p.get("_no_vault") else "on"])
	for l in out: print("[move-probe] ", l)
	print("[move-probe] done")
	get_tree().quit()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(cs); add_child(b); b.global_position = O + at

func _build() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100))                 # main pad, top at y 0
	for i in 4:                                                     # lips across lanes x = 20, 24, 28, 32
		var h: float = [0.12, 0.2, 0.3, 0.4][i]
		_box(Vector3(20 + i * 4, h * 0.5, 10.5), Vector3(2.5, h, 1.0))
		_box(Vector3(20 + i * 4, h * 0.5, 16), Vector3(2.5, h, 10))  # (and the top they lead onto)
	_box(Vector3(-20, 1.5, 15), Vector3(0.5, 3, 40))               # glance wall (face at x = -19.75)
	_box(Vector3(-35, 0.45, 8), Vector3(3, 0.9, 0.8))              # waist-high crate, floor beyond
	_box(Vector3(-42, 0.45, 8), Vector3(3, 0.9, 0.8))              # second crate lane (slide)
	_box(Vector3(-28, 0.45, 8), Vector3(3, 0.9, 0.8))              # third crate lane (plain run)
	_box(Vector3(-28, 0.6, 30), Vector3(3, 1.2, 0.8))              # chest-high crate (too tall to vault)
	# ledge: a raised strip ending at z = 0 over a floor 8 m down (coyote), and a railing over a long drop
	_box(Vector3(80, -0.5, -10), Vector3(10, 1, 20))
	_box(Vector3(80, -8.5, 20), Vector3(10, 1, 40))
	_box(Vector3(110, -0.5, -10), Vector3(10, 1, 20))
	_box(Vector3(110, 0.5, -0.1), Vector3(10, 1.0, 0.15))          # railing at the lip, nothing beyond

## input goes through the event queue like a real key / button press (pressed and just-pressed agree)
func _press(a: String) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = true; e.strength = 1.0
	Input.parse_input_event(e)

func _rel(a: String) -> void:
	if not Input.is_action_pressed(a): return
	var e := InputEventAction.new(); e.action = a; e.pressed = false
	Input.parse_input_event(e)

func _release() -> void:
	for a in ACTS: _rel(a)

func _frames(n: int) -> void:
	for i in n:
		cam.yaw = yaw0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	cam.yaw = yaw0

func _reset(at: Vector3, yaw := 0.0) -> void:
	_release()
	yaw0 = yaw; cam.yaw = yaw
	p.global_position = O + at; p.velocity = Vector3.ZERO
	p.riding = false; p.swing_hook = null; p.sliding = false; p._set_low(false); p.slam = 0
	p.dash_t = 0.0; p.dash_cd = 0.0; p.dash_buf = 0.0; p.jump_buf = 0.0; p.jumps = 0; p.long_jump = false
	p.face_yaw = yaw; p.since_dash = 9.0; p.land_age = 9.0; p.aim_hold = 0.0
	await _frames(30)

func hs() -> float: return Vector2(p.velocity.x, p.velocity.z).length()
func ms(f: int) -> int: return int(round(f * 1000.0 / Engine.physics_ticks_per_second))

func _run_up(sec: float) -> void:
	_press("move_forward")
	await _frames(int(sec * Engine.physics_ticks_per_second))

func _start() -> void:
	await _reset(Vector3(0, 0.05, -40))
	_press("move_forward")
	while not Input.is_action_pressed("move_forward"): await _frames(1)   # (counted from when the game sees it)
	var first := -1; var full := -1
	for f in 120:
		await _frames(1)
		if first < 0 and hs() > 0.3: first = f + 1
		if full < 0 and hs() >= 0.9 * RUN: full = f + 1; break
	out.append("start     first motion %d ms, 90%% run %d ms" % [ms(first), ms(full)])

func _stop() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_rel("move_forward")
	var f := 0
	while hs() > 0.5 and f < 240: await _frames(1); f += 1
	out.append("stop      stand still after %d ms" % ms(f))

func _reverse() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_rel("move_forward"); _press("move_back")
	var lo := INF; var f := 0
	while f < 240:
		await _frames(1); f += 1
		lo = minf(lo, hs())
		if p.velocity.z < -0.9 * RUN: break
	out.append("reverse   lowest %.1f m/s, back to 90%% run the other way %d ms" % [lo, ms(f)])

func _turn90() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_rel("move_forward"); _press("move_left")
	var lo := INF; var f := 0
	var tgt := Vector2(1, 0)   # yaw 0: left is +x
	while f < 240:
		await _frames(1); f += 1
		lo = minf(lo, hs())
		var v := Vector2(p.velocity.x, p.velocity.z)
		if v.length() > 1.0 and absf(v.angle_to(tgt)) < deg_to_rad(10): break
	out.append("turn90    lowest %.1f m/s, heading within 10 deg after %d ms (%.1f m/s then)" % [lo, ms(f), hs()])

## measures horizontal speed the frame before touchdown and some time after it
func _after_land(waits: Array) -> Array:
	var f := 0
	var before := 0.0
	while f < 600:
		await _frames(1); f += 1
		if p.grounded and f > 6: break
		before = hs()
	var res := [before]
	var t := 0
	for w in waits:
		await _frames(int(w * Engine.physics_ticks_per_second) - t); t = int(w * Engine.physics_ticks_per_second)
		res.append(hs())
	return res

func _land() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_press("jump"); await _frames(3); _rel("jump")
	var r := await _after_land([0.1, 0.25])
	out.append("land      air %.1f -> +0.10 s %.1f, +0.25 s %.1f m/s" % r)

func _longland() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_press("dash"); await _frames(6); _rel("dash")
	_press("jump"); await _frames(3); _rel("jump")
	var r := await _after_land([0.15, 0.3, 0.6])
	out.append("longland  touchdown %.1f -> +0.15 s %.1f, +0.3 s %.1f, +0.6 s %.1f m/s" % r)

func _dash() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _run_up(1.0)
	_press("dash"); await _frames(2); _rel("dash")
	var f := 0; var hi := 0.0
	while f < 240:
		await _frames(1); f += 1
		hi = maxf(hi, hs())
		if p.dash_t <= 0.0 and absf(hs() - RUN) < 0.5: break
	out.append("dash      peak %.1f m/s, settled to run speed %d ms after the press" % [hi, ms(f)])

func _carry() -> void:
	for held in [true, false]:
		await _reset(Vector3(0, 6, -40))
		if held: _press("move_forward")
		p.velocity = Vector3(0, 4, 18); p.jumps = 1; p.jump_cut = true; p.grounded = false
		p.carry_t = 0.0 if p.get("_no_flow") else 0.7   # as leaving a rail sets it
		for k in 6:
			await _frames(8)
			if OS.get_cmdline_user_args().has("--trace"): print("   carry held=%s v=%s gr=%s lj=%s y=%.2f" % [held, p.velocity, p.grounded, p.long_jump, p.global_position.y - O.y])
		var a := hs()
		await _frames(int(0.4 * Engine.physics_ticks_per_second))
		out.append("carry     18 m/s rail exit, stick %s: +0.4 s %.1f, +0.8 s %.1f m/s" % ["held" if held else "free", a, hs()])

func _steps() -> void:
	var line := "step      "
	for i in 4:
		var h: float = [0.12, 0.2, 0.3, 0.4][i]
		await _reset(Vector3(20 + i * 4, 0.05, 3))
		await _run_up(0.3)
		var lo := INF
		for f in 120:
			await _frames(1)
			if p.global_position.z - O.z > 9.5 and p.global_position.z - O.z < 12: lo = minf(lo, hs())
		var over := p.global_position.y - O.y > h - 0.1 and p.global_position.z - O.z > 12
		line += "%.2fm %s (low %.1f)  " % [h, "over" if over else "STOPPED", lo if lo < INF else hs()]
	out.append(line)

func _glance() -> void:
	await _reset(Vector3(-16, 0.05, 0), -deg_to_rad(30))   # heads toward -x (the wall) at 30 degrees
	await _run_up(1.2)
	var along := p.velocity.z
	out.append("glance    30 deg into a wall: %.1f m/s along it (%.0f%% of run), touching=%s" % [along, along / RUN * 100.0, p.is_on_wall()])

## walks off a ledge and presses jump later and later; reports the latest press (counted from the frame he
## left the ground to the frame the press reached the game) that still gave a full ground jump
func _coyote() -> void:
	var best := -1.0
	var first_fail := -1.0
	for i in 9:
		var d := 0.04 + i * 0.02
		await _reset(Vector3(80, 0.05, -6))
		_press("move_forward")
		var f := 0
		while p.grounded and f < 240: await _frames(1); f += 1
		var left := Engine.get_physics_frames()
		await _frames(int(d * Engine.physics_ticks_per_second))
		_press("jump")
		var seen := -1
		var got := ""
		for g in 12:
			await _frames(1)
			if seen < 0 and Input.is_action_pressed("jump"): seen = Engine.get_physics_frames()
			if p.velocity.y > 5.0 and p.jumps == 1: got = "ground"; break
			if p.jumps == 2: got = "double"; break
		_rel("jump")
		var real := float(seen - left) / Engine.physics_ticks_per_second
		if got == "ground": best = maxf(best, real)
		elif first_fail < 0.0: first_fail = real
	out.append("coyote    latest ground jump %d ms after leaving the edge (first miss at %d ms)" % [int(best * 1000.0), int(first_fail * 1000.0)])

func _buffer() -> void:
	await _reset(Vector3(0, 4.0, -40))
	p.jumps = 2; p.grounded = false; p.velocity = Vector3.ZERO
	var f := 0
	while f < 400:
		await _frames(1); f += 1
		# time to the floor from here at the current fall speed
		var h := p.global_position.y - O.y
		if h < -p.velocity.y * 0.10 + 0.5 * 28.0 * 1.25 * 0.01: break
	_press("jump"); await _frames(2)
	var jumped := false
	for g in 40:
		await _frames(1)
		if OS.get_cmdline_user_args().has("--trace"): print("   buffer g=%d h=%.2f vy=%.2f gr=%s jumps=%d buf=%.3f" % [g, p.global_position.y - O.y, p.velocity.y, p.grounded, p.jumps, p.jump_buf])
		if p.velocity.y > 5.0 and p.jumps == 1: jumped = true; break
	_rel("jump")
	out.append("buffer    jump 0.10 s before touchdown: %s" % ("fired on landing" if jumped else "LOST"))

func _vault() -> void:
	var line := ""
	for mode in ["dash", "slide", "run"]:
		var x: float = { dash = -35.0, slide = -42.0, run = -28.0 }[mode]
		await _reset(Vector3(x, 0.05, 1.5))
		_press("move_forward")
		await _frames(int(0.35 * Engine.physics_ticks_per_second))
		if mode != "run": _press("dash")
		if mode == "dash": await _frames(3); _rel("dash")
		var f := 0
		while f < 120 and p.global_position.z - O.z < 9.2: await _frames(1); f += 1
		_rel("dash")
		var over := p.global_position.z - O.z > 9.2
		line += "%s %s %.1f m/s  " % [mode, "over" if over else "blocked", hs()]
	await _reset(Vector3(-28, 0.05, 23.5))
	_press("move_forward"); await _frames(int(0.3 * Engine.physics_ticks_per_second))
	_press("dash"); await _frames(3); _rel("dash")
	await _frames(60)
	line += "| chest-high %s  " % ("over" if p.global_position.z - O.z > 31 else "blocked")
	await _reset(Vector3(110, 0.05, -4))
	_press("move_forward"); await _frames(int(0.25 * Engine.physics_ticks_per_second))
	_press("dash"); await _frames(3); _rel("dash")
	await _frames(60)
	line += "| railing over a drop %s" % ("VAULTED (bad)" if p.global_position.z - O.z > 0.5 else "held")
	out.append("vault     " + line)
	_release()
