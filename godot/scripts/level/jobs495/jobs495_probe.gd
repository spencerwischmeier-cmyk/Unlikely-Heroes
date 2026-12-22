extends Node
## jobs495 probe (`--jobs495-probe=<mode>[,<mode>..]`, `--jobs495-out=<file>`): plays the side jobs with real input, the way players of
## different skill would, and prints what each run gives back. Run with --no-title --no-cutscenes --no-capture --save=<scratch>.
##   sprint    three runs (steady: never dashes; keen: dashes every 0.9 s; ace: every 0.6 s) from the pad; add --story-from=plaza with
##             bots ON to meet it the way a first-time player does (the plaza fight still to come)
##   courier   the hooks and the cableway with a 0.35 s / 0.15 s / 0 s reaction
##   stamps    runs from stamp to stamp and air-slams each (steady 0.5 s pause before each jump; ace none)
##   cams      stands 12 m from each camera and logs what it does, then smashes it
##   cards     the widest job card lines, measured in the card's font
##   pass      runs across the sprint pad without stopping
##   late      (bots ON, --story-from=plaza) mid-sprint in the plaza with gates missed: is the run called off, when does the fight start
##   lose      the courier wins, at normal and at rematch pace: the card
##   map       the Sorting Works floor: walks and sight lines between the stamps
##   shots     (xvfb) stills of the cards, pointer, finish ring and a watching camera to --jobs495-shots=<dir>
var J: Node
var rows: Array = []
var out := ""
var modes: Array = []
var t := 0.0
var lines := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs495-probe="): modes = Array(a.substr(16).split(","))
		if a.begins_with("--jobs495-out="): out = a.substr(14)
	process_physics_priority = -55
	if not modes.is_empty(): _run.call_deferred()     # (jobs496's probe uses this one as its player)

func _physics_process(dt: float) -> void: t += dt

func _row(s: String) -> void:
	rows.append(s); print("[jobs495-probe] ", s)

func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "jump", "hook", "dash", "melee", "move_left", "move_right", "move_back"]: Input.action_release(a)

func _pp() -> Vector3: return Game.player.global_position

func _face(to: Vector3) -> float:
	var d := Vector2(to.x - _pp().x, to.z - _pp().z)
	if d.length() > 0.3: Game.cam.yaw = atan2(d.x, d.y)
	return d.length()

func _run() -> void:
	await _wait(3.0)
	while J == null or J.get("root") == null or (J.get("plates") as Array).is_empty():
		J = Game.main.get_node_or_null("SideJobs")
		await get_tree().physics_frame
	await _wait(2.0)
	for m in modes:
		match m:
			"pass": await _pass()
			"late": await _late()
			"lose": await _lose()
			"shots": await _shots()
			"sprint": for sk in [["steady", 0.35, 0.0], ["keen", 0.25, 0.9], ["ace", 0.0, 0.6]]: await _sprint(sk)
			"courier": for sk in [["steady", 0.35], ["keen", 0.15], ["ace", 0.0]]: await _courier(sk)
			"stamps": for sk in [["steady", 0.5], ["keen", 0.2], ["ace", 0.0]]: await _stamps(sk)
			"cams": await _cams()
			"map": await _map()
			"cards": _cards()
	_row("done")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _story() -> String:
	var st: Node = Game.story
	return "%s%s" % [st.current_id() if st.index >= 0 and st.index < st.zones.size() else "-", " FIGHT" if st.active else ""]

func _go(id: String, yaw: float) -> bool:
	J.result = {}
	J._tp(J.lay[id].pad + Vector3(0, 0, 0), yaw)
	J.pads[id].armed = true
	var e := t + 8.0
	while t < e:
		if J.run.get("phase", "") == "go": return true
		await get_tree().physics_frame
	_row("%s never started (story %s, input locked %s)" % [id, _story(), Game.input_locked])
	return false

var seen_status := {}
func _watch(t0: float) -> void:
	if J.run.is_empty(): return
	var s := String(J.J495.status(J, J._status_line())) if "J495" in J else String(J._status_line())
	var k := int(t - t0)
	if not seen_status.has(k): seen_status[k] = s

func _end(id: String, who: String, t0: float) -> void:
	var c: Dictionary = J.result
	_row("%s %s: %.2f s | card: %s | %s | gate %s | at %s | story %s" % [id, who, t - t0, c.get("title", "-"), c.get("sub", "-"), last_next, _pp().snapped(Vector3.ONE * 0.1), _story()])
	_row("   status by second: " + " / ".join(seen_status.values()))
	seen_status = {}
	_rel()
	await _wait(0.3)
	if c.get("sub", "") != J.result.get("sub", ""): _row("   card after: %s | %s" % [J.result.get("title", "-"), J.result.get("sub", "-")])
	var tf := t
	while t - tf < 5.5 and not Game.story.active: await get_tree().physics_frame
	if Game.story.active: _row("   story fight began %.1f s after the finish" % (t - tf + 0.3))
	await _wait(maxf(5.5 - (t - tf), 0.0))
	_row("   5.5 s later: story %s, card %s" % [_story(), J.result.get("title", "-") if float(J.result.get("t", 0)) > 0.0 else "gone"])

var last_next := 0
func _sprint(sk: Array) -> void:
	if not await _go("sprint", J.lay.sprint.yaw): return
	var t0 := t
	await _wait(sk[1])
	Input.action_press("move_forward")
	var aim := [Vector3(-5.1, 0, 98.6), Vector3(-4.6, 0, 96.2), Vector3(0, 0, 96.2), Vector3(0, 0, 90)]
	var i := 0
	var dash := 0.0
	while not J.run.is_empty() and t - t0 < 25.0:
		last_next = J.run.get("next", 0)
		_watch(t0)
		if i < aim.size() and not Game.player.get("riding"):
			if _face(aim[i]) < 0.9: i += 1
		if sk[2] > 0.0 and Game.player.get("riding"):
			dash -= 1.0 / 60.0
			if dash <= 0.0: dash = sk[2]; Input.action_press("dash")
			else: Input.action_release("dash")
		await get_tree().physics_frame
	await _end("sprint", sk[0], t0)

func _courier(sk: Array) -> void:
	if not await _go("courier", J.lay.courier.yaw): return
	J._tp(Vector3(-50.6, 8.8, -40.0), J.lay.courier.yaw)
	var t0 := t
	var steps := [[0.0, "move_forward", true], [0.05, "hook", true], [0.1, "hook", false], [0.45, "hook", true], [0.5, "hook", false], [11.0, "move_forward", false]]
	var i := 0
	while not J.run.is_empty() and t - t0 < 25.0:
		_watch(t0)
		while i < steps.size() and t - t0 >= float(steps[i][0]) + float(sk[1]) * (1.0 if i < 3 else 2.0):
			if steps[i][1] == "hook" and steps[i][2] and Game.player.get("hook_target") == null: break
			if steps[i][2]: Input.action_press(steps[i][1])
			else: Input.action_release(steps[i][1])
			i += 1
		await get_tree().physics_frame
	await _end("courier", sk[0], t0)

func _stamps(sk: Array) -> void:
	J.result = {}
	var first: Vector3 = J.plates[0].pos
	J._tp(first + Vector3(0, 0, 1.0), PI)
	await _wait(0.5)
	var t0 := t
	var began := -1.0
	for n in 12:
		var best = null; var bd := INF
		for pl in J.plates:
			if pl.lit: continue
			var d: float = _pp().distance_to(pl.pos)
			if d < bd: bd = d; best = pl
		if best == null: break
		Input.action_press("move_forward")
		var tw := t
		var way := _path(_pp(), best.pos)
		while _pp().distance_to(best.pos) > 0.7 and t - tw < 9.0:
			_watch(t0)
			while way.size() > 1 and Vector2(way[0].x - _pp().x, way[0].z - _pp().z).length() < 0.8: way.pop_front()
			_face(way[0] if not way.is_empty() else best.pos)
			await get_tree().physics_frame
		Input.action_release("move_forward")
		if t - tw >= 9.0: _row("   stamp at %s: stuck %.1f m short" % [best.pos.snapped(Vector3.ONE * 0.1), _pp().distance_to(best.pos)])
		await _wait(0.12 + float(sk[1]))
		Input.action_press("jump"); await _wait(0.3); Input.action_release("jump"); await _wait(0.06)
		Input.action_press("jump"); await _wait(0.14); Input.action_release("jump"); await _wait(0.25)
		Input.action_press("melee"); await get_tree().physics_frame; await get_tree().physics_frame; Input.action_release("melee")
		var tl := t
		while not Game.player.get("grounded") and t - tl < 2.0: await get_tree().physics_frame
		if began < 0.0 and not J.run.is_empty(): began = t
		await _wait(0.1)
		_watch(t0)
		if began >= 0.0 and J.run.is_empty(): break
	await _end("stamps", "%s (clock from the first slam: %.2f s)" % [sk[0], t - began - 0.1], t0)
	if not J.run.is_empty(): J._abort("")

func _cams() -> void:
	for c in J.cams:
		var from := Vector3.INF
		for k in 12:
			var a := TAU * k / 12.0
			var p: Vector3 = c.global_position + Vector3(sin(a), 0, cos(a)) * 9.0
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 14, 0)); q.collision_mask = 1
			var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
			if not h: continue
			var q2 := PhysicsRayQueryParameters3D.create((h.position as Vector3) + Vector3(0, 1.4, 0), c.center()); q2.collision_mask = 1
			if Game.main.get_world_3d().direct_space_state.intersect_ray(q2).is_empty(): from = h.position; break
		if from == Vector3.INF: _row("cam %d: no spot 9 m out sees it" % c.index); continue
		J._tp(from, 0.0)
		_face(c.global_position)
		await _wait(0.8)
		var worst := 0.0; var best := 180.0
		var e := t + 3.0
		while t < e:
			var f: Vector3 = c.head_n.global_transform.basis.z; f.y = 0
			var to: Vector3 = _pp() - c.global_position; to.y = 0
			var ang := rad_to_deg(f.angle_to(to)); worst = maxf(worst, ang); best = minf(best, ang)
			await get_tree().physics_frame
		J.result = {}
		c.damage(3.0, c.center(), Vector3.FORWARD)
		await _wait(0.5)
		_row("cam %d at %s from %s: head to Vesk %.0f..%.0f deg over 3 s; smashed -> card %s" % [c.index, c.global_position.snapped(Vector3.ONE * 0.1), from.snapped(Vector3.ONE * 0.1), best, worst, J.result.get("title", "-")])
	await _wait(0.5)

# ---------------------------------------------------------------- the Sorting Works floor: walking routes and sight lines
const CELL := 0.5
var _free := {}
func _cell_free(c: Vector2i) -> bool:
	if _free.has(c): return _free[c]
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := CylinderShape3D.new(); sh.radius = 0.45; sh.height = 1.2; q.shape = sh; q.collision_mask = 1
	q.transform.origin = Vector3(c.x * CELL, 1.0, c.y * CELL); q.exclude = [Game.player.get_rid()]
	var ok := Game.main.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
	_free[c] = ok
	return ok

func _path(a: Vector3, b: Vector3) -> Array:
	var s := Vector2i(roundi(a.x / CELL), roundi(a.z / CELL)); var e := Vector2i(roundi(b.x / CELL), roundi(b.z / CELL))
	var ag := AStarGrid2D.new(); ag.region = Rect2i(-104, 176, 90, 56); ag.cell_size = Vector2(CELL, CELL)
	ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; ag.update()
	for x in range(ag.region.position.x, ag.region.end.x):
		for z in range(ag.region.position.y, ag.region.end.y):
			var c := Vector2i(x, z)
			if c != s and c != e and not _cell_free(c): ag.set_point_solid(c)
	if not ag.region.has_point(s) or not ag.region.has_point(e): return [b]
	var o := []
	for c in ag.get_id_path(s, e): o.append(Vector3(c.x * CELL, 0, c.y * CELL))
	return o

func _len(w: Array) -> float:
	var l := 0.0
	for i in w.size() - 1: l += (w[i + 1] as Vector3).distance_to(w[i])
	return l

func _map() -> void:
	var ps: Array = J.plates.map(func(p): return p.pos)
	var ss := Game.main.get_world_3d().direct_space_state
	for i in ps.size():
		var o := []
		for k in ps.size():
			if k == i: continue
			var w := _path(ps[i], ps[k])
			var see := []
			for h in [0.4, 3.0]:   # the plate itself, the arrow over it, from a head (1.7 m) standing on stamp i
				var q := PhysicsRayQueryParameters3D.create(ps[i] + Vector3(0, 1.7, 0), ps[k] + Vector3(0, h, 0)); q.exclude = [Game.player.get_rid()]; q.collision_mask = 1
				var r := ss.intersect_ray(q)
				see.append("clear" if r.is_empty() else String((r.collider as Node).name) + str((r.position as Vector3).snapped(Vector3.ONE * 0.1)))
			o.append("%d: %.0f m walk (%.0f straight) plate %s arrow %s" % [k, _len(w), (ps[i] as Vector3).distance_to(ps[k]), see[0], see[1]])
		_row("stamp %d %s -> %s" % [i, (ps[i] as Vector3).snapped(Vector3.ONE * 0.1), " | ".join(o)])
	for z in range(178, 230):
		var line := ""
		for x in range(-102, -18):
			var ch := "." if _cell_free(Vector2i(x, z)) else "#"
			for i in ps.size(): if Vector2(ps[i].x - x * CELL, ps[i].z - z * CELL).length() < 0.36: ch = str(i)
			line += ch
		_row("%5.1f %s" % [z * CELL, line])

## walk straight across the sprint pad at a run, the way a player on the way to the ramp does
func _pass() -> void:
	J.result = {}
	J.pads.sprint.armed = true
	var pad: Vector3 = J.lay.sprint.pad
	J._tp(pad + Vector3(6, 0, 0), -PI / 2)
	await _wait(0.4)
	Input.action_press("move_forward")
	var began := false
	var e := t + 2.5
	while t < e:
		_face(pad + Vector3(-8, 0, -6) if began else pad)
		if not J.run.is_empty(): began = true
		await get_tree().physics_frame
	_rel()
	_row("pass: walked across the sprint pad: countdown %s, card: %s | %s" % ["started" if began else "never started", J.result.get("title", "none"), J.result.get("sub", "")])
	await _wait(1.0)

func _late() -> void:
	if not await _go("sprint", J.lay.sprint.yaw): return
	await _wait(1.0)
	J.run.next = 4      # gate 5 missed: he runs on into the plaza
	J._tp(Vector3(0, 0.1, 40), PI)
	var t0 := t
	var f := -1.0; var e := -1.0; var why := ""
	while t - t0 < 25.0 and (f < 0.0 or e < 0.0):
		if f < 0.0 and Game.story.active: f = t - t0
		if e < 0.0 and J.run.is_empty(): e = t - t0; why = "%s | %s" % [J.result.get("title", "-"), J.result.get("sub", "-")]
		await get_tree().physics_frame
	_row("late: in the plaza with gate 5 missed: run ended %.1f s later (%s), plaza fight began at %.1f s" % [e, why, f])

func _lose() -> void:
	for gold in [false, true]:
		J._set_record("courier", { done = true, gold = gold, best = 4.8 if gold else 6.0 })
		if not await _go("courier", J.lay.courier.yaw): return
		var t0 := t
		var tail := ""
		while not J.run.is_empty() and t - t0 < 15.0:
			if J.run.has("drone_in"): tail = J.J495.status(J, J._status_line())
			await get_tree().physics_frame
		await _wait(0.2)
		_row("lose (gold %s): ended %.1f s, line after the landing '%s', card: %s | %s" % [gold, t - t0 - 0.2, tail, J.result.get("title", "-"), J.result.get("sub", "-")])
		J._tp((J.lay.courier.pad as Vector3) + Vector3(-4, 0, 0), 0.0)
		await _wait(1.0)

func _snap(name: String) -> void:
	var dir := "/tmp"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--jobs495-shots="): dir = a.substr(16)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, name], 0.9)
	_row("shot " + name)

func _shots() -> void:
	# prize line on the countdown, a split mid-sprint, a clear short of gold
	J._set_record("sprint", {})
	J._tp(J.lay.sprint.pad, J.lay.sprint.yaw); J.pads.sprint.armed = true
	await _wait(1.0); await _snap("1_prize")
	J._set_record("sprint", { done = true, gold = false, best = 6.4, splits = [1.4, 3.4, 4.1, 4.9, 5.6, 6.4] })
	while J.run.get("phase", "") != "go" and not J.run.is_empty(): await get_tree().physics_frame
	J._tp(J.lay.sprint.rings[0].pos - Vector3(0, 0.9, 0), PI)
	await _wait(0.4); await _snap("2_split")
	J.run.t = 6.4; J._finish_time("sprint", 6.4)
	await _wait(0.5); await _snap("3_off_gold")
	# courier: lead line + finish ring
	J._set_record("courier", {})
	if await _go("courier", J.lay.courier.yaw):
		await _wait(1.5)
		J._tp(Vector3(-9, 6.7, -45.5), atan2(10.0, -5.0))
		await _wait(0.3); await _snap("4_courier_finish")
		J._abort("")
	# stamps: only the hidden one left
	for i in [0, 1, 2, 4]: J.plates[i].lit = true; J.plates[i].arrow.visible = false
	J.run = { id = "stamps", phase = "go", t = 18.0, lit = 4 }
	J._tp(J.plates[4].pos, 0.0)
	await _wait(1.6); await _snap("5_stamp_pointer")
	J.run.t = 27.5
	await _wait(0.2); await _snap("6_stamp_late")
	J._abort("")
	await _wait(0.3); await _snap("6b_card_gone")
	var c: Node3D = J.cams[5]
	J._tp(c.global_position + Vector3(2.0, -2.9, 6.0), atan2(-2.0, -6.0))
	await _wait(1.5); await _snap("7_cam_watch")

func _cards() -> void:
	var f: Font = J.body
	for x in ["100 SPROCKETS   GOLD: WASHER", "BEST 0:06.40   GOLD: WASHER", "BEAT YOUR BEST: 0:04.56", "REMATCH: DRONE AT GOLD PACE",
			"DRONE LEADS BY 11 M   LANDS IN 3.0 S", "THE DRONE LANDED FIRST", "GATES 1/6     PAR 0:07.50   GOLD 0:05.50", "STAMPS 1/5     HORN AT 0:30.00   GOLD 0:15.00"]:
		_row("%4.0f px  %s" % [f.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, x])
	for x in ["Beat the drone by 1.2 s  -  0.8 S OFF GOLD AND ITS WASHER", "IT FLIES AT GOLD PACE  -  BACK ON THE PAD"]:
		_row("%4.0f px  %s (result card, 430)" % [f.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, x])
