extends Node
## monkey497 (dev, health497): `--monkey497[=<game minutes>]` (default 20). A random-input player for a free-roam
## soak: presses the game's own input actions (move/look/jump/dash/fire/melee/hook, now and then pause) at random,
## and every HOP s puts Vesk in another story zone so the whole level gets visited. It logs:
##   [monkey497] stuck  - Vesk held a move key for STUCK s and moved under 0.5 m (then he is put elsewhere)
##   [monkey497] spike  - a frame over SPIKE_MS of process time (game script + engine)
##   [monkey497] fall   - Vesk below y -40 (out of the world)
##   [monkey497] t= ... - a once-a-minute line: position, zone, hull, nodes, orphans, audio players
## and at the end a summary, then quits. Seeded (`--monkey497-seed=<n>`, default 497) so a run can be repeated.
const HOP := 60.0
const STUCK := 10.0
const SPIKE_MS := 100.0     # headless on a shared box: wall-clock noise below this
const MOVES := ["move_forward", "move_back", "move_left", "move_right"]
const LOOKS := ["look_left", "look_right", "look_up", "look_down"]
const BUTTONS := ["jump", "dash", "fire", "melee", "hook"]
var mins := 20.0
var t := 0.0
var _next := 0.0
var _hop := HOP
var _held := {}           # action -> release time
var _mv_t := 0.0
var _mv_from := Vector3.INF
var _min_t := 60.0
var _zi := 0
var rng := RandomNumberGenerator.new()
var stats := { stuck = 0, spikes = 0, falls = 0, hops = 0, pauses = 0, worst_ms = 0.0, presses = 0 }
var stuck_at := []
var _last_frame := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 497
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--monkey497="): mins = float(a.substr(12))
		elif a.begins_with("--monkey497-seed="): rng.seed = int(a.substr(17))
	print("[monkey497] %.0f game minutes, seed %d" % [mins, rng.seed])

func _physics_process(dt: float) -> void:
	if get_tree().paused:
		# a pause we opened: close it again soon
		if Input.is_action_pressed("pause") == false and rng.randf() < 0.02: _tap("pause")
		return
	t += dt
	var p: Node3D = Game.player
	if p == null: return
	var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var fr := Engine.get_process_frames()
	if ms > SPIKE_MS and t > 5.0 and fr != _last_frame:
		_last_frame = fr
		stats.spikes += 1; stats.worst_ms = maxf(stats.worst_ms, ms)
		if stats.spikes <= 40: print("[monkey497] spike t=%.1f %.1f ms at %s zone %s" % [t, ms, p.global_position.snapped(Vector3.ONE * 0.1), _zone()])
	for a in _held.keys():
		if t >= float(_held[a]): Input.action_release(a); _held.erase(a)
	if t >= _next:
		_next = t + rng.randf_range(0.15, 0.9)
		var r := rng.randf()
		if r < 0.45: _hold(MOVES[rng.randi() % MOVES.size()], rng.randf_range(0.4, 3.0))
		elif r < 0.65: _hold(LOOKS[rng.randi() % LOOKS.size()], rng.randf_range(0.1, 0.8))
		elif r < 0.995: _hold(BUTTONS[rng.randi() % BUTTONS.size()], rng.randf_range(0.05, 0.6))
		else: _tap("pause"); stats.pauses += 1
	# stuck: a move key held, and he hasn't gone anywhere
	var moving := false
	for m in MOVES: moving = moving or _held.has(m)
	if moving and not Game.input_locked:
		if _mv_from == Vector3.INF: _mv_from = p.global_position; _mv_t = t
		elif p.global_position.distance_to(_mv_from) > 0.5: _mv_from = p.global_position; _mv_t = t
		elif t - _mv_t > STUCK:
			stats.stuck += 1
			stuck_at.append([snapped(t, 0.1), p.global_position.snapped(Vector3.ONE * 0.1), _zone()])
			print("[monkey497] stuck t=%.1f at %s zone %s" % [t, p.global_position.snapped(Vector3.ONE * 0.1), _zone()])
			_hop_now(); _mv_from = Vector3.INF
	else: _mv_from = Vector3.INF
	if p.global_position.y < -40.0:
		stats.falls += 1; print("[monkey497] fall t=%.1f from %s" % [t, p.global_position.snapped(Vector3.ONE * 0.1)]); _hop_now()
	if t >= _hop: _hop = t + HOP; _hop_now()
	if t >= _min_t:
		_min_t += 60.0
		var ap := 0; var playing := 0
		for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): ap += 1; playing += int((n as AudioStreamPlayer3D).playing)
		print("[monkey497] t=%.0f at %s zone %s nodes %d orphans %d audio3d %d (%d playing) objects %d" % [t, p.global_position.snapped(Vector3.ONE * 0.1), _zone(),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), ap, playing, Performance.get_monitor(Performance.OBJECT_COUNT)])
	if t >= mins * 60.0:
		for a in _held.keys(): Input.action_release(a)
		print("[monkey497] done %s stuck_at %s" % [str(stats), str(stuck_at)])
		get_tree().quit(0)

func _hold(a: String, secs: float) -> void:
	if not InputMap.has_action(a): return
	Input.action_press(a); _held[a] = t + secs; stats.presses += 1

func _tap(a: String) -> void:
	if not InputMap.has_action(a): return
	var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false; Input.parse_input_event(e2)

func _zone() -> String:
	var s: Node = Game.story
	if s == null or Game.player == null: return "?"
	var p: Vector3 = Game.player.global_position
	for z in s.get("zones"):
		var r: Rect2 = z.get("rect", Rect2())
		if r.has_point(Vector2(p.x, p.z)): return String(z.id)
	return "-"

func _hop_now() -> void:
	var s: Node = Game.story
	if s == null or (s.get("zones") as Array).is_empty(): return
	var zs: Array = s.zones
	_zi = (_zi + 1 + rng.randi() % 3) % zs.size()
	var r: Rect2 = zs[_zi].get("rect", Rect2())
	if r.size == Vector2.ZERO: return
	var c := r.get_center()
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, 80, c.y), Vector3(c.x, -30, c.y), 1)
	q.exclude = [Game.player.get_rid()]
	var h := space.intersect_ray(q)
	if h.is_empty(): return
	Game.player.global_position = (h.position as Vector3) + Vector3(0, 0.5, 0)
	if "velocity" in Game.player: Game.player.velocity = Vector3.ZERO
	stats.hops += 1
