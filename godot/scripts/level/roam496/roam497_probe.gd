extends Node
## roam497 probe: City Runs under stress. On a copy of a finished save (roam495's `--roam495-make`), with --auto-continue --no-cutscenes
## --no-capture --save=<copy> `--roam497-probe=<mode>[,<mode>..]`. Each mode prints PASS / FAIL rows and "[roam497-probe] ALL PASS".
##   quit    (WITHOUT --auto-continue) Quit to Title and Continue at the 3-2-1, mid-course, on the cable, and with the result card up:
##           nothing of the run is left, the save is whole, and the pad starts a fresh run. Lives through the reload.
##   fight   a story fight, a route skirmish, a roller and a hornet starting at the 3-2-1 and mid-run; the pad during the fight and after it;
##           whether anything in free roam starts a fight by itself on the skirmish routes; a fall, a knockout
##   near    how far each course is from the side jobs' pads and the checkpoints
##   fit     every string the cards can show, drawn by the real code: crossings, overruns, the clock's wander, and what else is on the HUD
##           there. NORMAL, and LARGE when a11y497 is in the build. Run it once per --resolution. `--roam497-shots=<prefix>` (xvfb) takes stills
##   cost    ms per frame of roam496's own callbacks with pads idle and with a run going, in each of the five areas
const R := preload("res://scripts/level/roam496/roam496.gd")
const Jobs := preload("res://scripts/systems/side_jobs.gd")
var modes: Array = []
var shots := ""
var fails := 0
var t := 0.0
var cap: Array = []
var on := false
var _idx := 0
var _draw_us := 0
var _draws := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -55
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam497-probe="): modes = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--roam497-shots="): shots = a.get_slice("=", 1)
	if shots != "": get_viewport().disable_3d = true      # just the HUD: a still in a minute instead of ten
	_run.call_deferred()

func _physics_process(dt: float) -> void: t += dt

func _row(s: String) -> void: print("[roam497-probe] ", s)

func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	_row("%s %s" % ["PASS" if ok else "FAIL", s])

func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _until(f: Callable, s: float) -> bool:
	var e := t + s
	while t < e:
		if f.call(): return true
		await get_tree().physics_frame
	return f.call()

func _run() -> void:
	if not "quit" in modes:
		if not await _until(func(): return R.on(), 240.0): _check(false, "the pads never came"); get_tree().quit(); return
		await _wait(2.0)
	for m in modes: await call("_" + m)
	_row("%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit()

func _go(p: Vector3) -> void:
	Game.player.global_position = p + Vector3(0, 0.1, 0); Game.player.velocity = Vector3.ZERO

func _pad(id: String) -> Vector3: return (R.inst.pads[id].node as Node3D).global_position

## off the pad, then on it, standing: true once the countdown runs
func _step_on(id: String) -> bool:
	_go(_pad(id) + Vector3(2.9, 0.3, 0)); await _wait(0.5)
	_go(_pad(id))
	return await _until(func(): return not R.inst.run.is_empty(), 3.0)

func _gates_left() -> int:
	return R.inst.J.root.get_children().filter(func(n): return not n.is_queued_for_deletion() and n.get_child_count() == 1 and n.get_child(0) is MeshInstance3D and (n.get_child(0) as MeshInstance3D).mesh is TorusMesh and not n in R.inst.J.rings).size()

## through the next `n` gates by hand
func _take(n: int) -> void:
	for i in n:
		if R.inst.run.is_empty(): return
		_go(R.inst.gates[R.inst.run.next].pos - Vector3(0, 1.0, 0)); await _wait(0.15)

func _idle(tag: String) -> void:
	for i in 3: await get_tree().process_frame
	var I := R.inst
	_check(I.run.is_empty() and I.gates.is_empty() and _gates_left() == 0 and (I.card.get("t", 0.0) > 0.0 or not I.over.visible), "%s: no run, %d gates standing, card '%s | %s', overlay %s" % [tag, _gates_left(),
		I.card.get("title", ""), I.card.get("sub", ""), I.over.visible])

# ---------------------------------------------------------------- quit and Continue
func _menus() -> Node: return Game.main.get_node_or_null("Menus") if is_instance_valid(Game.main) else null

func _in() -> bool:
	if not await _until(func(): return _menus() != null and _menus().state == "title", 240.0): _check(false, "no title"); return false
	await _wait(1.0)
	_menus()._start(true)
	return await _until(func(): return R.on() and not Game.input_locked, 240.0)

func _quit() -> void:
	if not await _in(): _check(false, "the pads never came"); return
	for c in [["terrace", "count"], ["docks", "go"], ["mast", "cable"], ["plaza", "card"]]:
		var id: String = c[0]
		var up: bool = await _step_on(id)
		if c[1] != "count": await _until(func(): return R.inst.run.get("phase", "") == "go", 5.0)
		match c[1]:
			"count": await _wait(1.0)
			"go": await _take(3)
			"cable": _go(R.def(id).rail[0]); await _until(func(): return Game.player.get("riding") and int(R.inst.run.get("next", 0)) >= 1, 6.0)
			"card": await _take(9); await _wait(0.5)
		var had: Dictionary = R.inst.run.duplicate(); var card: String = R.inst.card.get("title", "")
		_check(up and (not had.is_empty() if c[1] != "card" else card != ""), "QUIT %s/%s: at the quit phase %s ring %s riding %s card '%s'" % [id, c[1], had.get("phase", "-"), had.get("next", "-"), Game.player.get("riding"), card])
		var best: Dictionary = Game.data.get(R.KEY, {}).duplicate(true)
		var old: Node = R.inst; var oid := old.get_instance_id()
		var m := _menus()
		m.open_pause(); await get_tree().create_timer(0.3, true).timeout
		m._quit_to_title()
		await _until(func(): return not is_instance_id_valid(oid) and _menus() != null and _menus().state == "title", 240.0)
		_check(not is_instance_id_valid(oid) and not R.running() and not R.on() , "QUIT %s/%s: on the title nothing runs, no pads" % [id, c[1]])
		var file = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
		_check(file is Dictionary and JSON.stringify(file.get(R.KEY, {})) == JSON.stringify(JSON.parse_string(JSON.stringify(best))), "QUIT %s/%s: the file has the best times as they were %s" % [id, c[1], best.keys()])
		if not await _in(): _check(false, "QUIT %s/%s: Continue never got to free roam" % [id, c[1]]); return
		await _wait(1.5)
		await _idle("QUIT %s/%s, after Continue" % [id, c[1]])
		_check(not Game.input_locked and Engine.time_scale == 1.0 and not Game.player.get("riding"), "QUIT %s/%s: Vesk is free (time scale %.1f)" % [id, c[1], Engine.time_scale])
		up = await _step_on(id)
		_check(up and R.inst.run.get("phase", "") == "count" and int(R.inst.run.next) == 0 and (R.inst.run.splits as Array).is_empty() and _gates_left() == R.course(R.def(id)).size(), "QUIT %s/%s: the pad starts a fresh run, %d gates" % [id, c[1], _gates_left()])
		await _until(func(): return R.inst.run.get("phase", "") == "go", 5.0)
		await _take(9)
		_check(String(R.inst.card.get("title", "TRY")).begins_with(R.def(id).name) and R.record(id).get("best", 0.0) > 0.0, "QUIT %s/%s: and finishes: %s | %s" % [id, c[1], R.inst.card.get("title", "-"), R.inst.card.get("sub", "-")])
		await _wait(5.0)
		_check(not R.inst.over.visible, "QUIT %s/%s: the card goes away" % [id, c[1]])

# ---------------------------------------------------------------- fights
func _bots() -> Array: return get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead"))

func _start_fight(kind: String) -> void:
	var p: Vector3 = Game.player.global_position
	match kind:
		"story": _idx = Game.story.index; Game.story.index = 0; Game.story.active = true     # (free roam has no zone of its own)
		"skirmish": Game.main.get_node("RouteSkirmish").active = { spot = { id = "x", title = "SKIRMISH CLEAR" }, bots = [Game.main.spawn_bot("roller", p + Vector3(30, 0.5, 0))], rect = Rect2(p.x - 40, p.z - 40, 80, 80) }
		_: Game.main.spawn_bot(kind, p + Vector3(6, 0.5 if kind == "roller" else 3.0, 0))

func _end_fight(kind: String) -> void:
	if kind == "story": Game.story.active = false; Game.story.index = _idx
	for b in _bots(): b.die(false)

func _fight() -> void:
	_row("live bots on the finished save: %d; route skirmishes off: %s" % [_bots().size(), Game.main.get_node("RouteSkirmish").off])
	Game.combat.invuln = 9999.0
	for k in ["roller", "hornet", "skirmish", "story"]:
		for ph in ["count", "go"]:
			await _wait(1.0)
			if not await _step_on("docks"): _check(false, "FIGHT %s/%s: the run never started" % [k, ph]); continue
			if ph == "go": await _until(func(): return R.inst.run.get("phase", "") == "go", 5.0); await _take(2)
			var t0 := t
			_start_fight(k)
			var off := await _until(func(): return R.inst.run.is_empty(), 5.0)
			var took := t - t0
			await _idle("FIGHT %s/%s, run over" % [k, ph])
			_check(off and took < 0.5 and R.inst.card.get("title", "") == "RUN CALLED OFF", "FIGHT %s/%s: called off after %.2f s" % [k, ph, took])
			var again := false
			if k != "skirmish" and k != "story":      # his bot comes along to the pad
				_go(_pad("docks") + Vector3(2.9, 0.3, 0)); await _wait(0.3)
				_start_fight(k)
			again = await _step_on("docks")
			_check(not again and R.inst.pads["docks"].told, "FIGHT %s/%s: the pad waits while the fight is on, and says so" % [k, ph])
			_end_fight(k); await _wait(0.3)
			await _until(func(): return not R.inst._fight(), 6.0)
			_check(await _until(func(): return not R.inst.run.is_empty(), 6.0) , "FIGHT %s/%s: standing on the pad, the run starts once the fight is over" % [k, ph])
			R.inst._off("")
	# falls and knockouts
	for h in ["fall", "knockout"]:
		await _wait(1.0)
		await _step_on("docks"); await _until(func(): return R.inst.run.get("phase", "") == "go", 5.0); await _take(1)
		if h == "fall": Game.player.global_position.y = -26.0
		else: Game.player_downed.emit()
		await _until(func(): return R.inst.run.is_empty(), 4.0); await get_tree().physics_frame
		await _idle("END " + h)
		_check(R.inst.card.get("sub", "") == ("FELL OFF THE COURSE" if h == "fall" else "KNOCKED OUT"), "END %s says so: %s" % [h, R.inst.card.get("sub", "")])
		await _wait(5.0)
	# does free roam start one by itself? the three skirmish routes, as if never walked
	var rs: Node = Game.main.get_node("RouteSkirmish")
	Game.data["skirmishes"] = {}
	for s in rs.SPOTS:
		var r: Rect2 = Game.level.islands.get(s.island, Rect2())
		_go(Vector3(r.get_center().x, float(s.y), r.get_center().y)); await _wait(3.0)
	_check(rs.active.is_empty() and rs.started == 0 and _bots().is_empty(), "ROUTES the three skirmish routes stay quiet after the win (%d started, %d bots)" % [rs.started, _bots().size()])

# ---------------------------------------------------------------- what is near a course
func _near() -> void:
	var J: Node = R.inst.J
	for r in R.RUNS:
		var pts: Array = R.course(r).map(func(g): return g.pos) + [_pad(r.id)]
		var a := ["", INF]; var b := INF
		for id in J.pads:
			for p in pts: if p.distance_to(J.pads[id].pos) < a[1]: a = [id, p.distance_to(J.pads[id].pos)]
		for pl in J.plates:
			for p in pts: if p.distance_to(pl.pos) < a[1]: a = ["stamps", p.distance_to(pl.pos)]
		for c in Game.level.checkpoints: b = minf(b, _pad(r.id).distance_to(c.pos))
		_check(b > Jobs.PAD_R + 1.0, "NEAR %s: closest side-job start %s %.0f m, pad to nearest checkpoint %.1f m" % [r.id, a[0], a[1], b])

# ---------------------------------------------------------------- the cards
func txt(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int) -> void:
	if not on or ci != R.inst.over or s == "": return
	cap.append({ kind = "text", s = s, size = size, r = Rect2(pos.x, pos.y - size * 0.76, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, size * 0.8) })

func pan(ci: CanvasItem, r: Rect2) -> void:
	if on and ci == R.inst.over: cap.append({ kind = "panel", s = "PANEL", size = 0, r = r })

func _show(run: Dictionary, card: Dictionary, split := ["", Color.WHITE, 0.0]) -> Array:
	var I: Node = R.inst
	I.run = run; I.card = card; I._split = split; I._aim = null
	I.gates = [] if run.is_empty() else R.course(R.def(run.id))
	I.over.visible = true
	await get_tree().process_frame
	cap.clear(); on = true
	I.over.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	on = false
	var seen := {}; var out: Array = []
	for c in cap:
		var k := "%s%s" % [c.s, c.r]
		if not seen.has(k): seen[k] = true; out.append(c)
	return out

func _fit() -> void:
	var I: Node = R.inst
	var vp := get_viewport().get_visible_rect().size
	var px := float(get_window().size.y) / vp.y
	_row("FIT window %s, layout %s, %.3f px per unit" % [get_window().size, vp, px])
	I.set_physics_process(false)
	Engine.set_meta("t264", self)
	var els: Node = load("res://scripts/level/hud283/hud283_log.gd").new(); add_child(els); els.set_process(false)
	var keep = Game.data.get(R.KEY, {}).duplicate(true)
	for big in ([false, true] if I.A497 and not preload("res://scripts/device.gd").touch() else [false]):
		Game.hud.sub_large = big
		if Game.hud.h93: Game.hud.h93._layout()
		await _wait(0.5)
		var tag := "LARGE" if big else "NORMAL"
		var gs: float = I.grow()
		var least := INF; var bad := 0; var wide := 0.0; var wander := 0.0
		for r in R.RUNS:
			var n := R.course(r).size()
			var lo := INF; var hi := -INF
			for best in [0.0, 88.88]:
				Game.data[R.KEY] = { r.id: { best = best, splits = [] } } if best > 0.0 else {}
				for tt in [-2.4, 0.4, 11.11, 44.44, 80.08, 88.88]:
					var c: Array = await _show({ id = r.id, phase = "count" if tt < 0.0 else "go", t = absf(tt), next = n - 1, splits = [] }, {}, ["+88.88", Color.RED, 1.0])
					var tx := c.filter(func(x): return x.kind == "text"); var pn: Rect2 = c.filter(func(x): return x.kind == "panel")[0].r
					for x in tx:
						if x.size == 36 and tt > 0.0: lo = minf(lo, x.r.position.x); hi = maxf(hi, x.r.position.x)
						if pn.intersects(x.r) and not pn.encloses(x.r) and x.size < 90: bad += 1; _row("  BAD %s %s '%s' leaves the panel" % [tag, r.id, x.s])
						for y in tx:
							if x == y or x.s == y.s: continue
							if x.r.intersects(y.r): bad += 1; _row("  BAD %s %s '%s' crosses '%s'" % [tag, r.id, x.s, y.s])
							elif x.size == 36 and y.size == 16: least = minf(least, x.r.position.x - y.r.end.x)
			wander = maxf(wander, hi - lo)
			for s in [[r.name + ": NEW BEST!", "0:88.88   88.88 S FASTER"], [r.name + ": DONE!", "0:88.88   TIME TO BEAT"], ["RUN CALLED OFF", "A FIGHT BROKE OUT  -  COME BACK AFTER IT"], ["TRY AGAIN", "FALSE START! WAIT FOR GO"]]:
				for x in await _show({}, { title = s[0], sub = s[1], col = R.GOLD, t = 2.0 }): if x.kind == "text": wide = maxf(wide, x.r.size.x)
		_check(bad == 0 and least >= 14.0 and wide <= 470.0 and wander < 0.6, "FIT %s: %d crossings, second line ends %.0f units clear of the clock, widest result text %.0f of 500, clock wanders %.1f, smallest text %.1f px (%.1f points)" % [tag, bad, least, wide, wander, 16.0 * gs * px, 16.0 * gs * px / I._dpr])
		# the rest of the HUD: with an open objective (roam496's longest) and a toast up
		Game.data[R.KEY] = { "terrace": { best = 88.88 if big else 88.86, splits = [] } }     # (a new text, so the objective card opens)
		Game.objective_set.emit("free_roam", R.objective(3, preload("res://scripts/level/roam495/roam495.gd").area_name(3)))
		Game.hud.toast("CITY RUN", "Stand on the pad, then take every ring. Beat your own best time.", R.GOLD, 5.0, "flag")
		await _wait(0.6)
		var seen := {}
		for part in ["run", "count", "card"]:
			await _show({ id = "terrace", phase = "count" if part == "count" else "go", t = 2.4, next = 1, splits = [] } if part != "card" else {}, { title = "LANTERN CLIMB: NEW BEST!", sub = "0:14.22   1.12 S FASTER", col = R.GOLD, t = 2.0 } if part == "card" else {}, ["-0.42", R.GREEN, 1.0])
			var mine: Array = [Rect2(vp.x * 0.5 - 260.0 * gs, 22, 520.0 * gs, 84.0 * gs), Rect2(vp.x * 0.5 - 60, 34 + 84.0 * gs, 120, 36)] if part != "card" else [Rect2(vp.x * 0.5 - 254.0 * gs, vp.y * (I.A497.result_y(0.26) if I.A497 else 0.26) - 56.0 * gs, 508.0 * gs, 112.0 * gs)]
			if part == "count": mine.append(Rect2(vp.x * 0.5 - 60, vp.y * 0.36 - 50, 120, 90))
			var hud: Dictionary = els._els()
			for n in get_tree().root.find_children("*", "Node", true, false):     # a phone's buttons
				if n.get_script() and String(n.get_script().resource_path).ends_with("systems/touch_controls.gd") and n.enabled:
					for b in n._visible_buttons(): hud["touch " + b] = Rect2(n._btn_pos(n.buttons[b]) - Vector2.ONE * n.buttons[b].r, Vector2.ONE * 2.0 * n.buttons[b].r)
			if part == "run": _row("  %s on the HUD beside it: %s" % [tag, hud.keys()])
			for e in hud:
				if e.contains("roam496") or e.contains("side_jobs") or e == "job_card": continue
				for m in mine: if (hud[e] as Rect2).intersects(m): seen["%s/%s %s" % [part, e, (hud[e] as Rect2)]] = true
			if shots != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s%s_%s_%d.png" % [shots, tag.to_lower(), part, get_window().size.y])
		_check(seen.is_empty(), "FIT %s: nothing else on the HUD touches the cards %s" % [tag, seen.keys()])
	Game.data[R.KEY] = keep
	Game.hud.sub_large = false
	Engine.remove_meta("t264")
	I.run = {}; I.card = {}; I.gates = []
	I.set_physics_process(true)

# ---------------------------------------------------------------- cost
func _cost() -> void:
	R.inst.over.draw.disconnect(R.inst._draw_over)
	R.inst.over.draw.connect(func():
		var a := Time.get_ticks_usec()
		R.inst._draw_over()
		_draw_us += Time.get_ticks_usec() - a; _draws += 1)
	for r in R.RUNS:
		_go(_pad(r.id) + Vector3(3.2, 0.3, 0)); await _wait(3.0)
		var idle := await _time(300)
		await _step_on(r.id); await _until(func(): return R.inst.run.get("phase", "") == "go", 5.0)
		_draw_us = 0; _draws = 0
		var go := await _time(300)
		_row("COST %s: idle %.4f ms a frame, in a run %.4f ms, and %.4f ms to draw its card (%d draws)%s" % [r.id, idle, go, _draw_us / 1000.0 / maxi(_draws, 1), _draws, "" if not R.inst.run.is_empty() else "  RUN ENDED EARLY"])
		R.inst._off("")

## roam496's callbacks called again by hand, timed: what they add to a frame (one process pass, two physics ticks at 60 fps), and the card's drawing
func _time(n: int) -> float:
	var I: Node = R.inst
	var us := 0
	for i in n:
		await get_tree().physics_frame
		var a := Time.get_ticks_usec()
		I._physics_process(0.0); I._physics_process(0.0); I._process(0.0)
		us += Time.get_ticks_usec() - a
	return us / 1000.0 / n
