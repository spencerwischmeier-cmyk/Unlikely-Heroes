extends Node
## fps338 feel probe (`--fps338-feel[=out.json]`, run with `--fixed-fps <N>` and `--no-bots --no-title --no-cutscenes`):
## plays one fixed script and measures things a player feels, in REAL time (frames / N, so slow-mo and hit-stop count
## as the time they are on screen), to compare 30 / 60 / 144 / 240 fps:
##   fire   hold fire 2 s: shots fired, muzzle-light glow per shot (energy x seconds), frames it is lit per shot
##   stop   FX.stop(0.08): how long the freeze is on screen;  slow  FX.slow(0.3, 0.5): how long the slow-mo is
##   shake  FX.shake(1.0): how long the camera shakes and its biggest offset
##   run    hold forward 3 s, then let go: Vesk's distance, Dodger's average distance to him, camera distance,
##          and how long the camera takes to settle after he stops
##   lanes  the docks' sky lane ships (sky208): how far their noses are off their lane's heading, averaged
## `--fps338-fps=<N>`: the --fixed-fps value (real time = frames / N). `--fps338-jitter`: uneven frames (a frame cap off: every frame sleeps 0-12 ms of wall time; use without --fixed-fps).
var out := ""
var fps := 60.0
var t := 0.0          # real seconds since the level was up
var _real := 0.0
var _phase := ""
var _pt := 0.0
var r := {}
var _shots0 := 0
var _glow := 0.0
var _lit := 0
var _stop_t := 0.0
var _shake_t := 0.0
var _shake_max := 0.0
var _run := { dd = 0.0, cd = 0.0, n = 0, p0 = Vector3.ZERO }
var _settle := 0.0
var _last_cam := Vector3.ZERO
var _lane_err := 0.0
var _lane_n := 0
var _turns := {}
var _turn_sum := 0.0
var _turn_n := 0
var _rdt_now := 0.0
var _jitter := false
var _lanes_only := 0.0   # --fps338-lanes=<secs>: only the sky lane measure, from t = 20 s for that long
var _rng := RandomNumberGenerator.new()
var _wall := 0
var _phys0 := -1
var _game0 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000000      # after every game script this frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps338-feel="): out = a.substr(14)
		if a == "--fps338-jitter": _jitter = true
		if a.begins_with("--fps338-lanes="): _lanes_only = float(a.substr(15))
	fps = 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps338-fps="): fps = float(a.substr(13))   # the --fixed-fps value (Godot keeps its own args)
	_rng.seed = 7

func _main() -> Node:
	return get_tree().root.get_node_or_null("Main")

func _process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	if _jitter: OS.delay_usec(_rng.randi_range(0, 12000))
	if _phys0 < 0: _phys0 = Engine.get_physics_frames(); _game0 = Time.get_ticks_usec()
	# real dt: 1/N under --fixed-fps (the engine's dt is scaled by slow-mo), the wall clock otherwise
	var now := Time.get_ticks_usec()
	var rdt: float = 1.0 / fps if fps > 0.0 else (now - _wall) / 1e6 if _wall > 0 else dt
	_wall = now
	_rdt_now = rdt
	t += rdt
	var pl: Node3D = Game.player
	var m := _main()
	var cam: Node3D = m.get("cam") if m else null
	var fl: OmniLight3D = null
	if Game.combat and Game.combat.get("feel"): fl = Game.combat.feel.get("flash_light")
	# lanes: measured all along (the ships fly the whole time)
	if _lanes_only > 0.0:
		if t >= 20.0: _lanes()
		if t >= 20.0 + _lanes_only:
			r = { lane_err_deg = rad_to_deg(_lane_err / maxf(_lane_n, 1)), lane_samples = _lane_n, lane_turn_s = _turn_sum / maxf(_turn_n, 1), lane_turns = _turn_n }
			print("[fps338-feel] ", JSON.stringify(r))
			if out != "":
				var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close()
			get_tree().quit()
		return
	_lanes()
	match _phase:
		"":
			if t >= 3.0:
				_phase = "fire"; _pt = 0.0; _shots0 = int(Game.combat.feel.flashes_shown); Input.action_press("fire")
		"fire":
			_pt += rdt
			if fl and fl.visible: _glow += fl.light_energy * rdt; _lit += 1
			if _pt >= 2.0:
				Input.action_release("fire")
			if _pt >= 2.6:
				var n: int = int(Game.combat.feel.flashes_shown) - _shots0
				if n == 0: print("[fps338-feel] no shots: locked %s weapon %s" % [Game.input_locked, Game.combat.get("current")])
				r.fire_shots = n; r.fire_glow_per_shot = _glow / maxf(n, 1); r.fire_lit_frames_per_shot = float(_lit) / maxf(n, 1)
				_phase = "stop"; _pt = 0.0; FX.stop(0.08)
		"stop":
			_pt += rdt
			# the freeze counts while this frame RAN slow (I267 remembers the scale the frame was stepped at)
			if _ran_scale() < 0.5: _stop_t += rdt
			if _pt >= 1.0:
				r.stop_s = _stop_t; _stop_t = 0.0
				_phase = "slow"; _pt = 0.0; FX.slow(0.3, 0.5)
		"slow":
			_pt += rdt
			if _ran_scale() < 0.99 and _ran_scale() > 0.2: _stop_t += rdt
			if _pt >= 1.5:
				r.slow_s = _stop_t
				_phase = "shake"; _pt = 0.0; FX.shake(1.0)
		"shake":
			_pt += rdt
			if cam and float(cam.get("shake")) > 0.0: _shake_t += rdt
			if cam:
				var c3: Camera3D = cam.get("camera")
				if c3: _shake_max = maxf(_shake_max, c3.position.length() + absf(c3.rotation.z))
			if _pt >= 2.0:
				r.shake_s = _shake_t; r.shake_peak = _shake_max
				_phase = "run"; _pt = 0.0; _run.p0 = pl.global_position; Input.action_press("move_back")
		"run":
			_pt += rdt
			var dr: Node3D = get_tree().root.find_child("DodgerDrone", true, false)
			if _pt > 1.0 and _pt < 3.0:
				if dr: _run.dd += dr.global_position.distance_to(pl.global_position)
				var c3b: Camera3D = cam.get("camera") if cam else null
				if c3b: _run.cd += c3b.global_position.distance_to(pl.global_position)
				_run.n += 1
			if _pt >= 3.0:
				Input.action_release("move_back")
				r.run_dist = Vector2(pl.global_position.x - _run.p0.x, pl.global_position.z - _run.p0.z).length()
				r.run_dodger_avg = _run.dd / maxf(_run.n, 1); r.run_cam_avg = _run.cd / maxf(_run.n, 1)
				print("[fps338-feel] run from %s to %s" % [_run.p0, pl.global_position])
				_phase = "settle"; _pt = 0.0; _settle = 0.0
				var c3c: Camera3D = cam.get("camera") if cam else null
				if c3c: _last_cam = c3c.global_position
		"settle":
			_pt += rdt
			var c3d: Camera3D = cam.get("camera") if cam else null
			if c3d:
				var sp := c3d.global_position.distance_to(_last_cam) / maxf(rdt, 0.0001)
				_last_cam = c3d.global_position
				if sp > 0.3: _settle = _pt
			if _pt >= 3.0:
				r.cam_settle_s = _settle
				r.lane_err_deg = rad_to_deg(_lane_err / maxf(_lane_n, 1))
				r.lane_turn_s = _turn_sum / maxf(_turn_n, 1); r.lane_turns = _turn_n
				r.fps = Engine.get_frames_per_second()
				# physics ticks per wall second / 120 (1.0 = the game kept up with the clock; under --fixed-fps it is
				# meaningless, as the clock is not used)
				r.game_speed = float(Engine.get_physics_frames() - _phys0) / Engine.physics_ticks_per_second / maxf((Time.get_ticks_usec() - _game0) / 1e6, 0.001)
				var txt := JSON.stringify(r)
				print("[fps338-feel] ", txt)
				if out != "":
					var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(txt); f.close()
				get_tree().quit()

## the scale the next frame steps at (main.gd set it this frame, before this node runs): that frame is shown slowed
func _ran_scale() -> float:
	return Engine.time_scale

func _lanes() -> void:
	var sky := Game.level.find_child("Sky208", true, false)
	if sky == null: return
	var lanes = sky.get("_lanes")
	if lanes == null: return
	for e in lanes:
		var ln: Dictionary = e.ln
		var n: Node3D = ln.node
		if n == null or not n.visible: continue
		var pts: PackedVector3Array = e.pts; var cum: PackedFloat32Array = e.cum
		var s: float = clampf(ln.u, 0.0, 1.0) * e.len
		var i := 1
		while i < cum.size() - 1 and cum[i] < s: i += 1
		var tg: Vector3 = pts[i] - pts[i - 1]
		var want: float = atan2(tg.x, tg.z) - e.d0
		_lane_err += absf(angle_difference(n.rotation.y, want)); _lane_n += 1
		# corner turns: when the lane's heading jumps (a new segment), time how long the nose takes to come
		# within 10% of the jump (the same at any frame rate if the turn is time-based)
		var id := n.get_instance_id()
		var tr: Dictionary = _turns.get(id, {})
		if not tr.is_empty() and tr.has("want") and absf(angle_difference(float(tr.want), want)) > deg_to_rad(5.0):
			tr.jump = absf(angle_difference(n.rotation.y, want)); tr.t = 0.0; tr.on = true
		if tr.get("on", false):
			tr.t += _rdt_now
			if absf(angle_difference(n.rotation.y, want)) < 0.1 * float(tr.jump):
				_turn_sum += float(tr.t); _turn_n += 1; tr.on = false
		tr.want = want
		_turns[id] = tr
