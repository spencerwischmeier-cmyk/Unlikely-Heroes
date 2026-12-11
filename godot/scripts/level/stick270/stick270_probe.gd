extends Node
## stick270 probe (`--stick270-probe`, with `--fixed-fps N` before `--`). Feeds synthetic InputEventJoypadMotion
## (device 0) and reads:
##   look:  camera turn rate (deg/s of drawn view) per right-stick deflection, straight right and on the diagonal
##          (yaw part and total), drift values (0.08-0.12), and the lag from a full push / release to the drawn view
##   move:  Vesk's ground speed per left-stick deflection (straight and diagonal) after 0.8 s, and the time to 90 %
## `--stick270-at=<s>` start (default 8 s game time). Run with `--no-bots`.
var at := 8.0
var t := 0.0
var step := 0
var f := 0
var tests: Array = []
var cur = null
var rows: Array = []
var start_pos := Vector3.ZERO
var start_yaw := 0.0
var started := false

static func _yaw(d: Vector3) -> float: return atan2(d.x, d.z)
static func _pit(d: Vector3) -> float: return asin(clampf(d.y, -1.0, 1.0))

func _ready() -> void:
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stick270-at="): at = a.get_slice("=", 1).to_float()
	for d in [0.08, 0.10, 0.12, 0.15, 0.18, 0.2, 0.25, 0.3, 0.35, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]:
		tests.append({kind = "look", x = d, y = 0.0, label = "look %.2f" % d})
	for d in [0.5, 0.8, 1.0]:
		tests.append({kind = "look", x = d * 0.7071, y = d * 0.7071, label = "look diag %.2f" % d})
	# a DualSense corner reads about (0.9, 0.9) rather than (0.71, 0.71)
	tests.append({kind = "look", x = 0.9, y = 0.9, label = "look corner 0.9,0.9"})
	tests.append({kind = "lag", label = "look lag"})
	for d in [0.1, 0.15, 0.2, 0.25, 0.3, 0.4, 0.5, 0.7, 1.0]:
		tests.append({kind = "move", x = 0.0, y = -d, label = "move %.2f" % d})
	for d in [0.5, 1.0]:
		tests.append({kind = "move", x = d * 0.7071, y = -d * 0.7071, label = "move diag %.2f" % d})
	tests.append({kind = "move", x = 0.9, y = -0.9, label = "move corner 0.9,0.9"})

func _axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v
	Input.parse_input_event(e)

func _neutral() -> void:
	for a in 4: _axis(a, 0.0)

func _drawn() -> Vector3:
	var c: Camera3D = Game.cam.camera
	var b: Basis = c.get_global_transform_interpolated().basis if c.is_physics_interpolated_and_enabled() else c.global_transform.basis
	return -b.z

func _process(dt: float) -> void:
	t += dt
	if Game.cam == null or Game.player == null: return
	if not started:
		if t < at: return
		started = true; start_pos = Game.player.global_position; start_yaw = Game.cam.yaw
		Game.cam.recenter = false
		print("[stick270] start; stick270 ", preload("res://scripts/level/stick270/stick270.gd").ON)
	if cur == null:
		if tests.is_empty():
			print("[stick270] done"); get_tree().quit(); return
		cur = tests.pop_front(); f = 0; rows.clear()
		_neutral()
		Game.player.global_position = start_pos; Game.player.velocity = Vector3.ZERO
		Game.cam.yaw = start_yaw; Game.cam.pitch = 0.0
		return
	f += 1
	Game.player.using_pad = true
	var d := _drawn()
	match cur.kind:
		"look":
			if f == 6: _axis(2, cur.x); _axis(3, cur.y)
			if f == 6 + int(0.5 / dt): Game.cam.pitch = 0.5     # room to look down through the window
			if f > 8 + int(0.5 / dt): rows.append([_yaw(d), _pit(d), dt])   # after the full-tilt ramp settles
			if rows.size() > 2 and (rows.size() >= int(0.25 / dt) or absf(_pit(d)) > 0.45):
				var dy := 0.0; var dp := 0.0; var tt := 0.0
				for i in range(1, rows.size()):
					dy += angle_difference(rows[i - 1][0], rows[i][0]); dp += rows[i][1] - rows[i - 1][1]; tt += rows[i][2]
				print("[stick270] %-22s yaw %7.1f deg/s  pitch %7.1f deg/s  total %7.1f deg/s" % [cur.label, absf(rad_to_deg(dy / tt)), absf(rad_to_deg(dp / tt)), rad_to_deg(Vector2(dy, dp).length() / tt)])
				cur = null; _neutral()
		"lag":
			rows.append(_yaw(d))
			if f == 10: _axis(2, 1.0)
			if f == 10 + int(0.6 / dt): _axis(2, 0.0)
			if f == 10 + int(1.0 / dt):
				var go := -1; var stop := -1
				# rows[i] is frame i+1; an event sent on frame k arrives (is flushed) at the start of frame k+1 = rows[k]
				for i in range(10, rows.size()):
					if go < 0 and absf(angle_difference(rows[i - 1], rows[i])) > 1e-5: go = i - 10
				var rel := 10 + int(0.6 / dt)
				for i in range(rel, rows.size()):
					if absf(angle_difference(rows[i - 1], rows[i])) < 1e-5: stop = i - rel; break
				print("[stick270] look lag: view starts turning on drawn frame %d after the push arrives (%.1f ms), stops on frame %d after the release (%.1f ms)  (0 = the frame it arrives)" % [go, go * dt * 1000.0, stop, stop * dt * 1000.0])
				cur = null; _neutral()
		"move":
			if f == 2: _axis(0, cur.x); _axis(1, cur.y)
			if f > 2:
				var hv := Vector2(Game.player.velocity.x, Game.player.velocity.z).length()
				rows.append([hv, f * dt, Game.player.wish_dir().length()])
			if f > 2 + int(0.8 / dt):
				var fin: float = rows[-1][0]
				var t90 := -1.0
				for r in rows:
					if r[0] >= fin * 0.9 and fin > 0.05: t90 = r[1] - 2 * dt; break
				print("[stick270] %-22s asked %.2f m/s (%.0f%% of run)  reached %.2f m/s, 90%% after %.0f ms" % [cur.label, rows[-1][2], rows[-1][2] / 8.4 * 100.0, fin, t90 * 1000.0])
				cur = null; _neutral()
