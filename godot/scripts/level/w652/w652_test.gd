extends Node
## `--w652-test` (with --liberate=all --no-bots --no-title --no-cutscenes, --life43-calm): stands Vesk by every one of life43's
## spots with people w652 knows, starts each of their habits and checks that the hand really moves, the tool or counter is in it,
## the seat stands on the floor, and that everyone is back as before afterwards. Then cuts habits short with danger near.
## `--w652-test=chat,vendor` = those kinds only (three runs side by side take a minute). Ends the game: exit 0 = ALL PASS.

const W652 := preload("res://scripts/level/w652/w652.gd")
var W: Node
var fails := 0
var checks := 0
var seen := {}      # pose layer's instance id -> where the hands were drawn

func _ready() -> void:
	_run()

func _ok(v: bool, s: String) -> void:
	checks += 1
	if not v: fails += 1
	print("[w652-test] %s %s" % ["PASS" if v else "FAIL", s])

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _hand(r: Dictionary, side: String) -> Vector3:
	return (seen.get(r.mod.get_instance_id(), {}) as Dictionary).get(side, (r.n as Node3D).global_position)

## the skeleton takes the pose layers' work back after each draw: the hands are read at the moment the layer has run
func _watch(m) -> void:
	if seen.has(m.get_instance_id()): return
	seen[m.get_instance_id()] = {}
	m.modification_processed.connect(func():
		var sk: Skeleton3D = m.get_skeleton()
		for side in ["Right", "Left"]: seen[m.get_instance_id()][side] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin)

func _park(g: Dictionary) -> void:
	var c: Vector3 = (g.root as Node3D).global_position
	var pl: Node3D = Game.player
	pl.global_position = c + (g.root as Node3D).global_basis.z.normalized() * 7.0 + Vector3(0, 0.3, 0)
	pl.set("velocity", Vector3.ZERO)

func _run() -> void:
	await _secs(8.0)
	W = W652.inst
	_ok(W != null and W.l43 != null, "the node runs and has found life43")
	if W == null or W.l43 == null: _end(); return
	W.set_process(true)
	W.auto = false
	var done := {}
	var only: Array = []
	for a in OS.get_cmdline_user_args(): if a.begins_with("--w652-test="): only = Array(a.trim_prefix("--w652-test=").split(","))
	var spots := 0
	for i in W.l43.groups.size():
		var g: Dictionary = W.l43.groups[i]
		var k := String(g.d.k)
		if not W652.DO.has(k) or (not only.is_empty() and not only.has(k)): continue
		if int(done.get(k, 0)) >= 2: continue
		Game.player.set_physics_process(false)
		Game.player.global_position = Vector3(g.at.x, g.at.y + 0.3, g.at.z + 7.0) if g.root == null else Game.player.global_position
		for j in 60:
			await _secs(0.25)
			if g.root != null and is_instance_valid(g.root) and (g.root as Node).is_inside_tree(): break
		if g.root == null: print("[w652-test] spot %d (%s) is not built" % [i, k]); continue
		if g.root == null: continue
		_park(g)
		await _secs(1.5)
		if g.root == null or not is_instance_valid(g.root): continue
		var rs: Array = W.people.values().filter(func(r): return is_instance_valid(r.n) and is_same(r.root, g.root))
		if rs.is_empty(): _ok(false, "%s at %s has people" % [k, (g.root as Node3D).global_position]); continue
		done[k] = int(done.get(k, 0)) + 1; spots += 1
		for h in (W652.DO[k] as Array).map(func(e): return e[0]): await _habit(rs[0], h)
		if k in ["chat", "vendor", "fisher", "sweep"] and done[k] == 1: await _cut(rs[0], W652.DO[k][0][0])
	for k in (W652.DO.keys() if only.is_empty() else only): _ok(done.has(k), "a spot of kind %s was checked (%d)" % [k, done.get(k, 0)])
	print("[w652-test] %d spots, started %s, cut %d" % [spots, W.stats.started, W.stats.cut])
	_end()

func _wait_free(r: Dictionary) -> bool:
	for j in 120:
		if not is_instance_valid(r.n): return false
		if W.can(r, Game.player.global_position): return true
		await _secs(0.25)
	return false

func _habit(r: Dictionary, h: String) -> void:
	var nm := "%s %s %s" % [r.k, r.it.sp, h]
	if not await _wait_free(r):
		_ok(false, "%s: free to start (h %s, reacting %s, danger %s, clip %s, input %s, visible %s)" % [nm, r.h, W._reacting(r), W._danger(r), r.it.clip, Game.input_locked, (r.n as Node3D).is_visible_in_tree()]); return
	W._mod(r); _watch(r.mod)
	r.mod.active = true
	await _secs(0.2)
	var a0 := _hand(r, "Right"); var b0 := _hand(r, "Left")
	if not W.can(r, Game.player.global_position): await _wait_free(r)
	var clip := String((r.it.ap as AnimationPlayer).current_animation)
	W.start(r, h)
	r.dur = 3.0 if h != "sit" else 5.0
	await _secs(2.4 if h != "sit" else 4.4)
	var a := _hand(r, "Right"); var b := _hand(r, "Left")
	_ok(r.w > 0.95, "%s: is under way (w %.2f)" % [nm, r.w])
	var held: bool = W652.g652_has(r)      # g652 has the broom: a rest stops the sweeping, hands stay on the shaft
	if held: await _held(r, nm)
	else: _ok(maxf(a.distance_to(a0), b.distance_to(b0)) > 0.12, "%s: a hand moved %.2f m" % [nm, maxf(a.distance_to(a0), b.distance_to(b0))])
	if h in ["counter", "broom"] and not held:
		for i in 2:
			var d: float = (a if i == 0 else b).distance_to(r.mod.arms[i].v)
			_ok(d < 0.25, "%s: %s hand is %.2f m from what it holds" % [nm, ["right", "left"][i], d])
	if h == "broom" and not held: _ok(String((r.it.ap as AnimationPlayer).current_animation) == "idle", "%s: stands still in %s (was %s)" % [nm, r.it.ap.current_animation, clip])
	if h == "sit":
		var s: Node3D = r.stool
		var top := s.global_position
		var q := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.6, 0), top - Vector3(0, 3, 0), 1)
		var hit := (Game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		var want: float = (r.root as Node3D).global_position.y
		_ok(not hit.is_empty() and absf(hit.position.y - want) < 0.12, "%s: floor under the seat at %.2f, his floor %.2f" % [nm, hit.get("position", Vector3.INF).y, want])
		_ok(r.sat == "on" and String((r.it.ap as AnimationPlayer).current_animation) == "sl/sit", "%s: he sits (%s)" % [nm, r.it.ap.current_animation])
	for j in 40:
		await _secs(0.25)
		if r.h == "" and not r.turned: break
	_back(r, nm)
	if held:
		var z := (r.n as Node3D).position
		await _secs(1.5)
		_ok((r.n as Node3D).position.distance_to(z) > 0.1 or float(r.p.lane.y) - float(r.p.lane.x) < 0.3, "%s: sweeps on (%.2f m)" % [nm, (r.n as Node3D).position.distance_to(z)])
	elif h == "broom":
		await _secs(1.5)
		_ok(String((r.it.ap as AnimationPlayer).current_animation) != "idle" or clip == "idle", "%s: walks on in %s (rest %.2f, held by life77 %s %s, x %.2f, near %s)" % [nm, r.it.ap.current_animation, r.rest, W._reacting(r), (r.n as Node).get_meta("c77", {}).get("kind", ""), r.p.x, r.near])

## the broom's head on the floor, both hands on the shaft, and he stands still
func _held(r: Dictionary, nm: String) -> void:
	var g = (r.n as Node3D).get_meta("g652m"); var br: Node3D = (r.p.piv as Node3D).get_child(0)
	_watch(g)
	var z := (r.n as Node3D).position
	await _secs(0.4)
	var y := br.global_position.y - (r.root as Node3D).global_position.y
	_ok(y > -0.05 and y < 0.2, "%s: the brush is on the floor (%.2f m over it)" % [nm, y])
	_ok((r.n as Node3D).position.distance_to(z) < 0.02, "%s: stands still" % nm)
	for i in 2:
		var h: Vector3 = seen[g.get_instance_id()].get(["Left", "Right"][i], Vector3.INF)
		var d: float = h.distance_to((g.marks[i] as Node3D).global_position)
		_ok(d < 0.25, "%s: %s hand is %.2f m from the shaft" % [nm, ["left", "right"][i], d])

func _back(r: Dictionary, nm: String) -> void:
	_ok(r.h == "" and r.w <= 0.0 and r.sat == "", "%s: ended" % nm)
	if r.k != "sweep": _ok(absf(angle_difference((r.n as Node3D).rotation.y, r.yaw0)) < 0.25, "%s: faces as before (%.2f rad off)" % [nm, angle_difference((r.n as Node3D).rotation.y, r.yaw0)])
	_ok((r.m as Node3D).position.length() < 0.02, "%s: stands where he stood" % nm)
	_ok(float(r.held) == 0.0, "%s: the clip is let go" % nm)

func _cut(r: Dictionary, h: String) -> void:
	var nm := "%s %s %s cut short" % [r.k, r.it.sp, h]
	if not await _wait_free(r): _ok(false, "%s: free to start" % nm); return
	W.start(r, h); r.dur = 30.0
	await _secs(3.5)
	W.extra_bots = [(r.n as Node3D).global_position + Vector3(10, 0, 0)]
	await _secs(1.3 if h != "sit" else 2.6)      # (a slow frame counts for 0.05 s at most)
	_ok(r.w <= 0.01 and r.sat == "", "%s: hands down and up on his feet (w %.2f, %s)" % [nm, r.w, r.sat])
	_ok(not W.can(r, Game.player.global_position), "%s: nothing new starts near a bot" % nm)
	W.extra_bots = []
	await _secs(1.5)
	_back(r, nm)

func _end() -> void:
	print("[w652-test] %s (%d of %d checks failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails, checks])
	get_tree().quit(0 if fails == 0 else 1)
