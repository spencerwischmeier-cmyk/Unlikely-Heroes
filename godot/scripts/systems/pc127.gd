extends Node
## pc127: silky motion on the PC tier. Off switch: `--no-pc127` (everything here). Phones are left alone.
##
## 1. Camera at any refresh rate. The camera rig is updated once per physics tick (120 Hz) and the engine
##    interpolates it, which is smooth but (a) a mouse turn waits for the next tick and then trails by one tick
##    (8-16 ms of lag), and (b) a stick turn steps at 120 Hz. Here the rig is taken out of engine interpolation
##    and drawn each rendered frame instead: position = the last two tick positions blended by the engine's
##    interpolation fraction (same path as before), rotation = the tick's rotation plus the mouse turn made since
##    the tick (so the view follows the mouse at the very frame it moves) and the stick turn of the last tick spread
##    over the frame. Before every physics tick the rig is put back to the exact tick state, so the physics side
##    (move direction, aim ray, camera easing) sees what it always saw: no gameplay or tick result changes.
##    The SpringArm and Camera3D stay engine-interpolated (boom easing, shake, kick, FOV).
## 2. Teleports: a jump of more than 6 m between ticks (respawn, checkpoint, story hops) resets Vesk's physics
##    interpolation so he doesn't streak across the map for a frame, and the camera does not glide there either.
## 3. Frame-time logger, `--ft-log[=secs]` (default window 10 s; `--ft-quit=secs` quits after that long):
##    prints a line per window with fps, p50/p99, 1% low, worst, hitch count (>2x median and >12 ms), a
##    histogram, and a motion-smoothness number for Vesk and the camera (spread of per-frame speed while moving:
##    0 is perfectly even; steps at the wrong rate show up as 0.2+). A line is printed for each frame over
##    `--ft-hitch=ms` (default 40) with the zone Vesk is in, and a window is also closed when a story zone starts.
##    Use with --max-fps=N and --vsync=off to compare 60/120/144/165 Hz pacing (Engine.physics_ticks_per_second
##    can be set with --phys-hz=N, test only).
## 4. Display settings (menu): `Pc127.apply(vsync, fps_cap)` for the settings menu rows.

const Device := preload("res://scripts/device.gd")

const FPS_CAPS := [0, 60, 120, 144, 165, 240]            # 0 = no cap
const FPS_NAMES := ["NONE", "60", "120", "144", "165", "240"]
const VSYNC_MODES := [DisplayServer.VSYNC_MAILBOX, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_DISABLED]
const VSYNC_NAMES := ["SMOOTH", "ON", "ADAPTIVE", "OFF"]
const TELEPORT := 6.0

var on := not OS.get_cmdline_user_args().has("--no-pc127") and Device.tier() != "phone"
var cam                       # the camera rig (scripts/camera_rig.gd)
var pre: Node                 # restores the tick state of the rig before each physics tick
var valid := false
var prev_pos := Vector3.ZERO
var cur_pos := Vector3.ZERO
var cur_rot := Vector3.ZERO
var cur_pitch_rot := 0.0
var prev_xyaw := 0.0
var cur_xyaw := 0.0
var prev_xpitch := 0.0
var cur_xpitch := 0.0
var yaw_before := 0.0
var pitch_before := 0.0
var yaw_after := 0.0
var pitch_after := 0.0
var d_yaw := 0.0
var d_pitch := 0.0
var last_set := Vector3.ZERO
var last_player := Vector3.INF

# ---- logger
var log_on := false
var win := 10.0
var quit_after := 0.0
var hitch_ms := 40.0
var frames := PackedFloat32Array()
var t_last := 0
var t_win := 0.0
var t_all := 0.0
var zone := "-"
var speeds_p := PackedFloat32Array()
var speeds_c := PackedFloat32Array()
var last_p := Vector3.INF
var last_c := Vector3.INF
var hitches_total := 0
var spin := 0.0               # --pc127-spin=rad/s: turns the view like a steady mouse flick (test)
var lag_sum := 0.0
var lag_n := 0
var lag_max := 0.0

class Pre extends Node:
	var o
	func _physics_process(_dt: float) -> void: o._restore()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--ft-log": log_on = true
		elif a.begins_with("--ft-log="): log_on = true; win = maxf(1.0, float(a.get_slice("=", 1)))
		elif a.begins_with("--ft-quit="): quit_after = float(a.get_slice("=", 1))
		elif a.begins_with("--ft-hitch="): hitch_ms = float(a.get_slice("=", 1))
		elif a.begins_with("--pc127-spin="): spin = float(a.get_slice("=", 1))
		elif a.begins_with("--phys-hz="): Engine.physics_ticks_per_second = int(a.get_slice("=", 1)); print("[pc127] physics ", Engine.physics_ticks_per_second, " Hz")
	if log_on:
		t_last = Time.get_ticks_usec()
		Game.zone_entered.connect(_on_zone)
		print("[ft] logger on: window ", win, " s, hitch > ", hitch_ms, " ms, physics ", Engine.physics_ticks_per_second, " Hz, max_fps ", Engine.max_fps, ", vsync ", DisplayServer.window_get_vsync_mode(), ", pc127 ", on)
	process_priority = 1000
	process_physics_priority = 1000
	if not on: set_physics_process(false)
	cam = Game.cam
	if on:
		pre = Pre.new(); pre.o = self; pre.process_physics_priority = -1000; add_child(pre)
		if cam != null:
			cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			cam.arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
			preload("res://scripts/level/jitter263/jitter263.gd").cam_nodes(cam)   # jitter263: arm and lens follow the per-frame rig
		else: on = false

func _on_zone(id) -> void:
	if log_on: _flush("zone start " + str(id)); zone = str(id)

# ---------------------------------------------------------------- camera
func _restore() -> void:
	if not on or cam == null: return
	if valid:
		if cam.global_position.distance_to(last_set) > 1e-3:
			valid = false        # something else posed the rig (a cutscene, a test): leave it alone
		else:
			cam.global_position = cur_pos
			cam.rotation = cur_rot
			cam.pitch_node.rotation.x = cur_pitch_rot
	yaw_before = cam.yaw; pitch_before = cam.pitch

func _physics_process(_dt: float) -> void:
	if cam == null: return
	var pl = Game.player
	if pl != null:
		var pp: Vector3 = pl.global_position
		if last_player != Vector3.INF and pp.distance_to(last_player) > TELEPORT: pl.reset_physics_interpolation()
		last_player = pp
	var p: Vector3 = cam.global_position
	var jumped := not valid or p.distance_to(cur_pos) > TELEPORT
	prev_pos = p if jumped else cur_pos
	cur_pos = p
	cur_rot = cam.rotation
	cur_pitch_rot = cam.pitch_node.rotation.x
	prev_xyaw = cur_xyaw if not jumped else cam.extra_yaw
	prev_xpitch = cur_xpitch if not jumped else cam.extra_pitch
	cur_xyaw = cam.extra_yaw; cur_xpitch = cam.extra_pitch
	yaw_after = cam.yaw; pitch_after = cam.pitch
	d_yaw = yaw_after - yaw_before; d_pitch = pitch_after - pitch_before
	last_set = p
	valid = true

func _process(dt: float) -> void:
	if spin != 0.0 and cam != null and Game.player != null: cam.yaw += spin * dt   # as a mouse event would, before the frame is drawn
	if on and valid and cam != null:
		if cam.global_position.distance_to(last_set) > 1e-3:
			valid = false
		else:
			var f := Engine.get_physics_interpolation_fraction()
			var p := prev_pos.lerp(cur_pos, f)
			cam.global_position = p
			last_set = p
			var r := cur_rot
			r.y += (cam.yaw - yaw_after) - d_yaw * (1.0 - f) + (lerpf(prev_xyaw, cur_xyaw, f) - cur_xyaw)
			cam.rotation = r
			var live_pitch := clampf(cam.pitch, -0.7, 0.55)
			cam.pitch_node.rotation.x = cur_pitch_rot + (live_pitch - pitch_after) - d_pitch * (1.0 - f) + (lerpf(prev_xpitch, cur_xpitch, f) - cur_xpitch)
	if log_on:
		if cam != null and spin != 0.0:
			var lag := absf(angle_difference(cam.rotation.y, cam.yaw + PI + cam.extra_yaw))
			lag_sum += lag; lag_n += 1; lag_max = maxf(lag_max, lag)
		_log()

# ---------------------------------------------------------------- logger
func _log() -> void:
	var now := Time.get_ticks_usec()
	var dt := float(now - t_last) / 1000.0
	t_last = now
	if t_all == 0.0 and frames.is_empty(): t_all = 0.0001; return    # skip the first frame
	frames.append(dt)
	t_win += dt / 1000.0; t_all += dt / 1000.0
	if dt > hitch_ms:
		hitches_total += 1
		print("[ft] HITCH %.1f ms at t=%.1f s zone=%s" % [dt, t_all, zone])
	var pl = Game.player
	if pl != null and is_instance_valid(pl) and cam != null:
		var pp: Vector3 = pl.get_global_transform_interpolated().origin
		var cp: Vector3 = cam.camera.get_global_transform_interpolated().origin
		if last_p != Vector3.INF and dt > 0.5:
			speeds_p.append(pp.distance_to(last_p) / (dt / 1000.0))
			speeds_c.append(cp.distance_to(last_c) / (dt / 1000.0))
		last_p = pp; last_c = cp
	if t_win >= win: _flush("window")
	if quit_after > 0.0 and t_all >= quit_after:
		_flush("final")
		get_tree().quit()

static func _spread(a: PackedFloat32Array) -> float:
	# spread of speed while moving (>1.5 m/s average), as std / mean; frames over 0.3 m of travel are skipped (teleports)
	var s := PackedFloat32Array()
	for v in a: if v < 120.0: s.append(v)
	if s.size() < 20: return -1.0
	var m := 0.0
	for v in s: m += v
	m /= s.size()
	if m < 1.5: return -1.0
	var q := 0.0
	for v in s: q += (v - m) * (v - m)
	return sqrt(q / s.size()) / m

func _flush(why: String) -> void:
	if frames.size() < 5: frames.clear(); t_win = 0.0; return
	var s := frames.duplicate(); s.sort()
	var n := s.size()
	var sum := 0.0
	for v in s: sum += v
	var med := s[n / 2]
	var p99 := s[mini(n - 1, int(n * 0.99))]
	var worst_n := maxi(1, n / 100)
	var low := 0.0
	for i in worst_n: low += s[n - 1 - i]
	low /= worst_n
	var hitch := 0
	for v in frames: if v > med * 2.0 and v > 12.0: hitch += 1
	var edges := [8.4, 11.2, 16.8, 20.0, 33.4, 50.0]
	var hist := [0, 0, 0, 0, 0, 0, 0]
	for v in frames:
		var b := 0
		while b < edges.size() and v >= edges[b]: b += 1
		hist[b] += 1
	var sp := _spread(speeds_p); var sc := _spread(speeds_c)
	print("[ft] %s zone=%s n=%d avg=%.1f fps p50=%.1f ms p99=%.1f ms 1%%low=%.1f fps worst=%.1f ms hitches=%d hist(<8.4,<11.2,<16.8,<20,<33,<50,more)=%s motion(vesk,cam)=%s,%s%s" % [
		why, zone, n, 1000.0 / (sum / n), med, p99, 1000.0 / low, s[n - 1], hitch, str(hist), "%.3f" % sp if sp >= 0.0 else "-", "%.3f" % sc if sc >= 0.0 else "-", (" viewlag avg %.4f max %.4f rad" % [lag_sum / maxf(lag_n, 1), lag_max]) if lag_n > 0 else ""])
	lag_sum = 0.0; lag_n = 0; lag_max = 0.0
	frames.clear(); speeds_p.clear(); speeds_c.clear(); t_win = 0.0
	last_p = Vector3.INF

# ---------------------------------------------------------------- display settings
## Applies the menu's vsync and frame-cap choices (indexes into VSYNC_NAMES / FPS_NAMES). Desktop only, and the
## command line (--vsync=, --max-fps=) wins when given.
static func apply(vsync: int, fps_cap: int) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless": return
	var args := OS.get_cmdline_user_args()
	var has_v := false; var has_f := false
	for a in args:
		if a.begins_with("--vsync="): has_v = true
		elif a.begins_with("--max-fps="): has_f = true
	if not has_v: DisplayServer.window_set_vsync_mode(VSYNC_MODES[clampi(vsync, 0, VSYNC_MODES.size() - 1)])
	if not has_f: Engine.max_fps = FPS_CAPS[clampi(fps_cap, 0, FPS_CAPS.size() - 1)]; preload("res://scripts/level/o729/o729.gd").player(Engine.max_fps)   # o729: the cap to go back to when the menu closes
