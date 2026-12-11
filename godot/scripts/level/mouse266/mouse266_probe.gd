extends Node
## mouse266 probe (`--mouse266-probe`, with `--fixed-fps N` before `--` for an N Hz display). Feeds fixed mouse
## counts through Input.parse_input_event (as the OS would: they arrive at the start of the next frame) and reads:
##   turn: degrees of drawn view per 1000 counts, yaw and pitch, one event a frame and split into 3 events a frame
##   step: one 150-count flick; on which drawn frame the view shows it (0 = the frame it arrives) and whether any
##         frame shows only part of it (smoothing)
##   aim:  where shots go (cam.aim_dir() just before the player's tick code) vs the view after that tick's update,
##         during a steady turn (deg) and after the flick (ticks until the aim has it)
##   settings: look 50 % halves both turn and aim; invert Y flips both
## `--mouse266-assist`: in a fight, faces the nearest bot, holds fire with no mouse movement and logs how far the
## view is pulled (mouse, then the same with the pad flag set: the pad assist is meant to pull).
## `--mouse266-at=<s>` start (game time, default 8).
var at := 8.0
var t := 0.0
var phase := ""
var f := 0
var seq: Array = []
var rows: Array = []         # [drawn yaw, drawn pitch] per frame of the current phase
var aim_err: Array = []      # deg per tick (shot dir vs post-update view)
var pre_aim := Vector3.ZERO
var assist := false
var M
var base := 0.0
var flick_at := -1
var pull := 0.0
var tgt_frames := 0
var win_n := 0
var flick_ticks := []
var ticks_since := -1

class Early extends Node:
	var o
	func _physics_process(_dt: float) -> void: o.early()
class Lt extends Node:
	var o
	func _physics_process(_dt: float) -> void: o.late()

func _ready() -> void:
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mouse266-at="): at = a.get_slice("=", 1).to_float()
	assist = OS.get_cmdline_user_args().has("--mouse266-assist")
	var e := Early.new(); e.o = self; e.process_physics_priority = -1; add_child(e)
	var l := Lt.new(); l.o = self; l.process_physics_priority = 100001; add_child(l)
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("systems/menus.gd"): M = n; break
	if assist: seq = ["assist_mouse", "assist_pad", "assist_stale", "done"]
	else: seq = ["yaw1", "yaw3", "pitch1", "step", "set50", "inv", "done"]
	print("[mouse266] menus ", M != null, " probe on; mouse266 ", preload("res://scripts/level/mouse266/mouse266.gd").ON)

static func _yaw(d: Vector3) -> float: return atan2(d.x, d.z)
static func _pit(d: Vector3) -> float: return asin(clampf(d.y, -1.0, 1.0))
func _drawn_dir() -> Vector3:
	var c: Camera3D = Game.cam.camera
	var b: Basis = c.get_global_transform_interpolated().basis if c.is_physics_interpolated_and_enabled() else c.global_transform.basis
	return -b.z

func early() -> void:
	if Game.cam == null or phase == "": return
	pre_aim = Game.cam.aim_dir()
func late() -> void:
	if Game.cam == null or phase == "" or pre_aim == Vector3.ZERO: return
	var post: Vector3 = Game.cam.aim_dir()
	aim_err.append(rad_to_deg(absf(angle_difference(_yaw(pre_aim), _yaw(post)))) + rad_to_deg(absf(_pit(post) - _pit(pre_aim))))
	if ticks_since >= 0: ticks_since += 1

func _ev(x: float, y: float) -> void:
	var m := InputEventMouseMotion.new(); m.relative = Vector2(x, y); m.screen_relative = Vector2(x, y)
	Input.parse_input_event(m)

func _start(p: String) -> void:
	phase = p; f = 0; rows.clear(); aim_err.clear(); pre_aim = Vector3.ZERO; flick_ticks.clear(); ticks_since = -1
	if not p.begins_with("assist"): Game.player.using_pad = false
	Game.cam.look_idle = 0.0

func _process(dt: float) -> void:
	t += dt
	if Game.cam == null or Game.player == null: return
	if phase == "":
		if t < at: return
		Game.cam.recenter = false      # no drift-behind-a-run in the measurement (Vesk stands still anyway)
		if assist: _face_bot()
		_start(seq.pop_front()); return
	var d := _drawn_dir()
	rows.append([_yaw(d), _pit(d)])
	f += 1
	if OS.get_cmdline_user_args().has("--mouse266-dump") and f < 8: print("[mouse266] dump %s f%d drawn yaw %.4f pitch %.4f cam.yaw %.4f pitch %.4f rig %.4f" % [phase, f, rows[-1][0], rows[-1][1], Game.cam.yaw, Game.cam.pitch, Game.cam.rotation.y])
	match phase:
		"yaw1", "yaw3", "pitch1", "set50", "inv":
			var n := 40 if phase in ["pitch1", "inv"] else 120
			if f == 1 and phase in ["pitch1", "inv"]: Game.cam.pitch = 0.3
			if f <= n:
				if phase == "yaw3": _ev(2, 0); _ev(2, 0); _ev(2, 0)
				elif phase in ["pitch1", "inv"]: _ev(0, 3)
				else: _ev(6, 0)
			elif f == n + 12: _report_turn(n); _next()
		"step":
			# five flicks at different tick phases, 13 frames apart
			if f % 13 == 5 and f < 70: _ev(150, 0); flick_at = f; base = rows[-1][0]; ticks_since = 0
			if flick_at > 0 and f > flick_at:
				var k := f - flick_at - 1
				if k <= 5:
					rows[-1].append(absf(angle_difference(base, rows[-1][0])))
			if f == 75: _report_step(); _next()
		"assist_mouse", "assist_pad", "assist_stale":
			# every 30 frames face a bot in clear view (slightly off it), then let go and log how far the view moves
			# on its own (no mouse, no stick) while fire is held: the pad assist pulls; on mouse it must not
			# assist_stale: the player put the pad down and aims with the mouse only (small back-and-forth moves that
			# cancel out; fire held), so nothing but a mouse move can tell the game the pad is down
			if phase != "assist_stale": Game.player.using_pad = phase == "assist_pad"
			elif f == 1: Game.player.using_pad = true
			if phase == "assist_stale" and f % 30 > 3: _ev(6 if f % 2 == 0 else -6, 0)
			if f == 1: Input.action_press("fire"); pull = 0.0; tgt_frames = 0; win_n = 0
			if f % 30 == 1: _face_bot(); base = INF
			elif f % 30 == 3: base = Game.cam.yaw; win_n += 1
			elif f % 30 == 0 and base != INF: pull += absf(angle_difference(base, Game.cam.yaw))
			if f % 30 > 3 and Game.cam._assist_target(0.14, 60.0) != null: tgt_frames += 1
			if f == 300:
				Input.action_release("fire")
				print("[mouse266] %s view moved %.2f deg over %d windows of 27 frames with fire held, a bot near the crosshair on %d frames (no net mouse/stick input); pad flag at end %s" % [phase, rad_to_deg(pull), win_n, tgt_frames, Game.player.using_pad])
				_next()

func _next() -> void:
	if seq.is_empty(): return
	var p: String = seq.pop_front()
	if p == "done":
		print("[mouse266] done"); get_tree().quit(); return
	if M == null:
		for n in get_tree().root.find_children("*", "", true, false):
			if n.get_script() and String(n.get_script().resource_path).ends_with("systems/menus.gd"): M = n; break
	if p == "set50" and M: M.settings.look = 50.0; M._apply_settings()
	if p == "inv" and M: M.settings.look = 100.0; M.settings.invert_y = true; M._apply_settings()
	_start(p)

func _report_turn(n: int) -> void:
	var counts := 0.0
	var a := 0.0
	var i0 := 0
	for i in range(1, rows.size()):
		if phase == "pitch1" or phase == "inv":
			if i > 2: a += rows[i][1] - rows[i - 1][1]      # signed: + counts down -> pitch goes down (negative) unless inverted
		else: a += absf(angle_difference(rows[i - 1][0], rows[i][0]))
	counts = n * (3.0 if phase in ["pitch1", "inv"] else 6.0)
	if phase in ["pitch1", "inv"]: counts = (n - 2) * 3.0
	var steps := PackedFloat32Array()
	for i in range(3, n - 2): steps.append(absf(angle_difference(rows[i - 1][0], rows[i][0])) if not (phase in ["pitch1", "inv"]) else absf(rows[i][1] - rows[i - 1][1]))
	var mean := 0.0; for s in steps: mean += s
	mean /= maxf(1.0, steps.size())
	var var_ := 0.0; for s in steps: var_ += absf(s - mean)
	var ae := 0.0; var am := 0.0
	for e in aim_err.slice(4, aim_err.size() - 20): ae += e; am = maxf(am, e)
	ae /= maxf(1.0, aim_err.size() - 24)
	var fr := rad_to_deg(mean)
	print("[mouse266] %-6s deg/1000 counts %.3f  per-frame step spread %.3f  view step %.3f deg/frame  shots aim behind the view mean %.2f max %.2f frames  sens %.5f inv_y %s" % [phase, rad_to_deg(a) / counts * 1000.0, var_ / maxf(1e-9, mean * steps.size()), fr, ae / maxf(1e-6, fr), am / maxf(1e-6, fr), Game.cam.mouse_sens, Game.cam.invert_y])

func _report_step() -> void:
	# per flick: fraction shown on drawn frames 0..5 after the frame it arrives
	var out := []
	var cur := []
	for r in rows:
		if r.size() > 2: cur.append(r[2])
		if cur.size() == 6:
			var full: float = maxf(1e-6, cur[5])
			out.append(cur.map(func(v): return snappedf(v / full, 0.01))); cur = []
	var lag := []
	for c in out:
		var k := 0
		while k < c.size() and c[k] < 0.99: k += 1
		lag.append(k)
	var ae := 0.0; for e in aim_err: ae = maxf(ae, e)
	var fl := 0.0
	if rows.size() > 11 and rows[10].size() > 2: fl = rad_to_deg(rows[10][2])
	print("[mouse266] step   view shown per frame after arrival ", out, " -> lag frames ", lag, "  shots aim behind the view at most %.0f%% of the flick (flick %.2f deg)" % [100.0 * ae / maxf(1e-6, fl), fl])

func _face_bot() -> void:
	var best = null; var bd := 1e9
	var from: Vector3 = Game.cam.camera.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or not b.has_method("center"): continue
		var dd: float = (b as Node3D).global_position.distance_to(Game.player.global_position)
		if dd < 4.0 or dd > 30.0 or dd >= bd: continue
		var q := PhysicsRayQueryParameters3D.create(from, b.center()); q.collision_mask = 1
		if Game.cam.get_world_3d().direct_space_state.intersect_ray(q): continue
		bd = dd; best = b
	if best:
		var to: Vector3 = best.center() - from
		Game.cam.yaw = atan2(to.x, to.z) + 0.05
		Game.cam.pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
