extends "res://scripts/level/roam496/roam496_probe.gd"
## o958 probe: what a side job or a City Run costs. On a copy of a finished save (roam495_probe.gd `--roam495-make`):
##   `--headless --fixed-fps 60 ... -- --auto-continue --no-cutscenes --no-capture --no-audio-guard --save=X --o958-probe=<id,id..> [--o958-reps=4]`
##   ids: sprint, courier, stamps (side jobs), plaza, docks, terrace, mast, yard (City Runs)
## Each course is driven once with real input and Vesk's way is written down tick by tick. That way is then replayed with the job on and
## with its pad dead, in pairs (on off off on ...), so the two differ by the job alone. Per frame the quickest of the repeats counts, which
## takes the machine's own hiccups out. Printed:
##   FRAME   mean, median, 99th percentile and worst frame with and without the job
##   SLOW    frames that take 2 ms or more longer with the job, and what happened there
##   NODES   `--o958-nodes` instead of all that: every node in the game timed (perf193's marks) both ways, the biggest differences
##   `--o958-probe=card`: the job card's pieces, one of each a frame over 300 frames
##   PARTS   one more pass each way with every job script timed on its own (ms per drawn frame, and its longest call)
const O958_JOBS := ["sprint", "courier", "stamps"]
var reps := 4
var ids: Array = []
var J: Node
var rec := false
var play := false
var on := false
var cur := ""
var trace: Array = []          # per tick: [pos, vel, yaw, pressed]
var ti := 0
var lens := PackedFloat64Array()
var last_us := 0
var ev: Array = []             # [tick, text]
var _st := ""
const KEYS := ["move_forward", "jump", "hook", "dash", "melee"]
var parts := false
var pt := {}                   # name -> [us, longest]
var pn: Array = []             # [node, name, process, physics]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o958-probe="): ids = Array(a.get_slice("=", 1).split(",", false))
		if a.begins_with("--o958-reps="): reps = int(a.get_slice("=", 1))
	process_physics_priority = -55
	get_tree().process_frame.connect(_frame)
	_run.call_deferred()

func _frame() -> void:
	var now := Time.get_ticks_usec()
	if play and last_us > 0: lens.append((now - last_us) / 1000.0)
	last_us = now if play else 0

func _physics_process(dt: float) -> void:
	t += dt
	if J == null: return
	if rec:
		J._autopilot(dt)
		var p: Node = Game.player
		trace.append([p.global_position, p.velocity, Game.cam.yaw, KEYS.map(func(k): return Input.is_action_pressed(k))])
	if not play: return
	if ti >= trace.size(): play = false; return
	var f: Array = trace[ti]; ti += 1
	Game.player.global_position = f[0]; Game.player.velocity = f[1]; Game.cam.yaw = f[2]
	for i in KEYS.size():
		if f[3][i] != Input.is_action_pressed(KEYS[i]):
			if f[3][i]: Input.action_press(KEYS[i])
			else: Input.action_release(KEYS[i])
	if on:
		var r: Dictionary = J.run if cur in O958_JOBS else R.inst.run
		var s := "%s %s" % [r.get("phase", "-"), r.get("next", r.get("lit", ""))]
		if s != _st: _st = s; ev.append([ti, s])
	elif cur == "stamps": J.quiet = true
	else: (J.pads if cur in O958_JOBS else R.inst.pads)[cur].armed = false
	if parts:
		for e in pn: if e[3]: _time(e[1] + " tick", e[0]._physics_process.bind(dt))

func _process(dt: float) -> void:
	if parts and play: for e in pn: if e[2]: _time(e[1] + " frame", e[0]._process.bind(dt))

func _time(n: String, c: Callable) -> void:
	var a := Time.get_ticks_usec(); c.call(); a = Time.get_ticks_usec() - a
	if not pt.has(n): pt[n] = [0, 0]
	pt[n][0] += a; pt[n][1] = maxi(pt[n][1], a)

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _row("the pads never came"); get_tree().quit(1); return
	J = R.inst.J
	await _wait(12.0)
	P.inst.bake_now()
	if ids == ["card"]: await _card_bench(); get_tree().quit(); return
	for id in ids: await _one(id)
	get_tree().quit()

func _reset(id: String) -> void:
	Game.data[R.KEY] = {}
	Game.data.get("side_jobs", {}).erase(id)
	J.run = {}; J.result = {}; J.quiet = false; R.inst._clear(); R.inst.card = {}
	J._reset_plates()
	if J.pads.has(id): J.pads[id].armed = true
	if R.inst.pads.has(id): R.inst.pads[id].armed = true
	for i in J.rings.size(): J.rings[i].visible = false

func _one(id: String) -> void:
	cur = id; trace = []; _reset(id)
	if id in O958_JOBS:
		rec = true
		match id:
			"sprint": await J._test_sprint(true)
			"courier": await J._test_courier()
			"stamps": await J._test_stamps()
		J.auto = {}
	else:
		rec = true
		await _drive(R.def(id), R.course(R.def(id)), 1)
	_rel(); await _wait(4.0); rec = false
	var fin: bool = float((J.record(id) if id in O958_JOBS else R.record(id)).get("best", 0.0)) > 0.0
	_row("%s driven: %d ticks, finished %s" % [id, trace.size(), fin])
	if OS.get_cmdline_user_args().has("--o958-nodes"): await _nodes(id); return
	var best := { true: PackedFloat64Array(), false: PackedFloat64Array() }
	var sums := { true: [], false: [] }
	for k in reps * 2:
		var with: bool = k % 4 in [0, 3]
		await _pass(id, with)
		if with: _row("  %s with the job: finished %s" % [id, float((J.record(id) if id in O958_JOBS else R.record(id)).get("best", 0.0)) > 0.0])
		var s := 0.0
		for v in lens: s += v
		sums[with].append(snappedf(s / lens.size(), 0.01))
		var b: PackedFloat64Array = best[with]
		if b.is_empty(): b = lens.duplicate()
		else:
			for i in mini(b.size(), lens.size()): b[i] = minf(b[i], lens[i])
		best[with] = b
	for w in [true, false]:
		var a: PackedFloat64Array = best[w].duplicate(); a.sort()
		var s := 0.0
		for v in a: s += v
		_row("FRAME %-8s %-7s mean %.2f  median %.2f  p99 %.2f  worst %.2f ms  (%d frames; mean of each pass %s)" % [id, "with" if w else "without", s / a.size(), a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], a.size(), sums[w]])
	var tk: float = float(trace.size()) / best[true].size()
	var slow: Array = []
	for i in mini(best[true].size(), best[false].size()):
		var d: float = best[true][i] - best[false][i]
		if d < 2.0: continue
		var near := ""
		for e in ev: if absf(e[0] / tk - i) <= 3.0: near = e[1]
		slow.append([d, "SLOW %s frame %d (%.1f s): %.1f against %.1f ms, +%.1f  %s" % [id, i, i / 60.0, best[true][i], best[false][i], d, near]])
	slow.sort_custom(func(a, b): return a[0] > b[0])
	_row("SLOW %s: %d of %d frames 2 ms or more longer, %d the other way round" % [id, slow.size(), best[true].size(), range(mini(best[true].size(), best[false].size())).filter(func(i): return best[false][i] - best[true][i] >= 2.0).size()])
	for e in slow.slice(0, 12): _row(e[1])
	await _parts(id)

func _pass(id: String, with: bool) -> void:
	_reset(id); _rel(); on = with; ev = []; _st = ""
	Game.player.global_position = trace[0][0]; await _wait(1.0); _reset(id)
	lens = PackedFloat64Array(); ti = 0; last_us = 0; play = true
	while play: await get_tree().process_frame
	_rel()

func _parts(id: String) -> void:
	pn = []
	for e in [[J, "side_jobs"], [R.inst, "roam496"]] + ["jobs251", "jobs495", "jobs496", "jobs497", "jobs498"].map(func(n): return [(load("res://scripts/level/%s/%s.gd" % [n, n]) as Script).get("inst"), n]):
		if e[0] is Node: pn.append([e[0], e[1], e[0].has_method("_process"), e[0].has_method("_physics_process")])
	var draws := []
	for e in pn:
		for q in ["card", "over"]:
			var c = e[0].get(q)
			if not c is Control: continue
			for cn in c.draw.get_connections():
				var cb: Callable = cn.callable
				var w := func(): _time("%s draw" % [e[1]], cb)
				c.draw.disconnect(cb); c.draw.connect(w); draws.append([c, w, cb])
	for w in [true, false]:
		for e in pn: e[0].set_process(false); e[0].set_physics_process(false)
		pt = {}; parts = true
		await _pass(id, w)
		parts = false
		for e in pn: e[0].set_process(e[2]); e[0].set_physics_process(e[3])
		var ks := pt.keys(); ks.sort_custom(func(a, b): return pt[a][0] > pt[b][0])
		for n in ks: if pt[n][0] / 1000.0 / lens.size() > 0.004 or pt[n][1] > 500: _row("PARTS %-8s %-7s %-18s %.3f ms a frame, longest %.2f ms" % [id, "with" if w else "without", n, pt[n][0] / 1000.0 / lens.size(), pt[n][1] / 1000.0])
	for d in draws: d[0].draw.disconnect(d[1]); d[0].draw.connect(d[2])

func _nodes(id: String) -> void:
	var pf: Node = load("res://scripts/level/perf193/perf193_prof.gd").new()
	get_tree().root.add_child(pf); pf.set_process(false)
	pf._mark_all(); await _wait(0.5)
	var acc := { true: {}, false: {} }; var tot := { true: [], false: [] }
	for k in reps * 2:
		var with: bool = k % 4 in [0, 3]
		pf.proc_acc = {}; pf.phys_acc = {}; pf.cb_acc = 0.0; pf.ph_acc = 0.0
		pf.started = false
		var go := func():
			while not play: await get_tree().process_frame
			pf.started = true
		go.call()
		await _pass(id, with)
		pf.started = false
		var n := float(lens.size())
		var s := 0.0
		for v in lens: s += v
		tot[with].append([s / n, pf.cb_acc / n, pf.ph_acc / n])
		for d in [[pf.proc_acc, "frame "], [pf.phys_acc, "tick "]]:
			for key in d[0]:
				var kk: String = d[1] + key
				if not acc[with].has(kk): acc[with][kk] = []
				acc[with][kk].append(d[0][key] / 1000.0 / n)
	for w in [true, false]:
		_row("NODES %s %s whole / frame callbacks / tick callbacks, ms: %s" % [id, "with" if w else "without", tot[w].map(func(e): return e.map(func(v): return snappedf(v, 0.01)))])
	var ks: Array = acc[true].keys(); var df := {}
	for key in ks: df[key] = float(acc[true][key].min()) - (float(acc[false][key].min()) if acc[false].has(key) else 0.0)
	ks.sort_custom(func(a, b): return df[a] > df[b])
	for key in ks.slice(0, 14) + ks.slice(-4): _row("NODES %s %+.3f ms (%.3f with)  %s" % [id, df[key], acc[true][key].min(), key])
	pf.queue_free()

func _card_bench() -> void:
	var c := Control.new(); J.ui.add_child(c)
	var HD := preload("res://scripts/ui/hud_draw.gd"); var J497 := preload("res://scripts/level/jobs497/jobs497.gd")
	var r := Rect2(540, 22, 520, 84); var bc := Vector2(584, 64); var n := [0]
	var bits := {
		"panel": func(): HD.panel(c, r, HD.INK, 16, 0.0, 0.95),
		"badge": func(): HD.badge(c, bc, 26, HD.INK),
		"icon": func(): HD.icon(c, J.job("sprint").icon, bc, 15, HD.INK),
		"name": func(): HD.text(c, J.head, Vector2(622, 58), "SCRAPLINE SPRINT", 24, Color.WHITE, 0, 6),
		"line": func(): HD.text(c, J.body, Vector2(622, 86), "GATES 2/6   PAR 7.50   GOLD 5.50", 16, Color.WHITE, 0, 4),
		"clock": func(): n[0] += 1; J497.clock(c, J.head, Vector2(1038, 72), "0:%05.2f" % (n[0] * 0.017), 36, Color.WHITE, 7),
		"job()": func(): J.job("stamps"),
		"job icon": func(): HD.icon(c, J.job("stamps").icon, bc, 15, HD.INK),
		"status": func(): J.J495.status(J, J._status_line()),
		"old line": func(): J._status_line(),
		"clock col": func(): J.J495.timer_col(J.run),
		"viewport": func(): c.get_viewport_rect(),
		"whole card": func(): var k: Control = J.card; J.card = c; J._draw_card(); J.card = k,
		"runs card": func(): R.inst._draw_over(),
		"flag icon": func(): HD.icon(c, "flag", bc, 15, HD.INK),
		"runs clock": func(): n[0] += 1; R.inst._clock(J.head, Vector2(1038, 72), "0:%05.2f" % (n[0] * 0.017), 36),
	}
	var sum := {}
	var draw := func():      # one of each a frame, as in play: a hot loop shows a third of the cost
		for b in bits:
			var a := Time.get_ticks_usec(); bits[b].call()
			sum[b] = sum.get(b, 0) + Time.get_ticks_usec() - a
	c.draw.connect(draw)
	J.run = { id = "stamps", phase = "go", t = 1.0, lit = 0 }; J.set_physics_process(false); R.inst.set_physics_process(false)
	var ov: Control = R.inst.over; R.inst.over = c; R.inst.run = { id = "yard", phase = "go", t = 1.0, next = 0, splits = [] }
	for i in 300: c.queue_redraw(); await get_tree().process_frame
	for b in bits: _row("CARD %-10s %.4f ms" % [b, sum.get(b, 0) / 300000.0])
	R.inst.over = ov; R.inst.run = {}; J.run = {}; J.set_physics_process(true); R.inst.set_physics_process(true)
	await get_tree().process_frame
	c.queue_free()
