extends Node
## open237 dev probe (`--open237-probe`, with --title --auto-new --save=<fresh name> --teach-log, headless or xvfb): the
## first minutes of a new game as a new player sees them. The intro plays as it is; t = 0 is the moment control starts
## (input unlocked after the intro cutscene). From there a human-like walker plays (`--o237-walk=`):
##   direct   heads for the wayfinding target (the beacon), stops now and then to look round, hops when blocked
##   idle     stands still for the first 25 s (reads the screen, waits for the cast), then plays as direct
##   wander   as direct, but every so often detours to something nearby for a few seconds
## In a fight it turns to the nearest bot, closes in and swings the wrench (F), backs off a lit roller, and fires at a
## hornet. Stuck for 8 s on a leg = it is nudged 3 m along (counted: a new player may be lost there too).
## Logged with t (s since control): every voice line (speaker, id, text, length), objective, zone enter/clear, waypoint
## target moves, HUD toasts/banners/prompts (via the HUD's own calls), Teach notes, wave/bot counts, hull, falls, stuck
## nudges, Dodger's state, frame hitches (> 50 ms, only meaningful with a renderer) and the camera's closest approach.
## `--o237-on` plays on past the junkyard (open495): whacks the launch crank, crosses the Scrapline gap and ends
## `--o237-tail=` (default 45) s after the Dock Plaza starts. `--o237-linger=<s>`: stands that long after the launch.
## Ends at `--o237-secs=` (default 300) or 20 s after the first fight (the junkyard) clears; prints [o237] lines and quits.
var mode := "direct"
var secs := 300.0
var t := -1.0
var log: Array = []
var _ctl := false
var _wp := Vector3.INF
var _last_bots := -1
var _stuck_t := 0.0
var _last_p := Vector3.ZERO
var _look_t := 0.0
var _pause_t := 0.0
var _detour := Vector3.INF
var _detour_t := 0.0
var _swing_cd := 0.0
var _done_t := INF
var _rng := RandomNumberGenerator.new()
var _cut := false
var _hull := -1
var _cam_min := INF
var _close_run := -1.0
var _close_at := Vector3.ZERO
var _cam_close_t := 0.0     # seconds with the lens within 0.6 m of Vesk's chest
var _toast_seen := {}
var strip := ""          # --o237-strip=<prefix>: one frame every 10 s of the first 60 s after control (needs a renderer)
var _shots: Array = []
var on := OS.get_cmdline_user_args().has("--o237-on")
var tail := 45.0
var linger := 0.0
var _linger_to := -1.0
var _floor_p := Vector3.ZERO      # f818: the last floor he stood on, and when
var _floor_t := 0.0
var _seen_p := Vector3.ZERO
var stats := {lines = 0, stuck = 0, hitches = 0, falls = 0, downs = 0}

func _ready() -> void:
	process_priority = 1500
	_rng.seed = 237
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o237-walk="): mode = a.substr(12)
		if a.begins_with("--o237-secs="): secs = float(a.substr(12))
		if a.begins_with("--o237-seed="): _rng.seed = int(a.substr(12))
		if a.begins_with("--o237-strip="): strip = a.substr(13)
		if a.begins_with("--o237-tail="): tail = float(a.substr(12))
		if a.begins_with("--o237-linger="): linger = float(a.substr(14))
	Snd.line_started.connect(func(id, sp, tx):
		if not _ctl: return
		stats.lines += 1
		var l := 0.0
		if Snd.has_method("vpath") and ResourceLoader.exists(Snd.vpath(id)): l = (load(Snd.vpath(id)) as AudioStream).get_length()
		_ev("voice", "%s %s (%.1fs) \"%s\"" % [sp, id, l, String(tx).left(70)]))
	Game.objective_set.connect(func(id, tx): _ev("objective", "%s: %s" % [id, tx]))
	Game.zone_entered.connect(func(id):
		_ev("zone+", id)
		if on and id == "plaza": _done_t = t + tail)
	Game.zone_cleared.connect(func(id):
		var sws := ""
		if on and Game.story.get("switches") is Array:
			for sw in Game.story.switches: if is_instance_valid(sw) and Game.player: sws += " switch %.1f m from Vesk" % (sw as Node3D).global_position.distance_to(Game.player.global_position)
		_ev("zone-", id + sws + (" Vesk at %s" % Game.player.global_position.snapped(Vector3.ONE * 0.1) if Game.player else ""))
		if id == "dodger_launch": _linger_to = t + linger
		if id == "junkyard" and not on: _done_t = t + 20.0)
	Game.cutscene_started.connect(func(id): _cut = true; _ev("cutscene", "start " + id))
	Game.cutscene_finished.connect(func(id): _cut = false; _ev("cutscene", "end " + id))
	Game.player_fell.connect(func(): stats.falls += 1; _ev("fall", "off %s at %.1f s, last seen %s, beacon %s" % [_floor_p.snapped(Vector3.ONE * 0.1), _floor_t, _seen_p.snapped(Vector3.ONE * 0.1), _wp.snapped(Vector3.ONE)]))      # f818: from where
	Game.player_downed.connect(func(): stats.downs += 1; _ev("downed", ""))
	Game.checkpoint_reached.connect(func(p): _ev("checkpoint", str(p.snapped(Vector3.ONE))))
	Game.item_unlocked.connect(func(id): _ev("item", id))
	get_tree().node_added.connect(_on_node)

func _ev(kind: String, s: String) -> void:
	if not _ctl and kind not in ["cutscene"]: return
	log.append([t, kind, s])

## HUD cards: toasts, banners, prompts and Teach floats are nodes added under the HUD; read their labels once shown
func _on_node(n: Node) -> void:
	if not _ctl or not (n is Control) or Game.hud == null or not Game.hud.is_ancestor_of(n): return
	(func():
		if not is_instance_valid(n) or not (n as Control).is_visible_in_tree(): return
		var txt := ""
		for l in n.find_children("*", "Label", true, false): txt += (l as Label).text.strip_edges() + " | "
		if n is Label: txt = (n as Label).text
		txt = txt.strip_edges().trim_suffix("|").strip_edges()
		if txt.length() < 3 or _toast_seen.has(txt): return
		_toast_seen[txt] = true
		_ev("hud", "%s: %s" % [n.get_class(), txt.left(110)])).call_deferred()

func _hold(a: String, v: bool) -> void:
	if not InputMap.has_action(a): return
	if v and not Input.is_action_pressed(a): Input.action_press(a)
	elif not v and Input.is_action_pressed(a): Input.action_release(a)

func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "melee", "fire", "dash"]: _hold(a, false)

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null: return
	if not _ctl:
		if not Game.input_locked and not _cut and Game.story and Game.story.get("index") != null and int(Game.story.index) >= 0:
			_ctl = true; t = 0.0
			_ev("control", "starts at %s" % pl.global_position.snapped(Vector3.ONE * 0.1))
			_last_p = pl.global_position
		return
	var prev := t
	t += dt
	if pl.grounded and not pl.riding: _floor_p = pl.global_position; _floor_t = t
	if pl.global_position.distance_to(_floor_p) < 60.0: _seen_p = pl.global_position
	if strip != "" and _shots.size() < 6 and floori(t / 10.0) > floori(prev / 10.0): _shot()
	if dt > 0.05 and DisplayServer.get_name() != "headless": stats.hitches += 1; if stats.hitches <= 30: _ev("hitch", "%.0f ms" % (dt * 1000.0))
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cd := cam.global_position.distance_to(pl.global_position + Vector3(0, 1.2, 0))
		if cd < 0.6 and _cam_min >= 0.6 or cd < _cam_min - 0.1 and cd < 0.6: _ev("camera", "%.2f m from Vesk at %s%s" % [cd, pl.global_position.snapped(Vector3.ONE * 0.1), _why(pl)])
		_cam_min = minf(_cam_min, cd)
		if cd < 0.6: _cam_close_t += dt
		# each close stretch: where it starts and how long it lasts (a new minimum alone hides repeats elsewhere)
		if cd < 0.6 and _close_run < 0.0: _close_run = 0.0; _close_at = pl.global_position
		elif cd < 0.6: _close_run += dt
		elif _close_run >= 0.0:
			if _close_run > 0.3: _ev("lens", "%.1f s close from %s" % [_close_run, _close_at.snapped(Vector3.ONE * 0.1)])
			_close_run = -1.0
	var hull = Game.combat.get("hull") if Game.get("combat") else null
	if hull != null and int(hull) != _hull:
		if _hull >= 0: _ev("hull", str(hull))
		_hull = int(hull)
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	var tg = wf.target() if wf and wf.has_method("target") else null
	if tg is Vector3 and (_wp == Vector3.INF or (tg as Vector3).distance_to(_wp) > 3.0):
		_wp = tg; _ev("waypoint", "%s (%.0f m)" % [_wp.snapped(Vector3.ONE), _wp.distance_to(pl.global_position)])
	var bots := _bots(pl, 40.0)
	if bots.size() != _last_bots:
		_ev("bots", "%d near" % bots.size()); _last_bots = bots.size()
	if t > secs or t > _done_t:
		_report(); get_tree().quit(); return
	if Game.input_locked or _cut: _release_all(); return
	_walk(dt, pl, cam, tg, _bots(pl, 16.0))

func _bots(pl: Node3D, r: float) -> Array:
	var out := []
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(pl.global_position) < r: out.append(b)
	return out

func _face(to: Vector3, pl: Node3D, k: float) -> void:
	var d := to - pl.global_position
	if Vector2(d.x, d.z).length() < 0.2: return
	Game.cam.yaw += angle_difference(Game.cam.yaw, atan2(d.x, d.z)) * k

func _walk(dt: float, pl: Node3D, _cam: Camera3D, tg, bots: Array) -> void:
	_swing_cd -= dt
	if t < _linger_to: _release_all(); return
	if mode == "idle" and t < 25.0: _release_all(); return
	# fight: the nearest bot
	if not bots.is_empty():
		var b: Node3D = bots[0]
		for x in bots: if (x as Node3D).global_position.distance_to(pl.global_position) < b.global_position.distance_to(pl.global_position): b = x
		var d := b.global_position.distance_to(pl.global_position)
		_face(b.global_position, pl, 0.12)
		var flyer: bool = b.global_position.y > pl.global_position.y + 1.8
		if flyer and Game.cam.get("camera"):
			var to: Vector3 = ((b.global_position + Vector3(0, 0.3, 0)) - (Game.cam.camera as Camera3D).global_position).normalized()
			Game.cam.pitch = lerpf(Game.cam.pitch, asin(clampf(to.y, -1, 1)), 0.1)
		else: Game.cam.pitch = lerpf(Game.cam.pitch, -0.15, 0.05)
		var lit: bool = b.get("state") == "fuse"
		_hold("move_forward", d > 2.0 and not flyer and not lit)
		_hold("move_back", lit and d < 3.5)
		_hold("fire", flyer)
		if d < 2.6 and _swing_cd <= 0.0 and not flyer: _hold("melee", true); _swing_cd = 0.55
		else: _hold("melee", false)
		_stuck_t = 0.0; _last_p = pl.global_position
		return
	_hold("fire", false); _hold("melee", false)
	if not (tg is Vector3): _release_all(); return
	var goal: Vector3 = tg
	# a new player stops now and then to look around
	_pause_t -= dt; _look_t -= dt
	if _look_t <= 0.0 and (_reach_only == false or (_hop_t <= 0.0 and pl.get("grounded"))): _look_t = _rng.randf_range(9.0, 18.0); _pause_t = _rng.randf_range(0.8, 2.2)
	if _pause_t > 0.0:
		_release_all(); Game.cam.yaw += dt * 0.9; return
	if mode == "wander":
		_detour_t -= dt
		if _detour_t <= -12.0 and _rng.randf() < dt * 0.2:
			_detour = pl.global_position + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8)); _detour_t = 4.0
			if _reach_only and not _floor_at(pl, _detour): _detour_t = 0.0     # nobody wanders off to a spot in mid-air
		if _detour_t > 0.0: goal = _detour
	# an unthrown switch within reach: swing at it (the launch crank)
	if on and Game.story.get("switches") is Array:
		for sw in Game.story.switches:
			if is_instance_valid(sw) and not sw.dead and (sw as Node3D).global_position.distance_to(pl.global_position) < 2.2:
				_face((sw as Node3D).global_position, pl, 0.3); _release_all()
				if _swing_cd <= 0.0: _hold("melee", true); _swing_cd = 0.7
				_stuck_t = 0.0; _last_p = pl.global_position
				return
	if on: goal = _gap_hop(dt, pl, goal)
	_face(goal, pl, 0.15)
	var flat := Vector2(goal.x - pl.global_position.x, goal.z - pl.global_position.z).length()
	var up: bool = goal.y - 2.0 - pl.global_position.y > 0.6 and goal == tg     # the beacon stands on something above him: get up there
	_hold("move_forward", flat > 1.2 or up)
	if _hop_t > 0.0: _stuck_t = 0.0; _last_p = pl.global_position; return     # (over a gap: _gap_hop has the jump button)
	# blocked: hop; still stuck after 8 s: nudged along (logged)
	var moved := Vector2(pl.global_position.x - _last_p.x, pl.global_position.z - _last_p.z).length()
	if _trace and pl.global_position.y < 3.5 and goal.x < -8.0:
		_trace_t -= dt
		if _trace_t <= 0.0: _trace_t = 0.25; _ev("trace", "%s to %s stuck %.1f floor %s" % [pl.global_position.snapped(Vector3.ONE * 0.05), goal.snapped(Vector3.ONE * 0.1), _stuck_t, pl.get("grounded")])
	if moved < 0.6 * dt * 4.0 and (flat > 1.5 or up):
		_stuck_t += dt
		var at_edge := _reach_only and _edge_now() - _side_t < 0.5     # wedged at an edge: he tries the other way, he doesn't jump over
		_hold("jump", fmod(_stuck_t, 0.9) < 0.15 and not at_edge)
		if at_edge and _stuck_t - _flip_t > 1.5: _flip_t = _stuck_t; _side = -_side
		if _stuck_t > 8.0:
			stats.stuck += 1
			var dir := (goal - pl.global_position); dir.y = 0.0
			var at: Vector3 = pl.global_position
			if not _reach_only or _floor_at(pl, pl.global_position + dir.normalized() * minf(3.0, flat)):     # (never pushed off an edge)
				pl.global_position += dir.normalized() * minf(3.0, flat) + Vector3(0, 1.5, 0)
			_ev("stuck", "at %s nudged toward %s" % [at.snapped(Vector3.ONE * 0.1), goal.snapped(Vector3.ONE)])
			_stuck_t = 0.0
	else:
		_stuck_t = maxf(_stuck_t - dt, 0.0); _hold("jump", false)
	if _stuck_t <= 0.0: _flip_t = 0.0
	_last_p = pl.global_position

## --o237-on: no floor just ahead = jump, jump again near the top and hold to glide, as anyone does at a gap they can see
var _hop_t := 0.0
var _trace := OS.get_cmdline_user_args().has("--o237-trace")     # rope606: his way up to Dodger, four times a second
var _trace_t := 0.0
var _hop_goal := Vector3.INF
func _gap_hop(dt: float, pl: Node3D, goal: Vector3) -> Vector3:
	var p := pl.global_position
	if _hop_t > 0.0:
		_hop_t -= dt
		var air := 2.6 - _hop_t
		_hold("jump", air < 0.3 or (air > 0.42 and air < 2.4))
		if _trace: _ev("air", "%.2f s %s speed %s jumps %s" % [air, p.snapped(Vector3.ONE * 0.1), (pl.velocity as Vector3).snapped(Vector3.ONE * 0.1), pl.get("jumps")])      # f818
		if pl.get("grounded") and air > 0.5: _hop_t = 0.0; _hold("jump", false)
		return _hop_goal
	if not pl.get("grounded"): return goal
	var d := goal - p; d.y = 0.0
	if d.length() < 1.5: return goal
	d = d.normalized()
	var q := PhysicsRayQueryParameters3D.create(p + d * 1.3 + Vector3(0, 0.6, 0), p + d * 1.3 - Vector3(0, 4.0, 0)); q.collision_mask = 1
	if pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		if _reach_only and (_rail(pl, d) or not _lands(pl, d)): return _along_edge(pl, d, goal)
		_hop_t = 2.6; _hop_goal = p + d * 30.0
		_ev("hop", "at %s" % p.snapped(Vector3.ONE * 0.1))
		return _hop_goal
	if _reach_only and _rail(pl, d) and not _floor_at(pl, p + d * 2.9): return _along_edge(pl, d, goal)     # a rail with nothing behind it
	return goal

## f818: all 8 falls in 22 longer walks were the walker's own doing: it let go of the controls in mid-jump to look around, wandered
## to a spot in mid-air, or jumped a rail straight at a beacon. It now jumps only at a gap with a far side within REACH m and no
## rail in front, and otherwise follows the edge round. --o237-leap = as it was
var _reach_only := not OS.get_cmdline_user_args().has("--o237-leap")
var _side := 0.0     # the way round it chose, kept while it is at that edge
var _side_t := 0.0
var _flip_t := 0.0
func _edge_now() -> float: return float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
const REACH := 6.0
func _floor_at(pl: Node3D, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, pl.global_position.y + 1.6, at.z), Vector3(at.x, pl.global_position.y - 4.0, at.z)); q.collision_mask = 1
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _open(pl: Node3D, e: Vector3) -> bool:     # nothing he'd walk into there
	var p := pl.global_position + Vector3(0, 0.6, 0); var side := e.cross(Vector3.UP) * 0.35
	for o: Vector3 in [side, -side]:
		var q := PhysicsRayQueryParameters3D.create(p + o, p + o + e * 2.0); q.collision_mask = 1
		if pl is CollisionObject3D: q.exclude = [(pl as CollisionObject3D).get_rid()]
		if not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return false
	return true
func _rail(pl: Node3D, d: Vector3) -> bool:
	var p := pl.global_position + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(p, p + d * 2.9); q.collision_mask = 1
	if pl is CollisionObject3D: q.exclude = [(pl as CollisionObject3D).get_rid()]
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _lands(pl: Node3D, d: Vector3) -> bool:
	for i in range(4, int(REACH) + 1):
		if _floor_at(pl, pl.global_position + d * float(i)): return true
	return false
func _along_edge(pl: Node3D, d: Vector3, goal: Vector3) -> Vector3:
	var now := _edge_now()
	if now - _side_t > 1.0: _side = 0.0
	_side_t = now
	for a in range(20, 180, 20):
		for s: float in ([_side] if _side != 0.0 else [1.0, -1.0]):
			var e := d.rotated(Vector3.UP, deg_to_rad(a) * s)
			if _floor_at(pl, pl.global_position + e * 1.3) and _floor_at(pl, pl.global_position + e * 3.0) and _open(pl, e):
				if _side == 0.0: _ev("edge", "at %s nothing in reach, along it" % pl.global_position.snapped(Vector3.ONE * 0.1))
				_side = s
				return pl.global_position + e * 6.0
	return goal

func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	img.convert(Image.FORMAT_RGB8)
	img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	_shots.append(img)
	if _shots.size() == 6:
		var out := Image.create(640 * 3, 360 * 2, false, Image.FORMAT_RGB8)
		for i in 6: out.blit_rect(_shots[i], Rect2i(0, 0, 640, 360), Vector2i(640 * (i % 3), 360 * (i / 3)))
		out.save_png(strip + ".png")
		print("[o237] strip -> ", strip, ".png (t = 10..60 s after control)")

func _report() -> void:
	print("[o237] mode %s seed %d  %.0f s after control: lines %d, stuck nudges %d, falls %d, downs %d, hitches %d, camera closest %.2f m, %.2f s within 0.6 m" % [
		mode, _rng.seed, t, stats.lines, stats.stuck, stats.falls, stats.downs, stats.hitches, _cam_min, _cam_close_t])
	for e in log: print("[o237] %6.1f  %-10s %s" % [e[0], e[1], e[2]])

## what the boom ran into: a ray from the pivot back along the boom (the world only), the collider's path and size
func _why(pl: Node3D) -> String:
	var rig = Game.cam
	if rig == null or rig.get("pitch_node") == null: return ""
	var pv: Node3D = rig.pitch_node
	var from := pv.global_position
	var dir := pv.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 4.6); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var h := pv.get_world_3d().direct_space_state.intersect_ray(q)
	var s := ", pitch %.2f, boom %.2f, pivot %s" % [pv.rotation.x, (rig.arm as SpringArm3D).spring_length, from.snapped(Vector3.ONE * 0.1)]
	if h:
		var c: Node = h.collider
		var path := ""
		var n: Node = c
		for i in 4:
			if n == null: break
			path = String(n.name) + ("/" + path if path != "" else ""); n = n.get_parent()
		var sz := ""
		for ch in c.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape:
				var sh: Shape3D = (ch as CollisionShape3D).shape
				if sh is BoxShape3D: sz = " box %s" % (sh as BoxShape3D).size.snapped(Vector3.ONE * 0.1)
				else: sz = " " + sh.get_class()
				break
		s += ", boom hits %s%s at %s (%.2f m)" % [path, sz, (h.position as Vector3).snapped(Vector3.ONE * 0.1), from.distance_to(h.position)]
	else: s += ", boom ray clear"
	# what the camera's own hard probe (r 0.16, its exclude list) touches first along the boom, and what overlaps the pivot
	var sq := PhysicsShapeQueryParameters3D.new(); var sph := SphereShape3D.new(); sph.radius = 0.16
	sq.shape = sph; sq.transform = Transform3D(Basis(), from); sq.motion = dir * 4.3; sq.collision_mask = 1
	var ex = rig.get("_ex")
	if ex is Array: sq.exclude = ex
	var space := pv.get_world_3d().direct_space_state
	var r := space.cast_motion(sq)
	s += ", probe free %.2f" % (4.3 * (r[0] if r.size() > 0 else 1.0))
	if r.size() > 0 and r[0] < 1.0:
		sq.transform = Transform3D(Basis(), from + dir * 4.3 * r[1]); sq.motion = Vector3.ZERO
		for o in space.intersect_shape(sq, 4):
			var nn: Node = o.collider
			s += " [touches %s/%s %s]" % [nn.get_parent().name if nn.get_parent() else "", nn.name, nn.get_class()]
	return s
