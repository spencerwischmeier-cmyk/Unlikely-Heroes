extends Node
## Headless feel probe (`--feel-probe`): the moments --move-probe and --camera-test don't cover, measured on
## Vesk's real controller and camera (feel pass 18, compare with `--no-feel18`):
##   airsteer  standing jump, stick pushed just after take-off: speed after 0.2 / 0.4 s
##   airturn   running jump, stick swung 90 degrees at 0.15 s: sideways speed after 0.25 s, heading error
##   airrev    running jump, stick pulled back at take-off: ms until he is moving backwards
##   aimexit   strafing while firing, fire let go: ms until he faces where he runs again
##   meleepop  wrench swing at a bot behind him: biggest one-frame turn of the body (deg)
##   stride    half-stick run after a full run: clip, its rate and how far the feet slip (%)
##   landrec   4 m drop standing still, stick pushed on touchdown: ms to 90% run
##   slamchain wrench pressed just after a slam lands: kept or lost
##   camspots  the real camera swept round a full turn at every traversal start (junkyard, terraces, docks,
##             gardens, arena...): share of frames Vesk is hidden, lens inside geometry, biggest boom jump
##   godot --headless --path . -- --no-title --no-bots --no-capture --no-cutscenes --feel-probe [--fp-spots=0]
## Stills: `--fp-shot=<case>:<yaw>:<out.png>` (windowed, gl_compatibility) frames the camera at a traversal start.

class FakeTarget extends Node3D:
	var dead := false
	func center() -> Vector3: return global_position + Vector3(0, 0.9, 0)
	func damage(_a = 0, _b = null, _c = null, _d = null) -> void: pass

var on := OS.get_cmdline_user_args().has("--feel-probe")
var shot_arg := ""   # --fp-shot=<traversal case>:<camera yaw>:<file.png> (with --feel-probe, not headless): a still there
var O := Vector3(-4000, 300, 4000)
var p: CharacterBody3D
var cam: Node3D
var yaw0 := 0.0
var lock_yaw := true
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
	for a in OS.get_cmdline_user_args(): if a.begins_with("--fp-shot="): shot_arg = a.substr(10)
	if shot_arg != "": await _shot(); return
	_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	await _frames(4)
	await _airsteer(); await _airturn(); await _airrev(); await _aimexit(); await _meleepop(); await _stride(); await _landrec(); await _slamchain()
	var spots := true
	for a in OS.get_cmdline_user_args(): if a == "--fp-spots=0": spots = false
	if spots: await _camspots()
	print("[feel-probe] ---- results (feel18 %s) ----" % ["off" if OS.get_cmdline_user_args().has("--no-feel18") else "on"])
	for l in out: print("[feel-probe] ", l)
	print("[feel-probe] done")
	get_tree().quit()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(cs); add_child(b); b.global_position = O + at

func _press(a: String, s := 1.0) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = true; e.strength = s
	Input.parse_input_event(e)

func _rel(a: String) -> void:
	if not Input.is_action_pressed(a): return
	var e := InputEventAction.new(); e.action = a; e.pressed = false
	Input.parse_input_event(e)

func _release() -> void:
	for a in ACTS: _rel(a)

func _frames(n: int) -> void:
	for i in n:
		if lock_yaw: cam.yaw = yaw0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if lock_yaw: cam.yaw = yaw0

func _reset(at: Vector3, yaw := 0.0) -> void:
	_release()
	yaw0 = yaw; cam.yaw = yaw; lock_yaw = true
	p.global_position = O + at; p.velocity = Vector3.ZERO
	p.riding = false; p.swing_hook = null; p.sliding = false; p._set_low(false); p.slam = 0; p.vault_dur = 0.0
	p.dash_t = 0.0; p.dash_cd = 0.0; p.dash_buf = 0.0; p.jump_buf = 0.0; p.jumps = 0; p.long_jump = false
	p.face_yaw = yaw; p.since_dash = 9.0; p.land_age = 9.0; p.aim_hold = 0.0; p.melee_cd = 0.0; p.combo = 0
	await _frames(30)

func hs() -> float: return Vector2(p.velocity.x, p.velocity.z).length()
func ms(f: int) -> int: return int(round(f * 1000.0 / Engine.physics_ticks_per_second))
func sec(s: float) -> int: return int(round(s * Engine.physics_ticks_per_second))

func _takeoff() -> void:
	_press("jump")
	var f := 0
	while p.grounded and f < 20: await _frames(1); f += 1

func _airsteer() -> void:
	await _reset(Vector3(0, 0.05, -40))
	await _takeoff()
	await _frames(3)
	_press("move_forward")
	await _frames(sec(0.2)); var a := hs()
	await _frames(sec(0.2)); var b := hs()
	out.append("airsteer  standing jump, stick at +0.05 s: +0.2 s %.1f, +0.4 s %.1f m/s (grounded=%s)" % [a, b, p.grounded])

func _airturn() -> void:
	await _reset(Vector3(0, 0.05, -40))
	_press("move_forward"); await _frames(sec(0.8))
	await _takeoff()
	await _frames(sec(0.15))
	_rel("move_forward"); _press("move_left")
	await _frames(sec(0.25))
	var side := p.velocity.x   # yaw 0: left is +x
	var head := rad_to_deg(absf(angle_difference(atan2(p.velocity.x, p.velocity.z), PI / 2)))
	out.append("airturn   running jump, stick 90 deg at +0.15 s: sideways %.1f m/s after 0.25 s, heading %.0f deg off" % [side, head])

func _airrev() -> void:
	await _reset(Vector3(0, 0.05, -40))
	_press("move_forward"); await _frames(sec(0.8))
	await _takeoff()
	_rel("move_forward"); _press("move_back")
	var f := 0
	while f < 120 and p.velocity.z > 0.0 and not (p.grounded and f > 4): await _frames(1); f += 1
	out.append("airrev    running jump, stick back at take-off: moving backwards after %d ms%s" % [ms(f), " (landed first, %.1f m/s fwd)" % p.velocity.z if p.velocity.z > 0.0 else ""])

func _aimexit() -> void:
	await _reset(Vector3(0, 0.05, -40))
	_press("fire"); _press("move_left")
	await _frames(sec(0.8))
	_rel("fire")
	var f := 0
	while f < 120:
		await _frames(1); f += 1
		if absf(angle_difference(p.model.rotation.y, PI / 2)) < deg_to_rad(20): break
	out.append("aimexit   strafing while firing, fire let go: faces the run after %d ms" % ms(f))
	_release(); await _frames(sec(1.2))

func _meleepop() -> void:
	await _reset(Vector3(0, 0.05, -40))
	var t := FakeTarget.new(); add_child(t); t.add_to_group("targets")
	t.global_position = p.global_position + Vector3(0.6, 0, -2.0)   # behind him (he faces +z)
	await _frames(2)
	var prev: float = p.model.rotation.y
	var mx := 0.0
	_press("melee"); await _frames(1); _rel("melee")
	for i in 20:
		await _frames(1)
		mx = maxf(mx, absf(angle_difference(prev, p.model.rotation.y)))
		prev = p.model.rotation.y
	t.queue_free()
	await _frames(sec(0.8))
	out.append("meleepop  swing at a bot behind: biggest one-frame body turn %.0f deg" % rad_to_deg(mx))

func _stride() -> void:
	await _reset(Vector3(0, 0.05, -40))
	_press("move_forward"); await _frames(sec(1.0))
	_rel("move_forward"); await _frames(1)
	_press("move_forward", 0.6); await _frames(sec(0.8))
	var spd := hs()
	var clip: String = p.cur_anim
	var rate: float = p.anim.speed_scale
	var one := 5.6 if clip == "m/walk" else 8.4
	var slip := (absf(rate) / maxf(spd / one, 0.01) - 1.0) * 100.0
	out.append("stride    half stick after a run: %.1f m/s on '%s' at %.2fx (feet slip %+.0f%%)" % [spd, clip, rate, slip])

func _landrec() -> void:
	await _reset(Vector3(0, 4.05, -40))
	var f := 0
	while not p.grounded and f < 200: await _frames(1); f += 1
	_press("move_forward")
	f = 0
	var skate := 0
	while f < 40:
		await _frames(1); f += 1
		if hs() > 2.5 and p.cur_anim == "land": skate += 1
		if hs() >= 0.9 * RUN and f < 120: break
	out.append("landrec   4 m drop, stick on touchdown: 90%% run after %d ms, %d frames skating in the landing pose" % [ms(f), skate])

## slam from 5 m, wrench pressed 0.05 s after the shockwave: does the swing come, and how soon
func _slamchain() -> void:
	await _reset(Vector3(0, 6.05, -40))
	p.jumps = 1; p.grounded = false
	await _frames(2)
	_press("melee"); await _frames(1); _rel("melee")
	var f := 0
	while not p.grounded and f < 200: await _frames(1); f += 1
	await _frames(3)
	_press("melee"); await _frames(1); _rel("melee")
	f = 1
	while p.melee_t <= 0.0 and f < 40: await _frames(1); f += 1
	out.append("slamchain swing pressed 0.05 s after a slam lands: %s" % ("swings after %d ms" % ms(f) if p.melee_t > 0.0 else "LOST"))

## the real level: the camera swept round once at each traversal start, Vesk standing there
func _camspots() -> void:
	_release()
	var lv: Node = p.level
	if lv == null: return
	var tt: Node = load("res://scripts/level/traversal_test.gd").new()
	lv.add_child(tt); tt.set_physics_process(false)
	var cases: Dictionary = tt.cases
	var ball := SphereShape3D.new(); ball.radius = 0.06
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = ball; sq.collision_mask = 1; sq.exclude = [p.get_rid()]
	var tot_f := 0; var tot_hid := 0; var tot_in := 0; var worst_pop := 0.0; var worst_name := ""
	var bad: Array = []
	lock_yaw = false
	var names: Array = cases.keys(); names.sort()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--fp-only="): names = Array(a.substr(10).split(","))
	for k in names:
		var c: Array = cases[k]
		p.global_position = c[0]; p.velocity = Vector3.ZERO; p.aim_hold = 0.0
		cam.yaw = c[1]; cam.pitch = -0.08; cam.look_idle = 9.0
		cam.snap(p)
		for i in 20:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		var hid := 0; var inside := 0; var pop := 0.0; var prev_b := -1.0
		var n := 120
		var space := p.get_world_3d().direct_space_state
		for i in n:
			cam.yaw += TAU / n
			cam.look_idle = 0.0
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			var cp: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
			var chest := p.global_position + Vector3(0, 1.1, 0)
			var rq := PhysicsRayQueryParameters3D.create(cp, chest, 1, [p.get_rid()])
			if space.intersect_ray(rq): hid += 1
			sq.transform = Transform3D(Basis(), cp)
			if not space.intersect_shape(sq, 1).is_empty():
				inside += 1
				if OS.get_cmdline_user_args().has("--fp-trace"):
					var hits := space.intersect_shape(sq, 1)
					var hn: String = str((hits[0].collider as Node).name) if not hits.is_empty() else "?"
					sq.transform = Transform3D(Basis(), cam.pitch_node.global_position)
					var piv_in := not space.intersect_shape(sq, 1).is_empty()
					print("   %s inside: yaw %.2f boom %.2f pivot %s (vesk %s) pivot_in=%s lens %s hit %s pitch %.2f" % [k, cam.yaw, cam.arm.spring_length, cam.pitch_node.global_position, p.global_position, piv_in, cp, hn, cam.pitch])
			var bl: float = cam.arm.spring_length
			if prev_b >= 0.0: pop = maxf(pop, absf(bl - prev_b))
			if OS.get_cmdline_user_args().has("--fp-trace") and prev_b >= 0.0 and absf(bl - prev_b) > 0.3:
				print("   %s pop %.2f -> %.2f yaw %.2f pivot %s vesk %s" % [k, prev_b, bl, cam.yaw, cam.pitch_node.global_position, p.global_position])
			prev_b = bl
		tot_f += n; tot_hid += hid; tot_in += inside
		if pop > worst_pop: worst_pop = pop; worst_name = k
		if hid > n * 0.15 or inside > 0 or pop > 0.35: bad.append("%s(hid %d%% in %d pop %.2f)" % [k, hid * 100 / n, inside, pop])
	tt.queue_free()
	out.append("camspots  %d spots: Vesk hidden %.1f%% of frames, lens inside %.1f%%, biggest boom jump %.2f m/frame (%s)" % [names.size(), tot_hid * 100.0 / tot_f, tot_in * 100.0 / tot_f, worst_pop, worst_name])
	out.append("camspots  worst: " + (", ".join(bad) if not bad.is_empty() else "none"))

func _shot() -> void:
	var parts := shot_arg.split(":")
	var tt: Node = load("res://scripts/level/traversal_test.gd").new()
	p.level.add_child(tt); tt.set_physics_process(false)
	var c: Array = tt.cases[parts[0]]
	tt.queue_free()
	lock_yaw = false
	p.global_position = c[0]; p.velocity = Vector3.ZERO
	cam.yaw = float(parts[1]) - 0.6; cam.pitch = -0.08; cam.snap(p)
	# turn into the final view the way a mouse would, then hold
	for i in 30:
		cam.yaw += 0.02; cam.look_idle = 0.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(parts[2])
	print("[feel-probe] saved ", parts[2])
	get_tree().quit()
