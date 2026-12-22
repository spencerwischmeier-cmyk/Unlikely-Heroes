extends Node
## roam496 probe, on a finished save (roam495_probe.gd `--roam495-make` writes one; use a copy, a run changes it):
##   `--auto-continue --no-cutscenes --no-capture --save=X --roam496-probe[=out]`  (`--roam496-only=docks,mast`: those runs)
##      COUNTS  what LEVEL PROGRESS' area rows, the objective and the HUD's washer count say is left, at 12 random part-found states
##      PAD     each pad and gate: floor under it, nothing solid in it, the area it is in, distance to the nearest rail start
##      RUN     each run twice with real input along ping273's walk graph (the second must show the gap to the first): time, record, card
##      AGAIN   everything found: the objective in each area, a Ping's trail, the CITY RUNS row, text widths
##   `... --roam496-talk[=out]`  every line, card and objective heard at a round of spots over the whole level, with its text
##   `... --roam496-shots=<prefix>` (xvfb): a pad, a run, the result card, the page
const R := preload("res://scripts/level/roam496/roam496.gd")
const R495 := preload("res://scripts/level/roam495/roam495.gd")
const P := preload("res://scripts/level/ping273/ping273.gd")
var out := ""
var mode := ""
var shots := ""
var only: Array = []
var rows: Array = []
var fails := 0
var t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		for m in ["probe", "talk", "shots"]:
			if a.begins_with("--roam496-" + m):
				mode = m
				if a.contains("="): out = a.get_slice("=", 1)
		if a.begins_with("--roam496-only="): only = Array(a.get_slice("=", 1).split(","))
	process_physics_priority = -55
	_run.call_deferred()

func _physics_process(dt: float) -> void: t += dt

func _row(s: String) -> void:
	rows.append(s); print("[roam496-probe] ", s)

func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	_row("%s %s" % ["PASS" if ok else "FAIL", s])

func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _pp() -> Vector3: return Game.player.global_position

func _go(p: Vector3) -> void:
	Game.player.global_position = p + Vector3(0, 0.1, 0); Game.player.velocity = Vector3.ZERO

## the driver's hands, apart so roam498's probe can put them on the touch screen
func _steer(to: Vector3) -> void:
	Game.cam.yaw = atan2(to.x - _pp().x, to.z - _pp().z)
	Input.action_press("move_forward")

func _jump(down: bool) -> void:
	if down: Input.action_press("jump")
	else: Input.action_release("jump")

func _board(at: Vector3) -> void: _go(at)

func _rel() -> void:
	for a in ["move_forward", "jump", "dash"]: Input.action_release(a)

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _check(false, "the pads never came"); _end(); return
	if mode == "talk": await _talk(); _end(); return
	if mode == "shots": shots = out; out = ""; await _shots(); get_tree().quit(); return
	P.inst.bake_now()
	_counts()
	for r in R.RUNS:
		if only.is_empty() or r.id in only: await _course(r)
	await _again()
	_end()

func _end() -> void:
	_row("%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

# ---------------------------------------------------------------- counts
func _counts() -> void:
	var keep: Dictionary = Game.data.duplicate(true)
	var rng := RandomNumberGenerator.new(); rng.seed = 496
	var menus: Node = Game.main.get_node("Menus")
	var bad := 0
	for k in 12:
		for key in Game.data.keys():
			if keep.has(key): Game.data[key] = keep[key].duplicate(true) if keep[key] is Dictionary or keep[key] is Array else keep[key]
		for key in Game.data.keys(): if not keep.has(key): Game.data.erase(key)
		var share := rng.randf()
		for it in R495.all():
			if rng.randf() > share: continue
			match it.kind:
				"job": Game.main.get_node("SideJobs")._set_record(it.id, { done = true, gold = true }); Game.data.collected["%s:washer:job_%s" % [Game.data.level, it.id]] = true
				"find": Game.data.collected[it.key] = true
				_: Game.data.collected["%s:%s:%s" % [Game.data.level, it.kind, it.id]] = true
		var left := R495.left()
		var p39: Array = preload("res://scripts/systems/progress39.gd").rows(menus.progress_ctx())
		var w := 0; var f := 0
		for r in p39:
			if r.kind == "pickups" and r.icon == "washer": w = r.total - r.have
			if r.kind == "finds": f = r.total - r.have
		var lw := left.filter(func(it): return it.kind in ["washer", "job"]).size(); var lf := left.filter(func(it): return it.kind == "find").size()
		var rowsum := 0
		for r in R495.rows(): if r.kind == "area": rowsum += r.total - r.have
		if lw != w or lf != f or rowsum != left.size(): bad += 1; _row("  state %d: list %d washers+jobs / %d finds, page %d / %d, area rows %d of %d" % [k, lw, lf, w, f, rowsum, left.size()])
	for key in Game.data.keys():
		if keep.has(key): Game.data[key] = keep[key]
		else: Game.data.erase(key)
	_check(bad == 0, "COUNTS the list, the area rows and the page's washer and find totals agree at 12 part-found states (%d off)" % bad)

# ---------------------------------------------------------------- the courses
func _solid(p: Vector3, r: float) -> Array:
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = r
	q.shape = s; q.transform.origin = p; q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
	return Game.level.get_world_3d().direct_space_state.intersect_shape(q, 4).map(func(h): return h.collider.name)

## clear, level floor spots near a pad that stands in something, nearest first
func _free_spots(at: Vector3) -> Array:
	var ok: Array = []
	for x in range(-7, 8):
		for z in range(-7, 8):
			var p := at + Vector3(x, 0, z)
			var ys: Array = []
			for o in [Vector3.ZERO, Vector3(1.4, 0, 0), Vector3(-1.4, 0, 0), Vector3(0, 0, 1.4), Vector3(0, 0, -1.4)]: ys.append(R.inst.J._floor_at(p + o, 1.0))
			if ys.max() - ys.min() < 0.06 and absf(ys[0] - at.y) < 0.3 and _solid(p + Vector3(0, 1.75, 0), 1.6).is_empty(): ok.append(p)
	ok.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at))
	return ok.slice(0, 6)

func _course(r: Dictionary) -> void:
	var at: Vector3 = (R.inst.pads[r.id].node as Node3D).global_position
	var near_rail := INF
	for e in Game.level.rails:
		for i in [0, (e.curve as Curve3D).point_count - 1]: near_rail = minf(near_rail, (e.curve as Curve3D).get_point_position(i).distance_to(at))
	var hit := _solid(at + Vector3(0, 1.5, 0), 1.2)
	_check(absf(at.y - r.pad.y) < 0.3 and hit.is_empty() and near_rail > 3.0, "PAD %s at %s, clear %s, rail end %.1f m off, area %s" % [r.id, at.snapped(Vector3.ONE * 0.01), hit, near_rail, R495.area_name(R495._area_of(at))])
	if not hit.is_empty(): _row("  free floor near it: %s" % [_free_spots(at)])
	_check(R495._area_of(at) == r.area, "PAD %s is in its area" % r.id)
	var c := R.course(r)
	for i in c.size():
		var h := _solid(c[i].pos, 0.5)
		if not h.is_empty(): _check(false, "GATE %s %d at %s is inside %s" % [r.id, i, c[i].pos, h])
	_row("  %s: %d gates" % [r.id, c.size()])
	for k in 2:
		var before := float(R.record(r.id).get("best", 0.0))
		await _drive(r, c, k)
		await _wait(0.2)
		var cd: Dictionary = R.inst.card
		var best := float(R.record(r.id).get("best", 0.0))
		_check(best > 0.0 and not String(cd.get("title", "TRY")).begins_with("TRY"), "RUN %s %d: best %.2f -> %.2f | card %s | %s | at %s" % [r.id, k + 1, before, best, cd.get("title", "-"), cd.get("sub", "-"), _pp().snapped(Vector3.ONE * 0.1)])
		await _wait(1.0)

## the points to run through: the walk graph's way from gate to gate; `hop`: a jump is needed to get there
func _way(from: Vector3, to: Vector3) -> Array:
	var a: int = P.inst.node_near(from, 4, 3.0, 3.0); var b: int = P.inst.node_near(to, 3, 3.0, 3.0)
	var w: Array = []
	var last := from
	for n in P.inst._route(a, b, true):
		var p: Vector3 = P.inst._pos(n)
		var d := Vector2(p.x - last.x, p.z - last.z).length()
		w.append({ p = p, hop = d > 2.2 or p.y - last.y > 0.75, from = last }); last = p
	return w

func _drive(r: Dictionary, c: Array, k: int) -> void:
	_rel()
	var at: Vector3 = (R.inst.pads[r.id].node as Node3D).global_position
	_go(at + Vector3(4, 1, 0)); R.inst.pads[r.id].armed = true
	await get_tree().physics_frame
	await _board(at)
	var e := t + 8.0
	while R.inst.run.get("phase", "") != "go" and t < e: await get_tree().physics_frame
	if R.inst.run.is_empty(): _row("  %s never started" % r.id); return
	await _wait(0.3 if k == 0 else 0.0)
	var way: Array = []; var i := 0; var g := -1
	var jt := -1.0; var trace := 0.0; var stuck := 0.0; var lastp := _pp()
	while not R.inst.run.is_empty():
		var nx: int = R.inst.run.next
		if r.has("rail") and nx < r.rail[1].size():
			# onto the cable: run at its start, then ride
			if not Game.player.get("riding"): _steer(r.rail[0])
			await get_tree().physics_frame; continue
		if nx != g:
			g = nx; i = 0
			way = _way(_pp(), c[nx].pos - Vector3(0, R.GATE_UP, 0))
			if OS.get_cmdline_user_args().has("--roam496-trace"): _row("    way %d: %s" % [nx, way.map(func(w): return ("~" if w.hop else "") + str(w.p.snapped(Vector3.ONE * 0.1)))])
		while i < way.size() - 1 and Vector2(way[i].p.x - _pp().x, way[i].p.z - _pp().z).length() < (1.4 if not way[i + 1].hop else 0.8): i += 1
		var to: Vector3 = way[i].p if i < way.size() else c[nx].pos
		if i >= way.size() - 1 and Vector2(to.x - _pp().x, to.z - _pp().z).length() < 0.6: to = c[nx].pos
		_steer(to)
		# a hop: jump, press again at the top, hold to glide
		if jt < 0.0 and i < way.size() and way[i].hop and Game.player.get("grounded"): jt = 0.0
		if _pp().distance_to(lastp) < 0.02: stuck += 1.0 / 60.0
		else: stuck = 0.0
		lastp = _pp()
		if stuck > 0.3 and jt < 0.0: jt = 0.0; stuck = 0.0
		if jt >= 0.0:
			jt += 1.0 / Engine.physics_ticks_per_second
			_jump(jt < 0.25 or jt > 0.42)
			if jt > 0.6 and Game.player.get("grounded"): jt = -1.0; _jump(false)
		if t > trace: trace = t + 1.0; _row("    t %.1f gate %d at %s to %s" % [R.inst.run.t, nx, _pp().snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1)]) if OS.get_cmdline_user_args().has("--roam496-trace") else null
		if R.inst.run.get("t", 0.0) > 60.0 and R.inst.run.phase == "go": _row("  gave up at %s, gate %d" % [_pp().snapped(Vector3.ONE * 0.1), nx]); R.inst._off("PROBE GAVE UP"); break
		await get_tree().physics_frame
	_rel()

# ---------------------------------------------------------------- everything found
func _again() -> void:
	for it in R495.left():
		match it.kind:
			"job": Game.main.get_node("SideJobs")._set_record(it.id, { done = true, gold = true, best = 4.84 } if it.id != "cams" else { done = true, gold = true })
			"find": Game.data.collected[it.key] = true
			_: Game.collect(it.kind, it.id)
	Game.main.get_node("Collectibles").refresh()
	_go(R.def("plaza").pad + Vector3(5, 0.5, 0))
	await _wait(8.0)
	_check(Game.data.collected.get(R495.DONE_KEY, false), "AGAIN everything found: '%s'" % Game.hud.obj_text)
	var f: Font = Game.hud.body
	for i in 7:
		var o := R.objective(i, R495.area_name(i))
		var w := f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x; var w2 := f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_check(o != "" and w <= 540.0 and w2 <= 400.0, "AGAIN %-14s '%s' (%d/540, %d/400)" % [R495.area_name(i), o, w, w2])
	_go(R.def("docks").pad + Vector3(0, 0.5, 4)); await _wait(10.0)
	_check(String(Game.hud.obj_text).begins_with("Cargo Docks: beat") or String(Game.hud.obj_text).begins_with("Cargo Docks: try") and not only.is_empty(), "AGAIN the objective at the docks: '%s'" % Game.hud.obj_text)
	var dp: Node = Game.main.get_node("DodgerPing")
	_go(Vector3(98, 6.2, -38)); await _wait(3.0)
	dp.charge = dp.MAX; dp.try_ping(); await _wait(2.0)
	var ms := Time.get_ticks_msec()
	while not (dp.pend as Dictionary).is_empty() and Time.get_ticks_msec() - ms < 20000: await get_tree().physics_frame
	_check(dp.trail.filter(func(m): return m.visible).size() > 0, "AGAIN a Ping on Pier C lays a trail (%d dots) to %s" % [dp.trail.filter(func(m): return m.visible).size(), R495.ping_target(_pp())])
	for r in R.rows():
		var w := f.get_string_size(r.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		_check(w <= 1180.0 - 160.0 - 108.0 - 230.0 - 20.0, "PAGE %s %s | %s (%d px)" % [r.title, r.count, r.desc, w])
	Game.save()
	var disk = preload("res://scripts/level/save207/save207.gd").read(Game.SAVE_PATH)
	_check(disk is Dictionary and (disk.get(R.KEY, {}) as Dictionary).size() == (Game.data.get(R.KEY, {}) as Dictionary).size(), "SAVE %s" % [disk.get(R.KEY, {})])

# ---------------------------------------------------------------- who says what
func _talk() -> void:
	var where := [""]
	Snd.line_started.connect(func(id, sp, tx): _row("LINE\t%.0f\t%s\t%s\t%s\t%s" % [t, where[0], id, sp, tx]))
	Game.objective_set.connect(func(id, tx): _row("OBJ\t%.0f\t%s\t%s\t-\t%s" % [t, where[0], id, tx]))
	Game.zone_entered.connect(func(id): _check(false, "zone %s started again" % id))
	Game.checkpoint_reached.connect(func(p): _row("CP\t%.0f\t%s\t%s" % [t, where[0], p]))
	var spots: Array = []
	for c in Game.level.checkpoints: spots.append(["checkpoint", c.pos])
	for z in Game.story.zones: if z.get("rect") is Rect2: spots.append(["zone " + String(z.id), _zone_spot(z)])
	for n in preload("res://scripts/systems/landmark_banter.gd").SPOTS: spots.append(["landmark " + n, preload("res://scripts/systems/landmark_banter.gd").SPOTS[n][0]])
	for it in R495.all(): spots.append([it.key, it.pos])
	for n in Game.level.islands:
		var rc: Rect2 = Game.level.islands[n]
		spots.append(["island " + String(n), Vector3(rc.get_center().x, float(Game.level.heights.get(n, 0.0)), rc.get_center().y)])
	var cards := {}
	var part := 0; var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam496-part="): part = int(a.get_slice("=", 1).get_slice("/", 0)); parts = int(a.get_slice("/", 1))
	var n_ := 0
	for i in spots.size():
		if i % parts != part: continue
		n_ += 1
		where[0] = spots[i][0]
		_go((spots[i][1] as Vector3) + Vector3(0.6, 0.6, 0.6))
		var e := t + 7.0
		while t < e or Snd.talking() and t < e + 12.0:
			await get_tree().physics_frame
			for c in Game.hud.get("toasts") if Game.hud.get("toasts") is Array else []:
				var id: int = (c as Object).get_instance_id() if c is Object else hash(str(c))
				if not cards.has(id): cards[id] = true; _row("CARD\t%.0f\t%s\t-\t-\t%s" % [t, where[0], c.get("title") if c is Dictionary else c])
	_row("%d of %d spots visited" % [n_, spots.size()])
	# the holding pen's lever, and the citizens' tips with their things already found
	where[0] = "pen lever"
	var life: Node = Game.level.find_child("YardLife", true, false)
	_go(Vector3(40, 0.2, -108)); life.release_pen()
	var said: Array = []
	var cb := func(id, _s, _t): said.append(id)
	Snd.line_started.connect(cb); await _wait(9.0); Snd.line_started.disconnect(cb)
	_check(not said.has("yard_pen_1"), "TALK the pen's lever after the boss: Grudd stays off the PA (%s)" % [said])
	var a: String = R.tip_line("frog", "docks")
	var had: bool = Game.is_collected("washer", "w2")
	Game.data.collected["%s:washer:w2" % Game.data.level] = true
	_check(R.tip_line("frog", "docks") == "lib_frog_thanks_1" and (had or a == "lib_frog_tip_docks") and Snd.has_voice("lib_frog_thanks_1"), "TALK docks tip: %s, then with that washer found %s" % [a, R.tip_line("frog", "docks")])

func _zone_spot(z: Dictionary) -> Vector3:
	var h := preload("res://scripts/level/roam245/roam245_probe.gd").new()
	var p: Vector3 = h._floor_spot(z); h.free()
	return p

# ---------------------------------------------------------------- stills
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shots, n]); print("[roam496-probe] shot ", n)

func _shots() -> void:
	for id in ["docks", "yard", "plaza", "mast", "terrace"]:
		if not only.is_empty() and not id in only: continue   # `--roam496-only=page`: just the card and the page
		var r := R.def(id)
		var g: Vector3 = R.course(r)[0].pos
		var back := (r.pad as Vector3) - g; back.y = 0.0
		_go(r.pad + back.normalized() * 4.5); Game.cam.yaw = atan2(-back.x, -back.z); Game.cam.pitch = -0.1
		await _wait(1.6); await _shot(id + "_pad")
		if id in ["docks", "mast"]:
			R.inst.pads[id].armed = true; _go(r.pad); await _wait(3.4); await _shot(id + "_go"); R.inst._off("FELL OFF THE COURSE"); await _wait(0.4)
	Game.data[R.KEY] = { docks = { best = 21.4, splits = [] }, plaza = { best = 14.22, splits = [] } }
	R.inst.card = { title = "PIER DASH: NEW BEST!", sub = "0:21.40   1.12 S FASTER", col = R.GOLD, t = R.CARD_T }
	await _wait(0.5); await _shot("card")
	var menus: Node = Game.main.get_node("Menus")
	for it in R495.left(): if it.area != 1: Game.data.collected["find" if false else it.key] = true
	menus.open_pause(); await get_tree().create_timer(0.6, true).timeout
	menus._open_progress(); await get_tree().create_timer(0.4, true).timeout; await _shot("page")
	# the CITY RUNS row is the last of the area rows: part run, then with all five times (its longest text)
	for n in ["page_runs", "page_runs_all"]:
		if n == "page_runs_all":
			for r in R.RUNS: Game.data[R.KEY][r.id] = { best = 21.4, splits = [] }
			menus._open_progress(); await get_tree().create_timer(0.4, true).timeout
		menus.progress_scroll.scroll_vertical = 640
		await get_tree().create_timer(0.4, true).timeout; await _shot(n)
