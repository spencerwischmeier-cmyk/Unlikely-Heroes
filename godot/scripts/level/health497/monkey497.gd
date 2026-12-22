extends Node
## monkey497 (dev, health497): `--monkey497[=<game minutes>]` (default 20). A random-input player for a free-roam
## soak: presses the game's own input actions (move/look/jump/dash/fire/melee/hook, now and then pause) at random,
## and every HOP s puts Vesk on another checkpoint (health499: was a story zone's centre, dropped from the sky) so the
## whole level gets visited. It logs:
##   [monkey497] stuck  - Vesk held a move key for STUCK s and moved under 0.5 m (then he is put elsewhere)
##   [monkey497] spike  - a frame over SPIKE_MS of process time (game script + engine)
##   [monkey497] fall_edge / fall_through - Vesk below y -20 (player.gd respawns at -25; health499: the old -40 check
##                        never fired). fall_through: there was a collider just under the floor line where he dropped.
##   [monkey497] oob    - (health499) standing on something more than OOB_M from every story zone
##                        and every checkpoint (s664)
##   [monkey497] pocket - (s664) 15 s of move keys and never 2.5 m away from one spot
##   [monkey497] event  - at the end, every stuck / fall / oob / spike over 250 ms, one line each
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
var stats := { stuck = 0, spikes = 0, falls = 0, fall_through = 0, oob = 0, hops = 0, pauses = 0, worst_ms = 0.0, presses = 0 }
var stuck_at := []
var _last_frame := -1
var _last_us := 0
var _trail := []          # [t, pos, grounded] for the last 3 s
var _oob_t := 0.0
var events := []          # [kind, t, pos, zone, note]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 497
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--monkey497="): mins = float(a.substr(12))
		elif a.begins_with("--monkey497-seed="): rng.seed = int(a.substr(17))
	print("[monkey497] %.0f game minutes, seed %d" % [mins, rng.seed])
	_map.call_deferred()

## the zones and checkpoints the events are read against (one line each)
func _map() -> void:
	while Game.story == null or (Game.story.get("zones") as Array).is_empty() or Game.level == null: await get_tree().process_frame
	for z in Game.story.zones: print("[monkey497] zone %s rect %s y %s" % [z.id, str(z.get("rect", Rect2())), str(z.get("y", "-"))])
	for c in Game.level.checkpoints: print("[monkey497] checkpoint %s" % str((c.pos as Vector3).snapped(Vector3.ONE * 0.1)))

func _physics_process(dt: float) -> void:
	if get_tree().paused:
		# a pause we opened: close it again soon
		if Input.is_action_pressed("pause") == false and rng.randf() < 0.02: _tap("pause")
		return
	t += dt
	var p: Node3D = Game.player
	if p == null: return
	# health499: the frame's own wall time (Performance's TIME_PROCESS is refreshed about once a second, so one slow
	# second was logged once per tick)
	var now_us := Time.get_ticks_usec()
	var ms := (now_us - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now_us
	var fr := Engine.get_process_frames()
	if ms > SPIKE_MS and t > 5.0 and fr != _last_frame:
		_last_frame = fr
		stats.spikes += 1; stats.worst_ms = maxf(stats.worst_ms, ms)
		if ms > 250.0: events.append(["spike", t, p.global_position.snapped(Vector3.ONE * 0.1), _zone(), "%.0f ms" % ms])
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
			events.append(["stuck", t, p.global_position.snapped(Vector3.ONE * 0.1), _zone(), "held " + ",".join(_held.keys())])
			print("[monkey497] stuck t=%.1f at %s zone %s" % [t, p.global_position.snapped(Vector3.ONE * 0.1), _zone()])
			_hop_now(); _mv_from = Vector3.INF
	else: _mv_from = Vector3.INF
	_pocket(p, moving, dt)
	_trail.append([t, p.global_position, bool(p.get("grounded"))])
	while not _trail.is_empty() and t - float(_trail[0][0]) > 3.0: _trail.pop_front()
	if p.global_position.y < -20.0: _fell(p)
	_oob(p)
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
		for e in events: print("[monkey497] event %s t=%.1f at %s zone %s %s" % e)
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
	# health499: hop to a checkpoint (a real floor the player can reach), not a ray from the sky, which could set him
	# on a roof and log the monkey's own out-of-bounds
	var L = Game.level
	if L == null or not (L.get("checkpoints") is Array) or (L.checkpoints as Array).is_empty(): return
	var cps: Array = L.checkpoints
	_zi = (_zi + 1 + rng.randi() % 5) % cps.size()
	Game.player.global_position = (cps[_zi].pos as Vector3) + Vector3(0, 0.4, 0)
	if "velocity" in Game.player: Game.player.velocity = Vector3.ZERO
	_trail.clear()
	stats.hops += 1

## below the level: where did he leave the floor, and was there floor under that spot (fall-through) or not (an edge)
func _fell(p: Node3D) -> void:
	var g := Vector3.INF
	for i in range(_trail.size() - 1, -1, -1):
		if bool(_trail[i][2]): g = _trail[i][1]; break
	var kind := "fall_edge"
	var note := ""
	if g != Vector3.INF:
		# the first spot after the last grounded one that is 1.5 m under it: is there a collider just under the floor line?
		var drop := g
		for e in _trail:
			if (e[1] as Vector3).y < g.y - 1.5: drop = e[1]; break
		var q := PhysicsRayQueryParameters3D.create(Vector3(drop.x, g.y + 0.6, drop.z), Vector3(drop.x, g.y - 1.0, drop.z), 1)
		q.exclude = [p.get_rid()]
		var h := (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): kind = "fall_through"; note = "floor %s under the drop at %s" % [str((h.position as Vector3).snapped(Vector3.ONE * 0.1)), str(drop.snapped(Vector3.ONE * 0.1))]
		else: note = "left the floor at %s" % str(g.snapped(Vector3.ONE * 0.1))
		note += " on " + _floor_name(g)
	stats.falls += 1
	if kind == "fall_through": stats.fall_through += 1
	events.append([kind, t, (g if g != Vector3.INF else p.global_position).snapped(Vector3.ONE * 0.1), _zone(), note])
	print("[monkey497] %s t=%.1f %s" % [kind, t, note])
	if kind == "fall_through" or OS.get_cmdline_user_args().has("--monkey497-trail"):
		var last := -1.0
		for e in _trail:
			if float(e[0]) - last < 0.1: continue
			last = float(e[0])
			print("[monkey497]   trail t=%.2f %s %s" % [float(e[0]), str((e[1] as Vector3).snapped(Vector3.ONE * 0.01)), "ground" if bool(e[2]) else "air"])
	_trail.clear()
	_hop_now()

## s664: "stuck" needs one key held for STUCK s, which random presses hardly ever do. A pocket: POCKET_S of move keys in
## all, and he never got POCKET_M away from where he was. Logged only (he isn't moved), so runs stay repeatable.
const POCKET_S := 15.0
const POCKET_M := 2.5
var _pk_from := Vector3.INF
var _pk_t := 0.0
func _pocket(p: Node3D, moving: bool, dt: float) -> void:
	if _pk_from == Vector3.INF or p.global_position.distance_to(_pk_from) > POCKET_M: _pk_from = p.global_position; _pk_t = 0.0; return
	if moving and not Game.input_locked: _pk_t += dt
	if _pk_t < POCKET_S: return
	_pk_t = 0.0
	events.append(["pocket", t, p.global_position.snapped(Vector3.ONE * 0.1), _zone(), "from %s" % str(_pk_from.snapped(Vector3.ONE * 0.1))])
	print("[monkey497] pocket t=%.1f at %s zone %s" % [t, p.global_position.snapped(Vector3.ONE * 0.1), _zone()])

## s664: what he stands on (the collider's path and layers), for the events
func _floor_name(at: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.2, 0xFFFFFFFF)
	q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var h := (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or not (h.collider is Node): return "nothing"
	return "%s layer %d" % [str((Game.level as Node).get_path_to(h.collider)), int(h.collider.get("collision_layer"))]

## out of bounds: standing on something more than OOB_M from every story zone (roofs, the far side of a wall)
const OOB_M := 30.0
func _oob(p: Node3D) -> void:
	if not bool(p.get("grounded")) or t < _oob_t: return
	_oob_t = t + 1.0
	var s: Node = Game.story
	if s == null: return
	var xz := Vector2(p.global_position.x, p.global_position.z)
	for z in s.get("zones"):
		var r: Rect2 = z.get("rect", Rect2())
		if r.size != Vector2.ZERO and r.grow(OOB_M).has_point(xz): return
	# s664: a checkpoint near by is part of the level too (the zone rects leave out the routes between the fights)
	for c in Game.level.checkpoints:
		if (c.pos as Vector3).distance_to(p.global_position) < OOB_M: return
	stats.oob += 1
	var on := "on " + _floor_name(p.global_position)
	events.append(["oob", t, p.global_position.snapped(Vector3.ONE * 0.1), _zone(), on])
	print("[monkey497] oob t=%.1f at %s %s" % [t, p.global_position.snapped(Vector3.ONE * 0.1), on])
	_hop_now()
