extends Node
## roam495 probe (`--roam495-probe[=out]`), headless, about 3 min. Two steps:
##   make   `--no-title --no-bots --no-cutscenes --save=X --roam495-probe --roam495-make`  writes a finished save (every zone done,
##          nothing found) and quits
##   run    `--auto-continue --no-cutscenes --save=X --roam495-probe=out`  Continue on it, then:
##          LIST    everything left: kind, area, spot; a thing with no area, or a find with no spot, is a FAIL
##          TEXT    each objective's width at the card's (21 pt) and the chip's (15 pt) size against the HUD's limits
##          AREA    Vesk 11 s in each area: the objective shown, then a Ping: pins, trail
##          DONE    the plaza's things ticked off, then all of them: the area card, the finish, fireworks, PA line 8, page rows
##          SKY     ships turned round / landed, honks a minute, PA lines heard
##   shots  `--roam495-shots=<prefix>` on the same save (xvfb): the opening card, the plaza's objective, a Ping, the page
const R := preload("res://scripts/level/roam495/roam495.gd")
const P245 := preload("res://scripts/level/roam245/roam245_probe.gd")
const ZONES := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]
var out := ""
var shots := ""
var rows: Array = []
var fails := 0
var _lines: Array = []
var _objs: Array = []
var _honk0 := 0
var _honk_prev := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam495-probe="): out = a.substr(16)
		if a.begins_with("--roam495-shots="): shots = a.substr(16)
	Snd.line_started.connect(func(id, sp, _tx): _lines.append("%s(%s)" % [id, sp]))
	Game.objective_set.connect(func(id, tx): if id == "free_roam": _objs.append(tx))
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[roam495-probe] ", s)

func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	_row("%s %s" % ["PASS" if ok else "FAIL", s])

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _process(_dt: float) -> void:
	var tr: Node = Game.level.get_node_or_null("Panic/Traffic") if Game.level else null
	if tr:
		if tr.honk_t > _honk_prev + 1.0: _honk0 += 1
		_honk_prev = tr.honk_t

func _spot(id: String) -> Vector3:
	for z in Game.story.zones:
		if z.id != id: continue
		var h := P245.new()
		var p: Vector3 = h._floor_spot(z); h.free()
		return p
	return Vector3.ZERO

func _go(p: Vector3) -> void:
	Game.player.global_position = p; Game.player.velocity = Vector3.ZERO

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shots, n])
	print("[roam495-probe] shot ", n)

func _run() -> void:
	if OS.get_cmdline_user_args().has("--roam495-make"):
		await _secs(3.0)
		for z in Game.level.zones: Game.complete(z.id)
		for k in ["hint:dodger_ping", "seen:roller"]: Game.data.collected[k] = true
		Game.save(); print("[roam495-probe] finished save written"); get_tree().quit(); return
	var t0 := Time.get_ticks_msec()
	while R.inst == null or not R.inst.free:
		await _secs(0.25)
		if R.ON and Time.get_ticks_msec() - t0 > 1500000: _check(false, "free roam never began"); _end(); return
		if not R.ON: break
	var dp: Node = Game.main.get_node("DodgerPing")
	var menus: Node = Game.main.get_node("Menus")
	if shots != "": await _shots(dp, menus); return
	var t1 := Time.get_ticks_msec(); var h0 := _honk0
	var all := R.all()
	for it in all: _row("LIST %-24s %-6s area %-16s %s" % [it.key, it.kind, R.area_name(it.area), (it.pos as Vector3).snapped(Vector3.ONE * 0.1)])
	_check(not all.any(func(it): return it.area < 0), "everything on the list has an area (%d things)" % all.size())
	_check(all.filter(func(it): return it.kind == "find").size() == menus._finds(-1).y, "every find has a spot (%d)" % menus._finds(-1).y)
	# text
	var f: Font = Game.hud.body
	var tx: Array = [R.objective(all, -1, Vector3.ZERO), R.objective([], 0, Vector3.ZERO)]
	for i in 7:
		tx.append(R.objective(all, i, Vector3.ZERO))
		tx.append(R.objective(all.filter(func(it): return it.area != i), i, Vector3.ZERO))
	for s in tx:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x; var c := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_check(w <= 540.0 and c <= 400.0, "TEXT %3d/540 %3d/400  %s" % [w, c, s])
	var dw := 1180.0 - 160.0 - 108.0 - 230.0 - 20.0
	for r in R.rows():
		var w := f.get_string_size(r.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		_check(w <= dw * 2.0, "PAGE %s %s | %s (%d px)" % [r.title, r.count, r.desc, w])
	# areas
	for i in ZONES.size():
		_go(_spot(ZONES[i])); await _secs(9.5)
		dp.charge = dp.MAX; dp.try_ping()
		var n: int = dp.reveals.size(); var kinds := {}
		for r in dp.reveals: kinds[r.icon] = int(kinds.get(r.icon, 0)) + 1
		var w0 := Time.get_ticks_msec()
		while not (dp.pend as Dictionary).is_empty() and Time.get_ticks_msec() - w0 < 8000: await _secs(0.2)
		var dots: int = dp.trail.filter(func(m): return m.visible).size()
		_check((n > 0 or dots > 0) and String(Game.hud.obj_text).begins_with(R.area_name(i)), "AREA %-9s objective '%s' | Ping pins %d %s, trail dots %d" % [ZONES[i], Game.hud.obj_text, n, kinds, dots])
	# the plaza done, then everything
	_go(_spot("plaza")); await _secs(4.0)
	_tick_off(all.filter(func(it): return it.area == 1)); await _secs(2.0)
	_check(R.in_area(R.left(), 1).is_empty() and String(Game.hud.obj_text).contains("is done"), "DONE plaza: '%s', page rows %d" % [Game.hud.obj_text, R.rows().size()])
	await _secs(10.0)
	dp.charge = dp.MAX; dp.reveals.clear(); dp.try_ping(); await _secs(2.0)
	var w1 := Time.get_ticks_msec()
	while not (dp.pend as Dictionary).is_empty() and Time.get_ticks_msec() - w1 < 8000: await _secs(0.2)
	var tgt = R.ping_target(Game.player.global_position)
	_check(tgt == null or dp.trail.filter(func(m): return m.visible).size() > 0, "PING from the finished plaza: target %s, trail dots %d" % [tgt, dp.trail.filter(func(m): return m.visible).size()])
	var fund: Node = Game.main.get_node("FixitFund"); var fw: int = fund.rockets_fired
	var fin0 := _lines.size()
	_tick_off(R.left()); await _secs(6.0)
	_check(Game.data.collected.get(R.DONE_KEY, false) and not R.rows().any(func(r): return r.kind == "area"), "DONE all: '%s', banner '%s'" % [Game.hud.obj_text, Game.hud.banner_title])
	await _secs(14.0)
	_check(fund.rockets_fired - fw >= 8, "fireworks %d" % (fund.rockets_fired - fw))
	for k in 45:
		if _lines.slice(fin0).any(func(l): return String(l).begins_with("free_pa_8")): break
		await _secs(2.0)
	_check(_lines.slice(fin0).any(func(l): return String(l).begins_with("free_pa_8")), "the PA's special announcement came")
	var mins := (Time.get_ticks_msec() - t1) / 60000.0
	_row("SKY %.1f min: ships turned round %d (of %d launches), landed %d, honk rolls %.1f a minute" % [mins, R.inst.stats.home, R.inst._launches, R.inst.stats.landed, (_honk0 - h0) / mins])
	_row("lines heard: %s" % [_lines])
	_row("objectives: %s" % [_objs])
	_end()

func _tick_off(items: Array) -> void:
	for it in items:
		match it.kind:
			"job": Game.main.get_node("SideJobs")._set_record(it.id, { done = true, gold = true })
			"find": Game.data.collected[it.key] = true
			_: Game.collect(it.kind, it.id)
	Game.main.get_node("Collectibles").refresh()

func _shots(dp: Node, menus: Node) -> void:
	await _secs(2.0); await _shot("start")
	_go(_spot("plaza")); await _secs(6.0); await _shot("plaza")
	dp.charge = dp.MAX; dp.try_ping(); await _secs(1.6); await _shot("ping")
	menus.open_pause(); await get_tree().create_timer(0.6, true).timeout
	menus._open_progress(); await get_tree().create_timer(0.4, true).timeout; await _shot("page")
	menus._close_progress(); menus.close_pause()
	_tick_off(R.left()); await _secs(6.4); await _shot("done")
	get_tree().quit()

func _end() -> void:
	_row("%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()
