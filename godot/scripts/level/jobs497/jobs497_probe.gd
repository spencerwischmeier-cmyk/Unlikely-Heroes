extends Node
## jobs497 probe (`--jobs497-probe=<mode>[,<mode>..]`; with --no-title --no-cutscenes --no-capture --save=<scratch>). Runs about a minute.
##   fit      every line the job card, the countdown and the result card can show, drawn by the real code at NORMAL and LARGE text: two
##            texts crossing, a text past its own panel, a result card under the countdown; and how far the clock's digits wander
##   edge     times a hair past par, gold and a best: what the card says and what is recorded
##   ends     a run ended by a fight, a fall, a knockout: the card, its colour and sound, and how long it ran on
##   retry    straight back into a run while the last card is still up
##   zones    the story fights that stand over a job's course
##   watch    (beside another probe that plays, e.g. --jobs495-probe=sprint) what crosses the result card or the countdown, frame by frame
##   shots    (xvfb) stills to --jobs497-shots=<prefix>
const A497 := "res://scripts/level/a11y497/a11y497.gd"
var J: Node
var K: Node               # jobs495 (its overlay: pace bar, splits)
var modes: Array = []
var shots := ""
var cap: Array = []       # what was drawn this frame: { kind, s, r, ci }
var on := false
var t := 0.0
var bad := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs497-probe="): modes = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--jobs497-shots="): shots = a.get_slice("=", 1)
	process_physics_priority = -55
	if shots != "": get_viewport().disable_3d = true
	_run.call_deferred()

func _physics_process(dt: float) -> void: t += dt

func _row(s: String) -> void: print("[jobs497-probe] ", s)

func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

# ---- HD.text / HD.panel call these (the text264 logger hook)
func txt(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int) -> void:
	if not on or not ci in [J.card, K.over if K else null] or s == "": return
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	cap.append({ kind = "text", s = s, size = size, ci = ci, r = Rect2(pos.x, pos.y - size * 0.76, w, size * 0.8) })      # (capitals: no descenders)

func pan(ci: CanvasItem, r: Rect2) -> void:
	if on and ci == J.card: cap.append({ kind = "panel", s = "PANEL", size = 0, ci = ci, r = r })

func _run() -> void:
	await _wait(4.0)
	while J == null or J.get("root") == null or J.get("card") == null:
		J = Game.main.get_node_or_null("SideJobs"); await get_tree().physics_frame
	for n in get_tree().root.find_children("Jobs495", "Node", true, false): if n.get("over") != null or n.has_method("_status"): K = n; break
	await _wait(1.0)
	Engine.set_meta("t264", self)
	for m in modes: await call("_" + m)
	_row("done, %d problems" % bad)
	get_tree().quit()

func _big(b: bool) -> void:
	Game.hud.sub_large = b

func _show(run: Dictionary, res := {}) -> Array:
	J.run = run; J.result = res
	J.card.queue_redraw()
	if K and K.over: K.over.visible = not run.is_empty(); K.over.queue_redraw()
	cap.clear(); on = true
	await get_tree().process_frame
	await get_tree().process_frame
	on = false
	return cap.duplicate()

func _runs(id: String) -> Array:
	var base := { id = id, phase = "go", t = 0.0, next = 0, lit = 0, count = 0.0, beep = 0 }
	var out := []
	if id == "courier": base.drone_t = 7.0
	for tt in [1.0, 4.44, 6.88, 12.48] + ([28.88] if id == "stamps" else []):
		var r := base.duplicate(); r.t = tt
		if id == "sprint": r.next = 5
		if id == "stamps": r.lit = 4
		out.append(r)
	if id == "sprint": var m := base.duplicate(); m.t = 8.88; m.next = 5; m.missed = 6; out.append(m)
	for c in [2.4]: var q := base.duplicate(); q.phase = "count"; q.count = c; out.append(q)
	return out

func _fit() -> void:
	J.set_physics_process(false)
	if K: K.set_physics_process(false); K.split_txt = ""; K.split_t = 0.0
	var F := load("res://scripts/level/jobs496/jobs496.gd")
	if F.inst: F.inst.set_physics_process(false)
	var sizes := [false, true] if ResourceLoader.exists(A497) else [false]
	for big in sizes:
		_big(big)
		var tag := "LARGE" if big else "NORMAL"
		var worst := {}
		for id in ["sprint", "courier", "stamps"]:
			for rec in [{}, { done = true, best = 6.88 }, { done = true, gold = true, best = 4.88 }]:
				var old: Dictionary = J.record(id).duplicate()
				J._set_record(id, rec)
				for r in _runs(id):
					if id == "courier" and rec.get("gold", false): r.express = true; r.drone_t = 5.0
					var c: Array = await _show(r)
					var texts := c.filter(func(x): return x.kind == "text" and x.ci == J.card)
					var pn := c.filter(func(x): return x.kind == "panel")
					for i in texts.size():
						for k in range(i + 1, texts.size()):
							var gap: float = maxf(texts[i].r.position.x, texts[k].r.position.x) - minf(texts[i].r.end.x, texts[k].r.end.x)
							var over: bool = texts[i].r.intersects(texts[k].r)
							var same: bool = absf((texts[i].r as Rect2).get_center().y - (texts[k].r as Rect2).get_center().y) < 26.0
							var ref := pn[0].r as Rect2 if not pn.is_empty() else Rect2()
							if same and ref.encloses(texts[k].r) and gap < worst.get(id, [INF])[0]: worst[id] = [gap, texts[i].s, texts[k].s]
							if over: bad += 1; _row("BAD %s %s: \"%s\" crosses \"%s\"" % [tag, id, texts[i].s, texts[k].s])
				J._set_record(id, old)
		for id in worst: _row("fit %s %s: closest line to the clock %.0f px  \"%s\" | \"%s\"" % [tag, id, worst[id][0], worst[id][1], worst[id][2]])
		# result cards
		var subs := {}
		for j in J.active():
			for e in [": GOLD!", ": DONE!", ": TOO SLOW"]:
				var c: Array = await _show({}, { title = j.name + e, sub = "", col = Color.WHITE, t = 2.0 })
				for x in c: if x.kind == "text": subs[x.s] = x.r.size.x
		for s in ["TRY AGAIN", "THE COURIER WON", "RUN CALLED OFF"]:
			var c: Array = await _show({}, { title = s, sub = "", col = Color.WHITE, t = 2.0 })
			for x in c: if x.kind == "text": subs[x.s] = x.r.size.x
		var k := subs.keys(); k.sort_custom(func(a, b): return subs[a] > subs[b])
		_row("result titles %s: widest \"%s\" %.0f px of 460" % [tag, k[0], subs[k[0]]])
		if subs[k[0]] > 440.0: bad += 1; _row("BAD title wider than its card")
		for s in ["A FIGHT BROKE OUT  -  COME BACK AFTER IT", "Beat the drone by a hair  -  2.0 S OFF GOLD AND ITS WASHER"]:
			_row("result line %s: %.0f px of 430  \"%s\"" % [tag, J.body.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, s])
		for s in ["AHEAD 38 M   LANDS IN 6.8 S", "BEHIND 38 M   LANDS IN 6.8 S", "GATE 6 MISSED! GO BACK FOR IT", "THE DRONE LANDED FIRST"]:
			var at: float = 498.0 - 82.0 - J.body.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_row("running line %s: %.0f px left for the clock  \"%s\"" % [tag, at, s])
		# the clock's left edge as the time runs
		var lo := INF; var hi := -INF
		for n in 60:
			var c: Array = await _show({ id = "stamps", phase = "go", t = 11.0 + n * 0.0717, lit = 1, next = 0 })
			for x in c: if x.kind == "text" and x.size == 36: lo = minf(lo, x.r.position.x); hi = maxf(hi, x.r.position.x)
		_row("clock %s: its left edge wanders %.1f px in 4 s" % [tag, hi - lo])
		# the smallest text, in real pixels of a 1280x720 window (0.8 of the layout)
		var gs := float(load(A497).card()) if ResourceLoader.exists(A497) else 1.0
		_row("smallest %s text: %.1f px at 1280x720" % [tag, 16.0 * 0.8 * gs])
	_big(false)
	J.run = {}; J.result = {}
	J.set_physics_process(true)
	if K: K.set_physics_process(true)
	if F.inst: F.inst.set_physics_process(true)

func _put(id: String, tt: float) -> void:
	J.result = {}
	J.run = { id = id, phase = "go", t = tt, next = 0, lit = 0, count = 0.0, beep = 0 }
	if id == "courier": J.run.drone_t = 7.0
	if K: K.last = J.run.duplicate()

func _edge() -> void:
	for x in [["sprint", {}, 7.5004, "par 7.50"], ["sprint", {}, 7.5049, "par 7.50"], ["sprint", {}, 7.506, "par 7.50"], ["sprint", { done = true, best = 7.0 }, 5.5042, "gold 5.50"],
			["sprint", { done = true, best = 6.12 }, 6.1167, "best 6.12"], ["courier", {}, 6.96, "drone 7.00"], ["courier", {}, 7.004, "drone 7.00"]]:
		var old: Dictionary = J.record(x[0]).duplicate(); var w: bool = Game.is_collected("washer", "job_" + x[0])
		J._set_record(x[0], x[1].duplicate()); _put(x[0], x[2])
		J._finish_time(x[0], x[2])
		await _wait(0.1)
		_row("edge %s at %.4f (%s): %s | %s | record %s" % [x[0], x[2], x[3], J.result.get("title", ""), J.result.get("sub", ""), J.record(x[0])])
		J._set_record(x[0], old)
		if not w: Game.data.collected.erase("skyharbor:washer:job_" + x[0])
		await _wait(0.4)

func _start(id: String) -> void:
	J.run = {}; J.result = {}
	var pd: Dictionary = J.pads[id]
	J._tp(pd.pos, 0.0); pd.armed = true
	await _wait(0.6)
	if J.run.is_empty(): J._start(id)
	J.run.count = 0.02
	await _wait(0.5)

func _ends() -> void:
	for how in ["fight", "fall", "knockout"]:
		for id in ["sprint", "courier"]:
			await _start(id)
			if J.run.is_empty(): _row("ends %s %s: could not start" % [how, id]); continue
			J.run.t = 0.5
			var was: bool = Game.story.active
			var t0 := t
			match how:
				"fight": Game.story.active = true
				"fall": Game.player.global_position.y = -26.0
				"knockout": Game.player_downed.emit()
			while not J.run.is_empty() and t - t0 < 20.0: await get_tree().physics_frame
			var ran := t - t0
			await get_tree().physics_frame
			await get_tree().physics_frame
			var fade: float = 0.0
			var ko := Game.main.find_children("*", "CanvasLayer", true, false).filter(func(n): return n.get("fade") is ColorRect and "busy" in n)
			for q in ko: fade = maxf(fade, q.fade.color.a)
			_row("ends %s %s: ran on %.2f s, then %s | %s | red %s, screen black %.0f %%" % [how, id, ran, J.result.get("title", "-"), J.result.get("sub", "-"),
				J.result.get("col", Color.WHITE) == J.RED, fade * 100.0])
			Game.story.active = was
			await _wait(4.0)

func _retry() -> void:
	for big in [false, true]:
		_big(big)
		await _start("sprint")
		J._abort("OUT OF TIME"); await _wait(0.4)
		J._start("sprint")
		var worst := 0.0
		for i in 12:
			await _wait(0.25)
			cap.clear(); on = true
			J.card.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			on = false
			if J.run.get("phase", "") == "count" and float(J.result.get("t", 0.0)) > 0.0: worst = maxf(worst, float(J.result.t))
		_row("retry %s: the old result card stood %s the countdown%s" % ["LARGE" if big else "NORMAL", "under" if worst > 0.0 else "clear of", " (%.1f s of it left)" % worst if worst > 0.0 else ""])
		if worst > 0.0: bad += 1
		J._abort(""); await _wait(0.5)
	_big(false)

func _zones() -> void:
	var L: Dictionary = J.lay
	var pts := { sprint = L.sprint.rings.map(func(r): return r.pos) + [L.sprint.pad], courier = L.courier.path, stamps = L.stamps.plates }
	for z in Game.story.zones:
		for id in pts:
			var n: int = pts[id].filter(func(p): return Game.story._inside(z, p)).size()
			if n > 0: _row("zone %s (%s): %d of %d points of %s" % [z.id, z.get("kind", ""), n, pts[id].size(), id])
	for c in Game.level.checkpoints: _row("checkpoint %s" % c.pos)

func _watch() -> void:
	var lg: Node = load("res://scripts/level/hud283/hud283_log.gd").new(); add_child(lg); lg.set_process(false)
	var a := load(A497) if ResourceLoader.exists(A497) else null
	var seen := {}
	var n := 0
	while true:
		await get_tree().process_frame
		var vp := get_viewport().get_visible_rect().size
		var g: float = a.card() if a else 1.0
		var mine := {}
		if float(J.result.get("t", 0.0)) > 0.3: mine.result = Rect2(vp.x * 0.5 - 236.0 * g, vp.y * (a.result_y(0.26) if a else 0.26) - 58.0 * g, 472.0 * g, 116.0 * g)
		if J.run.get("phase", "") == "count": mine.countdown = Rect2(vp.x * 0.5 - 40.0, vp.y * 0.36 - 55.0, 80.0, 90.0)
		if mine.is_empty(): continue
		n += 1
		var els: Dictionary = lg._els()
		if els.has("banner"): els.banner = Game.hud.h93.popups().get("banner", els.banner)
		if n % 120 == 1: _row("watch: %d frames looked at, up now: %s" % [n, els.keys()])
		for m in mine:
			for e in els:
				if e == "job_card" or not (els[e] as Rect2).intersects(mine[m]): continue
				var k := "%s / %s" % [m, e]
				seen[k] = int(seen.get(k, 0)) + 1
				if seen[k] in [1, 30, 120]: _row("watch %s cross (%d frames) %s %s" % [k, seen[k], mine[m], els[e]])

func _shots() -> void:
	get_viewport().disable_3d = true
	RenderingServer.set_default_clear_color(Color(0.45, 0.55, 0.7))
	J.set_physics_process(false); K.set_physics_process(false)
	for big in [false, true]:
		_big(big)
		if Game.hud.h93: Game.hud.h93._layout()
		var tag := "large" if big else "normal"
		var set := { stamps = [{ id = "stamps", phase = "go", t = 12.48, lit = 4, next = 0 }, {}],
			courier = [{ id = "courier", phase = "go", t = 4.44, drone_t = 7.0 }, {}],
			missed = [{ id = "sprint", phase = "go", t = 6.88, next = 3, missed = 4 }, {}],
			retry = [{ id = "sprint", phase = "count", t = 0.0, count = 2.6, next = 0 }, { title = "TRY AGAIN", sub = "OUT OF TIME", col = J.RED, t = 2.6 }] }
		if "J497" in J: set.off = [{}, { title = "RUN CALLED OFF", sub = "A FIGHT BROKE OUT  -  COME BACK AFTER IT", col = J.GOLD, t = 2.6 }]
		for s in set:
			for i in 6: await _show(set[s][0], set[s][1])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [shots, s, tag])
	_row("pictures " + shots)
