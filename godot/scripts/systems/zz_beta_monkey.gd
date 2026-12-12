extends Node
## Beta-tester "monkey": plays like a restless (and sometimes abusive) player and watches for things going
## wrong. Idle unless started with `-- --no-title --beta-monkey`. Feeds real input events (actions, number
## keys, Esc), so it goes through the same code a player does.
##   --mk-secs=<s>     quit after s game seconds (default 600) with a summary
##   --mk-seed=<n>     random seed (default 1)
##   --mk-tour         every --mk-hop seconds (default 40) hop to the next checkpoint and play there, so one run
##                     covers the whole level (otherwise it plays wherever the story puts it)
##   --mk-god          refill hull (keeps a long run from spending its time knocked out)
## Prints `[monkey] BUG|WARN <what> at <pos>` as it goes, and `[monkey] SUMMARY ...` at the end.
## Watches: NaN / runaway speed, time scale stuck slowed, tree stuck paused after the pause menu was closed,
## fall-off-the-world spots (clustered), respawn fall loops, stuck spots (input held, no movement),
## knockouts, node growth.

var args := OS.get_cmdline_user_args()
var on := args.has("--beta-monkey")
var rng := RandomNumberGenerator.new()
var secs := 600.0
var tour := args.has("--mk-tour")
var god := args.has("--mk-god")
var hop := 40.0
var t := 0.0
var rt0 := 0
var next_intent := 3.0
var held: Array = []          # [action, release_at]
var move_dir := Vector2.ZERO
var move_until := 0.0
var paused_by_me := false
var other_pause_t := 0.0
var pause_close_at := 0.0
var unpaused_at := -1.0
var slow_since := -1.0
var hop_i := 0
var hop_at := 0.0
var last_hop_pos := Vector3.ZERO
var stuck_ref := Vector3.ZERO
var stuck_t := 0.0
var falls: Array = []         # positions just before a fall
var last_ground := Vector3.ZERO
var last_respawn_t := -99.0
var quick_refalls := 0
var downs := 0
var hurts := 0
var kills := 0
var reported := {}            # dedupe key -> count
var nodes0 := 0
var max_speed := 0.0
var max_speed_at := Vector3.ZERO
var intents := {}
var cps: Array = []
var roster := {}              # --mk-roster: enemy script -> count of distinct bots seen
var roster_seen := {}
var trail: Array = []         # [t, pos, vel, floor, state] every 0.2 s for the last 3 s
var trail_t := 0.0
var last_intent := ""

func _ready() -> void:
	for a in args:
		if a.begins_with("--mk-place="):   # x,y,z[,yaw_deg[,pitch_deg]]: put Vesk there after 1.5 s (screenshots of a spot)
			var n := a.get_slice("=", 1).split_floats(",")
			get_tree().create_timer(1.5).timeout.connect(func():
				Game.player.global_position = Vector3(n[0], n[1], n[2]); Game.player.velocity = Vector3.ZERO
				var cam = Game.player.cam
				if n.size() > 3 and cam and "yaw" in cam: cam.yaw = deg_to_rad(n[3])
				if n.size() > 4 and cam and "pitch" in cam: cam.pitch = deg_to_rad(n[4]))
	if args.has("--mk-roster"):   # list every enemy kind that appears (by script), once each, with zone and spot
		var tm := Timer.new(); tm.wait_time = 0.5; tm.autostart = true; tm.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(tm)
		tm.timeout.connect(_roster)
		get_tree().set_auto_accept_quit(true)
		tree_exiting.connect(func(): print("[roster] SUMMARY %s" % JSON.stringify(roster)))
	for a in args:
		if a.begins_with("--mk-walk="):   # x1,y,z1,x2,z2,secs,every[,yaw]: glide Vesk from 1 to 2, saving a frame every `every` s to /tmp/mkwalk_NN.png
			var w := a.get_slice("=", 1).split_floats(",")
			_walk.call_deferred(w)
	if not on: set_process(false); return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var seed := 1
	for a in args:
		if a.begins_with("--mk-secs="): secs = float(a.get_slice("=", 1))
		elif a.begins_with("--mk-seed="): seed = int(a.get_slice("=", 1))
		elif a.begins_with("--mk-hop="): hop = float(a.get_slice("=", 1))
	rng.seed = seed
	rt0 = Time.get_ticks_msec()
	Game.player_fell.connect(_on_fell)
	Game.player_downed.connect(func(): downs += 1)
	Game.player_hurt.connect(func(_h): hurts += 1)
	Game.bot_killed.connect(func(_b, _p, _k): kills += 1)

func _report(level: String, what: String, pos := Vector3.INF) -> void:
	var key := level + what
	reported[key] = int(reported.get(key, 0)) + 1
	if reported[key] > 3: return
	var p := Game.player.global_position if (pos == Vector3.INF and is_instance_valid(Game.player)) else pos
	print("[monkey] %s %s at (%.1f, %.1f, %.1f) t=%.0f area=%s" % [level, what, p.x, p.y, p.z, t, _area(p)])

func _area(p: Vector3) -> String:
	var best := -1; var bd := INF
	if Game.level and "checkpoints" in Game.level:
		for i in Game.level.checkpoints.size():
			var d: float = (Game.level.checkpoints[i].pos as Vector3).distance_to(p)
			if d < bd: bd = d; best = i
	var z: String = Game.story.current_id() if Game.story else ""
	return "%s/cp%d(%.0fm)" % [z, best, bd]

func _on_fell() -> void:
	falls.append(last_ground)
	var tr := trail.map(func(e): return "%.1f:(%.1f,%.1f,%.1f)v(%.0f,%.0f,%.0f)%s%s" % [e[0] - t, e[1].x, e[1].y, e[1].z, e[2].x, e[2].y, e[2].z, "F" if e[3] else "", e[4]])
	print("[monkey] FALL from (%.1f, %.1f, %.1f) last intent %s; trail %s" % [last_ground.x, last_ground.y, last_ground.z, last_intent, " ".join(tr.slice(-12))])
	trail.clear()
	if t - last_respawn_t < 4.0:
		quick_refalls += 1
		_report("WARN", "fell again within 4 s of being put back (checkpoint right next to a drop?)", last_ground)
	last_respawn_t = t

func _act(action: String, pressed: bool, strength := 1.0) -> void:
	if not InputMap.has_action(action): return
	var e := InputEventAction.new()
	e.action = action; e.pressed = pressed; e.strength = strength if pressed else 0.0
	Input.parse_input_event(e)

func _key(k: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.physical_keycode = k; e.pressed = p
		Input.parse_input_event(e)

func _tap(action: String, dur := 0.08) -> void:
	_act(action, true); held.append([action, t + dur])

func _process(dt: float) -> void:
	if not is_instance_valid(Game.player): return
	if nodes0 == 0 and preload("res://scripts/level/nodes296/nodes296.gd").built(t): nodes0 = get_tree().get_node_count()
	var real_dt := dt / maxf(Engine.time_scale, 0.01) if not get_tree().paused else dt
	t += real_dt
	var p: Vector3 = Game.player.global_position
	var v: Vector3 = Game.player.velocity
	if is_nan(p.x) or is_nan(p.y) or is_nan(p.z) or is_nan(v.length()):
		_report("BUG", "player position or velocity is NaN", last_ground)
	if v.length() > max_speed: max_speed = v.length(); max_speed_at = p
	if v.length() > 90.0: _report("WARN", "runaway speed %.0f m/s" % v.length())
	if Game.player.is_on_floor(): last_ground = p
	trail_t += real_dt
	if trail_t > 0.2:
		trail_t = 0.0
		var st := ""
		if Game.player.get("riding"): st += "R"
		if Game.player.get("dash_t") and float(Game.player.dash_t) > 0.0: st += "D"
		if int(Game.player.get("slam")) > 0: st += "S"
		if Game.player.get("swing_hook"): st += "H"
		trail.append([t, p, v, Game.player.is_on_floor(), st])
		if trail.size() > 15: trail.pop_front()
	if god and Game.player.combat and "hull" in Game.player.combat: Game.player.combat.hull = maxi(Game.player.combat.hull, 3)

	# --- watchers ---
	if not get_tree().paused and Engine.time_scale < 0.95:
		if slow_since < 0.0: slow_since = t
		elif t - slow_since > 8.0: _report("BUG", "time scale stuck at %.2f for 8 s" % Engine.time_scale); slow_since = t
	else: slow_since = -1.0
	if unpaused_at > 0.0 and t - unpaused_at > 2.0:
		if get_tree().paused:
			_report("BUG", "game still paused 2 s after the pause menu was closed with Esc")
			var m := get_parent().get_node_or_null("Menus")
			var g := get_parent().get_node_or_null("Gizmart")
			print("[monkey]   state: menus=%s gizmart_open=%s input_locked=%s time_scale=%.2f held=%s last=%s" % [
				m.get("state") if m else "?", g.get("open_i") if g else "?", Game.input_locked, Engine.time_scale, held, last_intent])
		unpaused_at = -1.0

	# release held actions
	for h in held.duplicate():
		if t >= h[1]: _act(h[0], false); held.erase(h)

	# pause handling: the monkey opens the pause menu now and then, and closes it with Esc
	if paused_by_me:
		if t >= pause_close_at:
			if get_tree().paused:
				_tap("pause", 0.1)   # held a few frames like a real key press (some UI polls just_pressed)
				unpaused_at = t
			paused_by_me = false
		return
	if get_tree().paused:   # a shop / menu the monkey didn't open on purpose: browse it, then back out with Esc
		other_pause_t += real_dt
		if other_pause_t > 4.0 and other_pause_t - real_dt <= 4.0: _tap("pause", 0.1)
		if other_pause_t > 8.0: _report("BUG", "stuck paused: a shop/menu did not close on Esc"); other_pause_t = 0.0
		return
	other_pause_t = 0.0

	# stuck watch: moving on purpose but going nowhere
	if move_dir.length() > 0.5 and t < move_until:
		if p.distance_to(stuck_ref) > 1.5: stuck_ref = p; stuck_t = 0.0
		else:
			stuck_t += real_dt
			if stuck_t > 12.0: _report("WARN", "held move input 12 s but moved < 1.5 m (stuck spot?)"); stuck_t = 0.0; _tap("jump"); _tap("dash")
	else: stuck_ref = p; stuck_t = 0.0

	# tour hops
	if tour and t >= hop_at:
		hop_at = t + hop
		if cps.is_empty() and Game.level and "checkpoints" in Game.level:
			for c in Game.level.checkpoints: cps.append(c.pos)
		if not cps.is_empty():
			var c: Vector3 = cps[hop_i % cps.size()]; hop_i += 1
			Game.player.global_position = c + Vector3(0, 0.5, 0); Game.player.velocity = Vector3.ZERO
			Game.player.respawn_pos = c
			last_respawn_t = t
			print("[monkey] hop %d -> checkpoint (%.1f, %.1f, %.1f) area=%s" % [hop_i, c.x, c.y, c.z, _area(c)])

	# movement axes
	var mv := move_dir if t < move_until else Vector2.ZERO
	_axis("move_left", "move_right", mv.x); _axis("move_forward", "move_back", -mv.y)

	if t >= next_intent: _intent(); next_intent = t + rng.randf_range(0.15, 1.2)
	if t >= secs: _finish()

func _axis(neg: String, pos: String, x: float) -> void:
	if x < -0.2: _act(neg, true, -x); _act(pos, false)
	elif x > 0.2: _act(pos, true, x); _act(neg, false)
	else: _act(neg, false); _act(pos, false)

func _intent() -> void:
	var r := rng.randf()
	if args.has("--mk-pause-heavy") and rng.randf() < 0.3: r = 0.97   # --mk-pause-heavy: a third of the intents open the pause menu
	var name := ""
	if r < 0.30:
		name = "move"; move_dir = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 1.0); move_until = t + rng.randf_range(0.5, 4.0)
	elif r < 0.42:
		name = "jump"; _tap("jump", rng.randf_range(0.05, 0.4))
		if rng.randf() < 0.5: _later_tap("jump", 0.3)
	elif r < 0.50: name = "dash"; _tap("dash")
	elif r < 0.62: name = "fire"; _tap("fire", rng.randf_range(0.1, 2.0))
	elif r < 0.70:
		name = "melee"
		for i in rng.randi_range(1, 4): _later_tap("melee", i * 0.22)
	elif r < 0.74: name = "slam"; _tap("jump", 0.3); _later_tap("jump", 0.35); _later_tap("melee", 0.7)
	elif r < 0.79: name = "weapon_key"; _key([KEY_1, KEY_2, KEY_3, KEY_4][rng.randi() % 4])
	elif r < 0.82: name = "weapon_cycle"; _tap("weapon_next" if rng.randf() < 0.5 else "weapon_prev")
	elif r < 0.84: name = "wheel"; _tap("weapon_wheel", rng.randf_range(0.2, 1.5))
	elif r < 0.87: name = "ping"; _tap("dodger_ping")
	elif r < 0.90: name = "interact"; _tap("interact")
	elif r < 0.93: name = "hook"; _tap("hook", rng.randf_range(0.1, 1.0))
	elif r < 0.96:
		name = "look"; var a: String = ["look_left", "look_right", "look_up", "look_down"][rng.randi() % 4]; _tap(a, rng.randf_range(0.2, 1.0))
	elif r < 0.985:
		name = "pause"; _tap("pause", 0.1); paused_by_me = true; unpaused_at = -1.0; pause_close_at = t + rng.randf_range(0.2, 3.0)
	else:
		name = "mash"   # everything at once for a moment
		for a in ["jump", "dash", "fire", "melee", "hook", "dodger_ping", "weapon_next"]: _tap(a, rng.randf_range(0.05, 0.3))
	intents[name] = int(intents.get(name, 0)) + 1
	last_intent = name

func _later_tap(action: String, delay: float) -> void:
	get_tree().create_timer(delay, true, false, true).timeout.connect(func(): if not paused_by_me: _tap(action))

func _finish() -> void:
	set_process(false)
	for h in held: _act(h[0], false)
	# cluster fall spots (3 m)
	var clusters: Array = []
	for f in falls:
		var hit := false
		for c in clusters:
			if (c.p as Vector3).distance_to(f) < 3.0: c.n += 1; hit = true; break
		if not hit: clusters.append({"p": f, "n": 1})
	clusters.sort_custom(func(a, b): return a.n > b.n)
	for c in clusters.slice(0, 8):
		var q: Vector3 = c.p
		print("[monkey] FALLSPOT x%d last ground (%.1f, %.1f, %.1f) area=%s" % [c.n, q.x, q.y, q.z, _area(q)])
	print("[monkey] SUMMARY secs=%.0f real=%.0fs falls=%d quick_refalls=%d downs=%d hurts=%d kills=%d max_speed=%.0f nodes %d->%d intents=%s reports=%d" % [
		t, (Time.get_ticks_msec() - rt0) / 1000.0, falls.size(), quick_refalls, downs, hurts, kills, max_speed,
		nodes0, get_tree().get_node_count(), JSON.stringify(intents), reported.size()])
	get_tree().quit()

func _roster() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		var id := b.get_instance_id()
		if roster_seen.has(id): continue
		roster_seen[id] = true
		var sc: Script = b.get_script()
		var k: String = sc.resource_path.get_file().get_basename() if sc else b.get_class()
		roster[k] = int(roster.get(k, 0)) + 1
		var z: String = Game.story.current_id() if Game.story else ""
		var p: Vector3 = b.global_position if b is Node3D else Vector3.ZERO
		print("[roster] %s in zone %s at (%.0f, %.0f, %.0f)" % [k, z, p.x, p.y, p.z])

func _walk(w: PackedFloat64Array) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	var a := Vector3(w[0], w[1], w[2]); var b := Vector3(w[3], w[1], w[4])
	var secs: float = w[5]; var every: float = w[6]
	var cam = Game.player.cam
	if w.size() > 7 and cam and "yaw" in cam: cam.yaw = deg_to_rad(w[7])
	var t := 0.0; var n := 0; var next := 0.0
	while t <= secs:
		Game.player.global_position = a.lerp(b, t / secs); Game.player.velocity = Vector3.ZERO
		if w.size() > 7 and cam and "yaw" in cam: cam.yaw = deg_to_rad(w[7])
		if t >= next:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/mkwalk_%02d.png" % n); n += 1; next += every
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		t += get_process_delta_time()
	print("[monkey] walk done, %d frames" % n)
	get_tree().quit()
