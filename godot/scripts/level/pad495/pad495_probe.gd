extends Node
## pad495 probe: how the level plays on a pad, fed with synthetic joypad events (device 0). `--pad495-probe=<parts>`
## (comma list, default all; run with --no-title --no-bots --no-cutscenes --no-capture --save=<own>), then quits.
##   cam    Vesk runs with the left stick held at a fixed angle for 4 s on a flat test floor, right stick at rest: how far
##          the view swings, its peak rate, and how much of the run's length ends up as distance covered
##   corner Vesk turns a corner and is steered along the new street with the left stick alone: time until the view faces it
##   dz     the STICK DEAD ZONE setting at 5 / 20 / 40 % against a worn look stick (0.10 - 0.30) and the move stick
##   r3     R3 from a view turned 120 deg off and tilted up / down: where the view ends, and a look push during the swing
##   wheel  the weapon wheel held open while the right stick picks a slot: how far the view turns behind it
##   menu   d-pad and stick held down 2 s in the pause list, every settings tab, MOVES and LEVEL PROGRESS, a slider held
##   bench  the d-pad and the stick on Gizmart's bench
##   tick   a wall kick and a perfect landing ask for a rumble (wants --rumble424-log=<tsv>)
const PCS := preload("res://scripts/pc_settings.gd")
var parts: Array = ["cam", "corner", "dz", "r3", "wheel", "menu", "bench", "tick"]
var fails := 0
var home := Vector3(0, 420, 0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad495-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad495] " + s)
func check(what: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	say("%s %s  %s" % ["PASS" if ok else "FAIL", what, detail])

func axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a as JoyAxis; e.axis_value = v
	Input.parse_input_event(e)
func button(b: int, on: bool) -> void:
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b as JoyButton; e.pressed = on; e.pressure = 1.0 if on else 0.0
	Input.parse_input_event(e)
func rest() -> void:
	for a in 6: axis(a, 0.0)

func tick(n := 1) -> void:
	for i in n: await get_tree().physics_frame
func secs(s: float) -> void:
	await tick(int(s * Engine.physics_ticks_per_second))
func real(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms: await get_tree().process_frame

func place(yaw := 0.0, pitch := 0.0) -> void:
	rest(); await tick(2)
	var p = Game.player; var c = Game.cam
	p.global_position = home + Vector3(0, 0.05, 0); p.velocity = Vector3.ZERO; p.aim_hold = 0.0
	c.yaw = yaw; c.pitch = pitch; c.look_idle = 0.0
	await secs(0.3)
	p.using_pad = true

func _run() -> void:
	while Game.player == null or Game.cam == null: await get_tree().process_frame
	await real(9000)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(400, 2, 400); cs.shape = bx; sb.add_child(cs); sb.collision_layer = 1
	get_parent().add_child(sb); sb.global_position = home - Vector3(0, 1, 0)
	for p in parts: await call("_" + p)
	say("done fails=%d" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _cam() -> void:
	await _cam_runs("")
	var rc: bool = Game.cam.recenter
	Game.cam.recenter = false; await _cam_runs(" (CAMERA RECENTER off)", [45, 90, 180]); Game.cam.recenter = rc

func _cam_runs(tag: String, degs := [0, 20, 45, 70, 90, 110, 135, 160, 180]) -> void:
	for deg in degs:
		await place()
		var p = Game.player; var c = Game.cam
		var a := deg_to_rad(float(deg))
		axis(0, sin(a)); axis(1, -cos(a))
		var p0: Vector3 = p.global_position; var last: Vector3 = p0; var y0: float = c.yaw
		var path := 0.0; var turned := 0.0; var peak := 0.0
		var n := int(4.0 * Engine.physics_ticks_per_second); var dt := 1.0 / Engine.physics_ticks_per_second
		for i in n:
			await tick()
			var dy := angle_difference(y0, c.yaw); y0 = c.yaw
			turned += dy; peak = maxf(peak, absf(rad_to_deg(dy) / dt))
			path += Vector2(p.global_position.x - last.x, p.global_position.z - last.z).length(); last = p.global_position
		var net := Vector2(last.x - p0.x, last.z - p0.z).length()
		say("cam stick %3d deg: view turned %6.1f deg in 4 s, peak %5.1f deg/s; ran %4.1f m, %4.1f m from the start (%.0f%% straight)" % [deg, rad_to_deg(turned), peak, path, net, 100.0 * net / maxf(path, 0.01)] + tag)
	rest()

func _corner() -> void:
	for deg in [30, 60, 90, 120, 180]:
		await place()
		axis(1, -1.0); await secs(1.5)
		var c = Game.cam; var want: float = c.yaw + deg_to_rad(float(deg))
		var t20 := -1.0; var n := int(6.0 * Engine.physics_ticks_per_second)
		for i in n:
			var a := -angle_difference(c.yaw, want)       # the stick held toward the new street, whatever the view does
			axis(0, sin(a)); axis(1, -cos(a)); await tick()
			if t20 < 0.0 and absf(angle_difference(c.yaw, want)) < deg_to_rad(20.0): t20 = float(i) / Engine.physics_ticks_per_second
		say("corner %3d deg, left stick only: view within 20 deg of the street after %s s; %.1f deg off after 6 s" % [deg, "%.2f" % t20 if t20 >= 0.0 else "-", rad_to_deg(absf(angle_difference(c.yaw, want)))])
	rest()

func _dz() -> void:
	for s in [5.0, 20.0, 40.0]:
		var m := Game.main.get_node("Menus")
		var keep = m.settings.pad_deadzone
		m.settings.pad_deadzone = s
		PCS._apply_camera(m.settings)
		var line := "dz setting %2.0f%%:" % s
		for d in [0.10, 0.15, 0.20, 0.25, 0.30, 0.40, 0.60, 1.0]:
			await place()
			var y0: float = Game.cam.yaw
			axis(2, d); await secs(0.5)
			line += "  look %.2f -> %5.1f" % [d, absf(rad_to_deg(angle_difference(y0, Game.cam.yaw))) / 0.5]
		say(line + " deg/s")
		m.settings.pad_deadzone = keep
		PCS._apply_camera(m.settings)
	rest()

func _r3() -> void:
	for pit in [-0.6, 0.0, 0.5]:
		await place(0.0, 0.0)
		axis(1, -1.0); await secs(0.4); axis(1, 0.0); await secs(0.6)
		var c = Game.cam; var p = Game.player
		c.yaw = float(p.face_yaw) + deg_to_rad(120); c.pitch = pit; await tick(3)
		button(JOY_BUTTON_RIGHT_STICK, true); await tick(4); button(JOY_BUTTON_RIGHT_STICK, false)
		await secs(0.6)
		say("r3 from 120 deg off, pitch %5.1f deg: ends %5.1f deg off, pitch %5.1f deg" % [rad_to_deg(pit), rad_to_deg(absf(angle_difference(c.yaw, p.face_yaw))), rad_to_deg(c.pitch)])

func _wheel() -> void:
	Game.combat.set("all_weapons", true)
	await place()
	var c = Game.cam
	button(JOY_BUTTON_Y, true); await real(700)
	var w := get_parent().get_node_or_null("Weapons")
	if w == null: w = get_tree().root.find_child("Weapons", true, false)
	var y0: float = c.yaw; var pt: float = c.pitch
	axis(2, 1.0); await real(800); axis(2, 0.0); await real(100)
	axis(3, 1.0); await real(500); axis(3, 0.0); await real(100)
	say("wheel open %s: view turned %.1f deg, tilted %.1f deg while picking" % [w.open, rad_to_deg(absf(angle_difference(y0, c.yaw))), rad_to_deg(absf(c.pitch - pt))])
	button(JOY_BUTTON_Y, false); await real(300)

func fo() -> Control: return get_viewport().gui_get_focus_owner()
func _held(what: String, probe: Callable) -> int:
	var n := 0; var last = probe.call(); var t0 := Time.get_ticks_msec()
	var times := []
	while Time.get_ticks_msec() - t0 < 2000:
		await get_tree().process_frame
		var v = probe.call()
		if v != last: n += 1; last = v; times.append(Time.get_ticks_msec() - t0)
	say("menu %-34s held 2 s: %2d steps  first at %s ms" % [what, n, str(times.slice(0, 5))])
	return n

func _menu() -> void:
	await place()
	var m := Game.main.get_node("Menus")
	button(JOY_BUTTON_START, true); await real(90); button(JOY_BUTTON_START, false); await real(600)
	say("menu state %s" % m.state)
	button(JOY_BUTTON_DPAD_DOWN, true); await _held("pause d-pad", fo); button(JOY_BUTTON_DPAD_DOWN, false); await real(200)
	axis(1, 1.0); await _held("pause stick", fo); axis(1, 0.0); await real(200)
	m._open_settings(); await real(600)
	for t in m.tab_ids:
		m._show_tab(t); await real(300)
		button(JOY_BUTTON_DPAD_DOWN, true); await _held("settings %s d-pad" % t, fo); button(JOY_BUTTON_DPAD_DOWN, false); await real(200)
	m._show_tab("audio"); await real(300)
	var s: Control = m.setting_rows.master.ctl; s.grab_focus(); await real(100)
	if s is Range:
		button(JOY_BUTTON_DPAD_LEFT, true); await _held("slider d-pad", func(): return (s as Range).value); button(JOY_BUTTON_DPAD_LEFT, false); await real(200)
		axis(0, 1.0); await _held("slider stick", func(): return (s as Range).value); axis(0, 0.0); await real(200)
	m._close_settings(); await real(400)
	m._open_moves(); await real(600)
	button(JOY_BUTTON_DPAD_DOWN, true); await _held("moves d-pad (page %d px)" % int(m.moves_scroll.get_v_scroll_bar().max_value - m.moves_scroll.size.y), func(): return m.moves_scroll.scroll_vertical); button(JOY_BUTTON_DPAD_DOWN, false); await real(200)
	m._close_moves(); await real(400)
	m._open_progress(); await real(600)
	button(JOY_BUTTON_DPAD_DOWN, true); await _held("progress d-pad (page %d px)" % int(m.progress_scroll.get_v_scroll_bar().max_value - m.progress_scroll.size.y), func(): return m.progress_scroll.scroll_vertical); button(JOY_BUTTON_DPAD_DOWN, false); await real(200)
	m._close_progress(); await real(300); m.close_pause(); await real(300)
	rest()

func _bench() -> void:
	await place()
	var g := get_tree().root.find_child("Gizmart", true, false)
	g._open(0); await real(500)
	g._open_bench(); await real(400)
	var b = g.bench
	var at := func(): return [b.weapon, b.row, b.col]
	for d in [["up", JOY_BUTTON_DPAD_UP, 1, -1.0], ["right", JOY_BUTTON_DPAD_RIGHT, 0, 1.0], ["down", JOY_BUTTON_DPAD_DOWN, 1, 1.0]]:
		var a0 = at.call(); button(d[1], true); await real(90); button(d[1], false); await real(120)
		var a1 = at.call(); axis(d[2], d[3]); await real(90); axis(d[2], 0.0); await real(120)
		say("bench %-5s d-pad %s -> %s, stick -> %s" % [d[0], a0, a1, at.call()])
	button(JOY_BUTTON_B, true); await real(90); button(JOY_BUTTON_B, false); await real(300)
	g._close(); await real(300)

func _tick() -> void:
	await place()
	Game.player.wall_n = Vector3(1, 0, 0); Game.player._wall_kick(); say("wall kick at %.3f" % (Time.get_ticks_msec() / 1000.0)); await secs(1.5)
	await place()
	Game.player.velocity = Vector3(8, 0, 0); Game.player.land_hs = 11.0; Game.player._perfect_landing(); say("perfect landing at %.3f" % (Time.get_ticks_msec() / 1000.0)); await secs(0.5)
