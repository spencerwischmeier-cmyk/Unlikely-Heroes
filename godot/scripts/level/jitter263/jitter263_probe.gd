extends Node
## jitter263 probe (`--jitter263-probe`; run with `--fixed-fps N` before `--` to simulate an N Hz display: every drawn
## frame is exactly 1/N s, physics stays at 120 Hz and the engine interpolates between ticks).
## Every drawn frame (after everything else has run) it reads where each tracked object is DRAWN
## (get_global_transform_interpolated: the physics-interpolated pose, or the plain pose for nodes that are not
## interpolated) for: the camera, Vesk, Dodger, the 3 nearest bots, the nearest moving platform and the nearest
## airship. Per object while it moves (> 0.5 m/s):
##   uneven = mean |step(f) - step(f-1)| / mean step   (0 = every frame moves the same; 1 = stop-go every frame)
##   vs-cam = mean second difference of its position relative to the camera, mm per frame (on-screen judder)
## `--jitter263-at=<s>` start (default 12 s game time), `--jitter263-frames=<n>` frames sampled (default 600),
## `--jitter263-ride`: Vesk stands on the nearest powered moving platform first (platform judder under his feet).
var L
var frames := 600
var at := 12.0
var ride := false
var objs := {}      # name -> Node3D
var hist := {}      # name -> Array of Vector3 (drawn)
var cam_hist: Array = []
var n := 0
var started := false
var t := 0.0
var walk := false   # --jitter263-walk: Vesk runs a wide circle (stick forward, the view turning like a slow mouse pan)

func _ready() -> void:
	L = get_parent()
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jitter263-at="): at = a.substr(15).to_float()
		if a.begins_with("--jitter263-frames="): frames = a.substr(19).to_int()
	ride = OS.get_cmdline_user_args().has("--jitter263-ride")
	walk = OS.get_cmdline_user_args().has("--jitter263-walk")

func _pick() -> void:
	objs.clear()
	var cam := get_viewport().get_camera_3d()
	if cam: objs["camera"] = cam
	if Game.player: objs["vesk"] = Game.player
	var d = Game.main.get_node_or_null("Dodger") if Game.main else null
	for c in get_tree().root.find_children("*", "Node", true, false):
		if c.get_script() and String(c.get_script().resource_path).ends_with("systems/dodger.gd") and c.get("drone"): objs["dodger"] = c.drone; break
	var pp: Vector3 = Game.player.global_position
	var bots := get_tree().get_nodes_in_group("bots").filter(func(b): return b is Node3D and b.is_inside_tree())
	bots.sort_custom(func(a, b): return a.global_position.distance_to(pp) < b.global_position.distance_to(pp))
	for i in mini(3, bots.size()): objs["bot%d_%s" % [i, bots[i].name]] = bots[i]
	var best = null; var bd := 1e9
	for m in L.movers:
		if not m.powered: continue
		var dd: float = (m.body as Node3D).global_position.distance_to(pp)
		if dd < bd: bd = dd; best = m.body
	if best: objs["platform_" + best.name] = best
	var ship = null; var sd := 1e9
	for s in get_tree().root.find_children("*", "Node3D", true, false):
		if not (String(s.name).to_lower().contains("ship") or String(s.name).to_lower().contains("barge") or String(s.name).to_lower().contains("gondola")): continue
		if s is MeshInstance3D or s is CollisionShape3D: continue
		var dd: float = (s as Node3D).global_position.distance_to(pp)
		if dd < sd and dd < 200.0: sd = dd; ship = s
	if ship: objs["ship_" + ship.name] = ship
	for k in objs: hist[k] = []

func _process(dt: float) -> void:
	if Game.player == null or Game.main == null: return
	t += dt
	if walk and t > at - 3.0:
		Input.action_press("move_forward")
		if Game.cam: Game.cam.yaw += 0.5 * dt
	if not started:
		if t < at: return
		if ride:
			var best = null; var bd := 1e9
			for m in L.movers:
				if not m.powered: continue
				var dd: float = (m.body as Node3D).global_position.distance_to(Game.player.global_position)
				if dd < bd: bd = dd; best = m.body
			if best:
				Game.player.global_position = (best as Node3D).global_position + Vector3(0, 0.8, 0)
				Game.player.velocity = Vector3.ZERO; Game.player.reset_physics_interpolation()
			at = t + 1.5; ride = false; return
		_pick(); started = true
		print("[jitter263] fps %d physics %d Hz interp %s; tracking %s" % [Engine.max_fps if Engine.max_fps > 0 else roundi(1.0 / dt), Engine.physics_ticks_per_second, get_tree().physics_interpolation, objs.keys()])
	if OS.get_cmdline_user_args().has("--jitter263-dump") and n < 16 and Game.cam:
		if n == 0: print("[jitter263] modes rig %d arm %d cam %d interp-enabled arm %s cam %s" % [Game.cam.physics_interpolation_mode, Game.cam.arm.physics_interpolation_mode, Game.cam.camera.physics_interpolation_mode, Game.cam.arm.is_physics_interpolated_and_enabled(), Game.cam.camera.is_physics_interpolated_and_enabled()])
		print("[jitter263] d%d frac %.3f ticks %d rig %s cam_interp %s cam_plain %s arm_interp %s" % [n, Engine.get_physics_interpolation_fraction(), Engine.get_physics_frames(), Game.cam.global_position.snapped(Vector3.ONE * 0.001),
			objs["camera"].get_global_transform_interpolated().origin.snapped(Vector3.ONE * 0.001), objs["camera"].global_position.snapped(Vector3.ONE * 0.001), Game.cam.arm.get_global_transform_interpolated().origin.snapped(Vector3.ONE * 0.001)])
	for k in objs:
		var o = objs[k]
		hist[k].append(_drawn(o) if is_instance_valid(o) and o.is_inside_tree() else Vector3.INF)
	n += 1
	if n >= frames: _report(dt); get_tree().quit()

func _report(dt: float) -> void:
	var cam: Array = hist.get("camera", [])
	if OS.get_cmdline_user_args().has("--jitter263-dump"):
		for i in range(1, mini(16, cam.size())):
			var line := "[jitter263] f%d" % i
			for k in objs: line += "  %s %s" % [k.substr(0, 6), (hist[k][i] - hist[k][i - 1]).snapped(Vector3.ONE * 0.001)]
			print(line)
	for k in objs:
		var h: Array = hist[k]
		var steps := PackedFloat32Array()
		var un := 0.0; var cnt := 0; var sum := 0.0
		var rel := 0.0; var rn := 0
		var stops := 0
		for i in range(2, h.size()):
			if h[i] == Vector3.INF or h[i - 1] == Vector3.INF or h[i - 2] == Vector3.INF: continue
			var s1: float = (h[i] - h[i - 1]).length(); var s0: float = (h[i - 1] - h[i - 2]).length()
			var v := (s1 + s0) * 0.5 / dt
			if v < 0.5 or v > 40.0: continue   # still, or a teleport
			un += absf(s1 - s0); sum += s1; cnt += 1
			if s1 < 0.2 * s0 or s0 < 0.2 * s1: stops += 1
			if k != "camera" and cam.size() == h.size() and cam[i] != Vector3.INF and cam[i - 2] != Vector3.INF:
				var r2: Vector3 = (h[i] - cam[i]) - 2.0 * (h[i - 1] - cam[i - 1]) + (h[i - 2] - cam[i - 2])
				rel += r2.length(); rn += 1
		if cnt < 20: print("[jitter263] %-22s moving frames %d (too few)" % [k, cnt]); continue
		print("[jitter263] %-22s uneven %.3f  stop-go frames %d/%d  vs-cam %.1f mm  speed %.1f m/s" % [k, un / maxf(sum, 1e-6), stops, cnt, 1000.0 * rel / maxi(rn, 1), sum / cnt / dt])


## The pose the renderer draws: the interpolated pose for interpolated nodes; for nodes taken out of interpolation the
## live global pose (get_global_transform_interpolated returns a copy cached at frame start for those, a frame stale).
static func _drawn(o) -> Vector3:
	return o.get_global_transform_interpolated().origin if o.is_physics_interpolated_and_enabled() else o.global_position
