extends Node
## jobs496 probe (`--jobs496-probe[=out]`): the side jobs in free roam, on a finished save. Run
##   --auto-continue --no-cutscenes --no-capture --save=<copy of a finished save> --jobs496-probe        (bots ON: nobody may turn up)
## `--jobs496-only=pads,sprint,courier,stamps,cams,crowd,air` picks parts. Needs jobs495 (its probe plays the runs).
##   pads      each pad's colour against the save's record, whether a job can start there and who stops it
##   <job>     played twice with real input: result card, sprockets and washer paid each time; everything else the HUD or a
##             speaker did during the run and the 6 s after it (toasts, banners, objective changes, lines); any call-off
##   miss      a sprint that skips gate 1: what the card says, how it ends
##   slow      the courier started and left standing 5 m behind the pad: how it ends
##   ping      a Ping during a stamps run: dots laid, and is the drone pinned with its gold won
##   crowd     60 s: people standing or walking on a pad or a stamp
##   air       90 s: flying things (ships, craft) passing within 4 m of the sprint's or courier's line
const P495 := preload("res://scripts/level/jobs495/jobs495_probe.gd")
var J: Node
var P: Node                # a jobs495 probe used as the player
var t := 0.0
var rows: Array = []
var only: Array = []
var out := ""
var ev: Array = []
var _sub := ""
var _toasts := {}
var _res_t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs496-probe="): out = a.substr(16)
		if a.begins_with("--jobs496-only="): only = Array(a.substr(15).split(","))
	process_physics_priority = 60
	Game.objective_set.connect(func(id, tx): ev.append("OBJECTIVE %s: %s" % [id, tx]))
	Snd.line_started.connect(func(id, _s, _x): ev.append("line %s" % id))
	Game.cutscene_started.connect(func(id): ev.append("CUTSCENE %s" % id))
	Game.player_respawned.connect(func(_p): ev.append("RESPAWN"))
	_run.call_deferred()

func _row(s: String) -> void: rows.append(s); print("[jobs496-probe] ", s)
func _on(m: String) -> bool: return only.is_empty() or m in only
func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _physics_process(dt: float) -> void:
	t += dt
	var hud: Node = Game.hud
	if hud and hud.get("toast_box") is Node:
		for c in (hud.toast_box as Node).get_children():
			if c.has_meta("d") and not _toasts.has(c.get_instance_id()):
				_toasts[c.get_instance_id()] = true
				ev.append("toast %s | %s" % [c.get_meta("d").title, c.get_meta("d").sub])
	if J and not (J.result as Dictionary).is_empty():
		var rt := float(J.result.t)
		if rt > _res_t + 0.01: ev.append("CARD %s | %s" % [J.result.title, J.result.sub])
		_res_t = rt

func _free() -> bool:
	return Game.player != null and Game.story != null and not Game.input_locked and Game.level != null \
		and preload("res://scripts/level/roam245/roam245.gd").level_done()

func _run() -> void:
	while J == null or J.get("root") == null or (J.get("plates") as Array).is_empty():
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		await get_tree().physics_frame
	var e := t + 60.0
	while not _free() and t < e: await get_tree().physics_frame
	_row("free roam %s after %.0f s; story active %s finished %s; bots alive %d" % [_free(), t, Game.story.active, Game.story.finished,
		get_tree().get_nodes_in_group("bots").filter(func(b): return not b.get("dead")).size()])
	if not _free(): _row("NOT in free roam: use --auto-continue and a finished save"); get_tree().quit(); return
	await _wait(8.0)
	P = P495.new(); P.J = J; add_child(P)
	if _on("pads"): _pads("on load")
	for id in ["sprint", "courier", "stamps"]: if _on(id): await _job(id)
	if _on("cams"): await _cams()
	if _on("pads"): _pads("after the runs")
	if _on("miss"): await _miss()
	if _on("slow"): await _slow()
	if _on("ping"): await _ping()
	if _on("crowd"): await _crowd()
	if _on("air"): await _air()
	_row("done")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _pads(when: String) -> void:
	for id in J.pads:
		var pd: Dictionary = J.pads[id]
		var green: bool = pd.face.material_override == J.mats.pad_done
		var near := get_tree().get_nodes_in_group("bots").filter(func(b): return (b as Node3D).global_position.distance_to(pd.pos) < 25.0 and not b.get("dead")).size()
		if id == "sprint": _row("stamps %s: record %s, arrows up %d of 5" % [when, J.record("stamps"), J.plates.filter(func(p): return p.arrow.visible).size()])
		_row("pad %s %s: record %s, drawn %s%s, can start %s, bots near %d" % [id, when, J.record(id), "done" if green else "to do",
			"" if green == bool(J.record(id).get("done", false)) else "  <-- WRONG", J._can_start(), near])

func _job(id: String) -> void:
	var sk: Array = {sprint = ["keen", 0.25, 0.9], courier = ["keen", 0.15], stamps = ["keen", 0.2]}[id]
	var d = Game.data.get("side_jobs", {})
	if d is Dictionary: d.erase(id)
	Game.data.collected.erase("skyharbor:washer:job_" + id)
	for n in 2:
		var s0 := Game.nuts(); var w0 := Game.is_collected("washer", "job_" + id)
		ev.clear(); J.result = {}
		match id:
			"sprint": await P._sprint(sk)
			"courier": await P._courier(sk)
			"stamps": await P._stamps(sk)
		await _wait(2.0)
		_row("%s run %d: record %s, sprockets +%d, washer %s -> %s" % [id, n + 1, J.record(id), Game.nuts() - s0, w0, Game.is_collected("washer", "job_" + id)])
		for x in ev: _row("      " + x)

func _cams() -> void:
	var d = Game.data.get("side_jobs", {})
	if d is Dictionary: d.erase("cams"); d["cams_hit"] = []
	Game.data.collected.erase("skyharbor:washer:job_cams")
	J.reload_from_save()
	for c in J.cams:
		c.dead = false
	var s0 := Game.nuts()
	ev.clear()
	for c in J.cams:
		J._tp(c.global_position + Vector3(0, 0.3, 1.2), PI)
		await _wait(0.4)
		c.damage(3.0, c.center(), Vector3.FORWARD)
		await _wait(2.5)
	await _wait(4.0)
	_row("cams: record %s, sprockets +%d (12 pickups + 10 for the job = 220), washer %s" % [J.record("cams"), Game.nuts() - s0, Game.is_collected("washer", "job_cams")])
	for x in ev: _row("      " + x)

func _spots() -> Dictionary:
	var o := {}
	for id in J.pads: o["pad " + id] = J.pads[id].pos
	for i in J.plates.size(): o["stamp %d" % i] = J.plates[i].pos
	return o

func _crowd() -> void:
	var cr: Node = Game.level.get_node_or_null("Panic/Crowd")
	if cr == null: _row("crowd: none"); return
	var o := _spots()
	for k in o:
		J._tp((o[k] as Vector3) + Vector3(5, 0.2, 0), 0.0)
		var on := {}; var still := 0.0
		var e := t + 8.0
		while t < e:
			var any := false
			for p in cr.people:
				if not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
				var q: Vector3 = (p.node as Node3D).global_position
				if Vector2(q.x - o[k].x, q.z - o[k].z).length() < 1.4 and absf(q.y - o[k].y) < 1.5: on[p.node.get_instance_id()] = String(p.get("state", "")) + "/" + String(p.get("role", "")); any = true
			if any: still += 1.0 / 60.0
			await get_tree().physics_frame
		_row("crowd %s: %d people on it in 8 s, taken %.1f s %s" % [k, on.size(), still, on.values()])

func _air() -> void:
	var tr: Node = Game.level.get_node_or_null("Panic/Traffic")
	if tr == null: _row("air: none"); return
	var lines := { sprint = J.lay.sprint.rings.map(func(r): return r.pos), courier = J.lay.courier.path }
	var best := {}
	var e := t + 90.0
	while t < e:
		for s in tr.ships:
			var n: Node3D = s.node
			if not n.visible: continue
			for id in lines:
				var pts: Array = lines[id]
				for i in pts.size() - 1:
					var c := Geometry3D.get_closest_point_to_segment(n.global_position, pts[i], pts[i + 1])
					var dd := c.distance_to(n.global_position)
					if dd < float(best.get(id, [INF])[0]): best[id] = [dd, n.name, n.global_position.snapped(Vector3.ONE)]
		await get_tree().physics_frame
	_row("air: nearest ship to each course in 90 s: %s" % best)

func _miss() -> void:
	ev.clear(); J.result = {}
	if not await P._go("sprint", J.lay.sprint.yaw): return
	J._tp(Vector3(0, 0.2, 90), PI)
	var t0 := t; var seen := []
	while not J.run.is_empty() and t - t0 < 25.0:
		var s: String = J.J495.status(J, J._status_line())
		if not s in seen: seen.append(s)
		await get_tree().physics_frame
	await _wait(0.3)
	_row("miss: lines %s; ended after %.1f s: %s | %s" % [seen, t - t0 - 0.3, J.result.get("title", "-"), J.result.get("sub", "-")])
	ev.clear(); J.result = {}

func _slow() -> void:
	J._tp((J.lay.courier.pad as Vector3) + Vector3(0, 0, 4), 0.0); await _wait(1.0)
	if not await P._go("courier", J.lay.courier.yaw): return
	J._tp((J.lay.courier.pad as Vector3) + Vector3(-5, 0, 0), J.lay.courier.yaw)
	var t0 := t
	while not J.run.is_empty() and t - t0 < 25.0: await get_tree().physics_frame
	await _wait(0.2)
	_row("slow: at %s, ended after %.1f s: %s | %s" % [Game.player.global_position.snapped(Vector3.ONE), t - t0 - 0.2, J.result.get("title", "-"), J.result.get("sub", "-")])

func _ping() -> void:
	var r245 = preload("res://scripts/level/roam245/roam245.gd")
	var spot := Vector3.INF     # somewhere with no find inside the Ping's own 30 m, so that a Ping would lay a trail
	for x in range(-150, 151, 15):
		for z in range(-150, 241, 15):
			if spot == Vector3.INF and r245.find_target(Vector3(x, 4, z)) != null: spot = Vector3(x, 4, z)
	_row("ping: spot %s" % spot)
	if spot != Vector3.INF:
		for on in [false, true]:
			J.run = { id = "stamps", phase = "go", t = 1.0, lit = 0 } if on else {}
			Game.player.global_position = spot
			_row("ping, job running %s: a trail would be laid %s" % [on, r245.trail_ok()])
	J._abort("")
	_row("courier drone pinned by Ping: %s (gold won %s)" % [J.drone.is_in_group("ping_reveal"), J.record("courier").get("gold", false)])
