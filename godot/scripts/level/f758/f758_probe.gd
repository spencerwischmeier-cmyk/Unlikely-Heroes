extends Node
## f758 probe (dev, headless, --fixed-fps 60): how near the lens comes to Vesk's chest wherever the traversal routes take him.
##   `--f758=<file>` beside `--traverse[=...]`: every spell under 0.6 m on the routes, and the places he stood on (2 m apart) into <file>.
##   `--f758-spin=<file>[,<file>...] --no-bots` : at each of those places he turns once round looking level, once looking up, jumping now
##      and then. `--f758-roam`: instead he runs, turns and jumps at random within 4 m of each place. `--f758-part=i/n` takes every n-th place. A place is listed when the lens comes under 0.6 m, worst first.
##   `--f758-count` with `--f758-spin=`: only counts the bodies cam92 has to sort round each place (its list stopped at 64), and quits.
const NEAR := 0.6
const EACH := 6.0         # s at a place
const ST := preload("res://scripts/level/traversal_test.gd")
var out := ""
var places: Array = []    # [x, y, z, case]
var trav: Node
var spell := {}
var spin := false
var i := -1
var t := 0.0
var wait := 14.0
var now := {}
var found: Array = []
var frames := 0
var under := [0, 0]       # frames under NEAR, under 0.3 m
var part := [0, 1]
var roam := OS.get_cmdline_user_args().has("--f758-roam")
var _rng := RandomNumberGenerator.new()
var _leg := 0.0
var seed_n := 0           # `--f758-seed=n`: another random walk
var steps := [0, 0]       # frames the lens moved over 0.3 m / 0.6 m against him
var _rel := Vector3.INF
var _rate := 0.0
const KEYS := ["move_forward", "move_back", "move_left", "move_right"]
var _grace := 0.0         # s after he was put back
var trace := OS.get_cmdline_user_args().has("--f758-trace")   # every frame under 0.6 m

func _ready() -> void:
	process_priority = 2000      # f1040: after pc127 (1000) and jitter263 (1500) have put the lens where it is drawn; before them it read the frame before
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f758="): out = a.get_slice("=", 1)
		if a.begins_with("--f758-seed="): seed_n = int(a.get_slice("=", 1))
		if a.begins_with("--f758-part="): part = Array(a.get_slice("=", 1).split("/")).map(func(x): return int(x))
		if a.begins_with("--f758-spin="):
			spin = true
			for f in a.get_slice("=", 1).split(","):
				for p in JSON.parse_string(FileAccess.get_file_as_string(f)):
					if not places.any(func(q): return Vector3(q[0], q[1], q[2]).distance_to(Vector3(p[0], p[1], p[2])) < 1.5): places.append(p)
	if spin: places = range(int(part[0]), places.size(), int(part[1])).map(func(k): return places[k]); print("[f758] %d places" % places.size())

func _dist() -> float:
	return get_viewport().get_camera_3d().global_position.distance_to(Game.player.global_position + Vector3(0, 1.2, 0))

func _say() -> String:
	var c = Game.cam; var p = Game.player
	return ("rides, " if p.riding else "") + "lift %.2f boom %.2f, Vesk %s up %.1f, lens %s, pivot %s, yaw %.2f pitch %.2f" % [c._lift723, c.arm.get_hit_length(), p.global_position.snapped(Vector3.ONE * 0.01), p.velocity.y, get_viewport().get_camera_3d().global_position.snapped(Vector3.ONE * 0.01), c.pitch_node.global_position.snapped(Vector3.ONE * 0.01), wrapf(c.yaw, -PI, PI), c.pitch]

func _process(dt: float) -> void:
	if Game.player == null or Game.cam == null or get_viewport().get_camera_3d() == null: return
	if spin: _turn(dt); return
	if trav == null:
		for n in get_tree().root.find_children("*", "", true, false): if n.get_script() == ST: trav = n
		return
	var who: String = trav.order[trav.cur] if trav.cur >= 0 and trav.cur < trav.order.size() else "-"
	if who == "-": return
	var p: Vector3 = Game.player.global_position
	if Game.player.grounded and not places.any(func(q): return Vector3(q[0], q[1], q[2]).distance_to(p) < 2.0): places.append([p.x, p.y, p.z, who]); _save()
	if float(trav.get("t")) < 0.1: return      # f1040: the test has just put him somewhere else and the camera is still on its way there
	var d := _dist()
	frames += 1
	if trace and d < 1.3: print("[f758]   %s f %d t %.2f  %.2f m %s" % [who, frames, trav.get("t") if trav.get("t") is float else -1.0, d, _say()])
	if d < NEAR: under[0] += 1
	if d < 0.3: under[1] += 1
	if d < NEAR and (spell.is_empty() or spell.who == who):
		if spell.is_empty(): spell = {d = 9.0, t = 0.0, who = who, s = ""}
		spell.t += dt
		if d < spell.d: spell.d = d; spell.s = _say()
	elif not spell.is_empty():
		print("[f758] ROUTE %s: %.2f m, %.2f s: %s" % [spell.who, spell.d, spell.t, spell.s]); spell = {}

func _save() -> void:
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(places))

func _exit_tree() -> void:
	if not spin: print("[f758] routes: %d frames, %d under 0.6 m, %d under 0.3 m, %d places" % [frames, under[0], under[1], places.size()])

func _turn(dt: float) -> void:
	if Game.story: (Game.story as Node).process_mode = Node.PROCESS_MODE_DISABLED
	wait -= dt
	if wait > 0.0: return
	if OS.get_cmdline_user_args().has("--f758-count"): _count(); return
	t += dt
	if i < 0 or t >= EACH:
		if i >= 0 and now.d < NEAR: found.append(now); print("[f758] NOW %.2f m, %.2f s / %.2f s, place %d %s: %s" % [now.d, now.t, now.t3, i, now.who, now.s])
		if i % 10 == 9: print("[f758] at %d: frames %d under %s steps %s" % [i, frames, under, steps])
		i += 1; t = 0.0
		if i >= places.size(): _end(); return
		var q: Array = places[i]
		now = {d = 9.0, t = 0.0, t3 = 0.0, who = q[3], s = ""}
		Game.player.global_position = Vector3(q[0], q[1] + 0.05, q[2]); Game.player.velocity = Vector3.ZERO
		Game.cam.yaw = 0.0; Game.cam.pitch = 0.0; Game.cam.snap(Game.player)
	if roam: _play(dt)
	else:
		var half := t / (EACH * 0.5)
		Game.cam.yaw = fposmod(half, 1.0) * TAU; Game.cam.pitch = 0.0 if half < 1.0 else 0.4; Game.cam.look_idle = 0.0
	var h: Vector3 = Vector3(places[i][0], 0, places[i][2]) - Game.player.global_position * Vector3(1, 0, 1)
	if (h.length() > (4.0 if roam else 1.0) or Game.player.global_position.y < places[i][1] - 1.0) and not Game.player.riding or h.length() > 25.0: Game.player.global_position = Vector3(places[i][0], places[i][1] + 0.05, places[i][2]); Game.player.velocity = Vector3.ZERO; Game.cam.snap(Game.player); _grace = 0.25
	if roam: pass
	elif fposmod(t, 1.0) < dt: Input.action_press("jump")
	elif fposmod(t, 1.0) > 0.25: Input.action_release("jump")
	_grace -= dt
	if t < 0.25 or _grace > 0.0: _rel = Vector3.INF; return      # (just put back; on a rail he rides on)
	var rel: Vector3 = get_viewport().get_camera_3d().global_position - Game.player.global_position
	if _rel != Vector3.INF:
		var m := rel.distance_to(_rel)
		if m > 0.3: steps[0] += 1
		if m > 0.6: steps[1] += 1
	_rel = rel
	var d := _dist()
	frames += 1
	if d < NEAR: under[0] += 1; now.t += dt
	if d < 0.3: under[1] += 1; now.t3 += dt
	if d < now.d: now.d = d; now.s = _say()
	if trace and d < NEAR + 0.1: print("[f758]   t %.2f %.2f m %s" % [t, d, _say()])

func _play(dt: float) -> void:
	if t <= dt: _rng.seed = hash(str(places[i])) + seed_n * 7919; _leg = 0.0
	_leg -= dt
	if _leg <= 0.0:
		_leg = _rng.randf_range(0.25, 0.9)
		for k in KEYS: Input.action_release(k)
		Input.action_release("jump")
		if _rng.randf() < 0.85: Input.action_press(KEYS[[0, 0, 0, 1, 2, 3][_rng.randi() % 6]])
		_rate = _rng.randf_range(-4.0, 4.0) if _rng.randf() < 0.6 else 0.0
		Game.cam.pitch = _rng.randf_range(-0.4, 0.45)
		if _rng.randf() < 0.45: Input.action_press("jump")
	Game.cam.yaw += _rate * dt; Game.cam.look_idle = 0.0

func _end() -> void:
	for k in KEYS: Input.action_release(k)
	found.sort_custom(func(a, b): return a.d < b.d)
	for f in found: print("[f758] PLACE %.2f m, under 0.6 for %.2f s, under 0.3 for %.2f s, %s: %s" % [f.d, f.t, f.t3, f.who, f.s])
	print("[f758] places %d, listed %d | frames %d, under 0.6 m %d, under 0.3 m %d | lens steps over 0.3 m %d, over 0.6 m %d" % [places.size(), found.size(), frames, under[0], under[1], steps[0], steps[1]])
	set_process(false); get_tree().quit()

func _count() -> void:
	var q := PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = preload("res://scripts/level/cam92/cam92.gd").R
	q.shape = b; q.collision_mask = 1; q.exclude = Game.cam._ex0 if "_ex0" in Game.cam else []
	var most := 0; var over := 0
	for p in places:
		q.transform = Transform3D(Basis(), Vector3(p[0], p[1] + 1.55, p[2]))
		var n: int = Game.player.get_world_3d().direct_space_state.intersect_shape(q, 512).size()
		most = maxi(most, n)
		if n > 64: over += 1; print("[f758] %d bodies at %s, %s" % [n, Vector3(p[0], p[1], p[2]).snapped(Vector3.ONE * 0.1), p[3]])
	print("[f758] places %d, over 64 bodies %d, most %d" % [places.size(), over, most])
	set_process(false); get_tree().quit()
