extends Node
## jobs251 probe (`--jobs251-probe[=out]`, with --no-title --no-cutscenes --no-capture --save=<scratch>; bots ON so the route
## skirmishes can fire, a fresh save so no area is done). Plays each level 1 side job the way a player meets it and logs what
## the player gets: lines, toasts, sounds, the HUD card, the result card.
##   approach   from ~20 m out on the floor, walk at the giver (pad / Mabbet / first stamp): intro line? seconds until it starts
##   start      step on the pad (stamps: slam the first stamp): countdown, beeps, GO, the card's status line
##   idle fail  after GO do nothing: how the run ends (reason, seconds), the fail card and sound
##   retry      stay put after the fail 3 s (does the pad restart? is the player told what to do?), then step off and back on
##   finish     the challenge-test runner finishes it: result card, stinger, toast, sprockets, washer (+ its sound / HUD pop)
##   leave      start, GO, then walk away from the course in steps: where and how it is called off
##   fight      start, GO, then step onto a route skirmish's route (courier: the Mast cableway station on its finish line;
##              the others: the nearest skirmish route): does a fight start on top of the job?
##   busy start a route skirmish is running near a pad: can a job start in the middle of that fight?
## Prints "[jobs251]" rows, writes them to out, quits.

var out := ""
var rows: Array = []
var J: Node
var ev: Array = []          # events since the mark: [t, kind, text]
var t := 0.0
var _seen := {}
var _toasts := {}
var _sub := ""
var _res_t := 0.0
var _card_pending := false
var ways := {}          # pad id -> bearings (deg) a walk-on reaches it from

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--jobs251-probe="): out = a.substr(16)
	process_priority = 300
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[jobs251] ", s)

func _process(dt: float) -> void:
	t += dt
	# sounds: a pool player that just started
	if Engine.has_singleton("Snd") or get_node_or_null("/root/Snd"):
		var snd: Node = get_node("/root/Snd")
		for pl in (snd.get("pool") as Array) + (snd.get("pool3") as Array):
			if not is_instance_valid(pl): continue
			var playing: bool = pl.playing and pl.get_playback_position() < 0.12
			var id: int = pl.get_instance_id()
			if playing and not _seen.get(id, false): ev.append([t, "snd", String(pl.get_meta("n", "?"))])
			_seen[id] = playing
	var hud: Node = Game.hud
	if hud:
		var box = hud.get("toast_box")
		if box is Node:
			for c in (box as Node).get_children():
				if c.has_meta("d") and not _toasts.has(c.get_instance_id()):
					_toasts[c.get_instance_id()] = true
					var d: Dictionary = c.get_meta("d"); ev.append([t, "toast", "%s | %s" % [d.title, d.sub]])
		var s := String(hud.get("sub_text"))
		if s != _sub and s != "": ev.append([t, "line", s.left(70)])
		_sub = s
	if J and not (J.get("result") as Dictionary).is_empty():
		var rt := float(J.result.get("t", 0.0))
		if rt > _res_t + 0.01: _card_pending = true
		elif _card_pending and rt < 3.45:   # a moment after it shows (jobs251 rewrites its second line on the next tick)
			_card_pending = false
			ev.append([t, "card", "%s | %s" % [J.result.title, J.result.sub]])
		_res_t = rt

func _mark() -> float:
	ev.clear(); return t

func _evs(kinds := ["snd", "toast", "line", "card"], skip := ["step_", "land", "jump", "dash", "melee", "swing", "whoosh", "foot", "grind", "rail", "cloth", "ui_", "hook"]) -> String:
	var o := []
	for e in ev:
		if not (e[1] in kinds): continue
		if e[1] == "snd" and skip.any(func(x): return String(e[2]).begins_with(x)): continue
		o.append("%s %s" % [e[1], e[2]])
	return "; ".join(o) if not o.is_empty() else "(nothing)"

func _wait(s: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s): return

func _rel() -> void:
	for a in ["move_forward", "jump", "hook", "dash", "melee", "move_left", "move_right", "move_back"]: Input.action_release(a)

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p - Vector3(0, 12, 0)); q.collision_mask = 1
	q.exclude = [Game.player.get_rid()]
	var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return (h.position as Vector3) + Vector3(0, 0.1, 0) if h else p

## walk at a point (camera yaw follows) until within r or the time is up
func _walk_to(to: Vector3, r: float, limit: float) -> bool:
	var t0 := t
	Input.action_press("move_forward")
	while t - t0 < limit:
		var p: Vector3 = Game.player.global_position
		var d := Vector2(to.x - p.x, to.z - p.z)
		if d.length() < r: break
		Game.cam.yaw = atan2(d.x, d.y)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var p2: Vector3 = Game.player.global_position
	return Vector2(to.x - p2.x, to.z - p2.z).length() < r

## a floor spot ~dist m from c with a clear walk to it (12 bearings)
func _out_from(c: Vector3, dist: float) -> Vector3:
	var ss := Game.main.get_world_3d().direct_space_state
	for k in 12:
		var a := TAU * k / 12.0
		var e := c + Vector3(sin(a) * dist, 0, cos(a) * dist)
		var f := _floor(e)
		if absf(f.y - c.y) > 1.0: continue
		var pq := PhysicsPointQueryParameters3D.new(); pq.position = f + Vector3(0, 0.9, 0); pq.exclude = [Game.player.get_rid()]
		if not ss.intersect_point(pq, 1).is_empty(): continue   # inside a wall
		var q := PhysicsRayQueryParameters3D.create(f + Vector3(0, 1.0, 0), c + Vector3(0, 1.0, 0)); q.exclude = [Game.player.get_rid()]
		if ss.intersect_ray(q).is_empty(): return f
	return _floor(c + Vector3(dist, 0, 0))

func _giver(id: String) -> Vector3:
	match id:
		"cams": return J.lay.cams.npc
		"stamps": return J.plates[0].pos
	return J.pads[id].pos

func _run() -> void:
	await _wait(3.0)
	J = Game.main.get_node_or_null("SideJobs")
	while J and (J.get("root") == null or (J.get("plates") as Array).is_empty()):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if J == null or J.get("off"): _row("no side jobs"); _done(); return
	var ids: Array = J.active().map(func(j): return j.id)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--jobs251-only="): ids = Array(a.substr(15).split(","))
	_row("active jobs %s (catalogue %d, gallery %s)" % [ids, J.JOBS.size(), "on" if J.enabled("gallery") else "off"])
	for id in ids:
		await _approach(id)
		if id == "cams": await _cams(); continue
		if id != "stamps": await _pad_ways(id)
		await _start_and_fail(id)
		await _leave(id)
		await _fight(id)
		await _busy(id)
		await _finish(id)
	_done()

func _tp(p: Vector3, yaw := 0.0) -> void:
	_rel()
	J.call("_tp", p, yaw)

# ---------------------------------------------------------------- approach
func _approach(id: String) -> void:
	var g := _giver(id)
	var s := _out_from(g, 20.0)
	_tp(s, 0.0)
	await _wait(10.0)   # a quiet spell first (the teaching director spaces its moments 9 s apart)
	var t0 := _mark()
	var ok := await _walk_to(g, 3.0, 10.0)
	await _wait(12.0)
	var said: bool = Game.data.collected.get("hint:job_" + id, false)
	var first_line := -1.0
	for e in ev: if e[1] == "line" or (e[1] == "snd" and String(e[2]).begins_with("v:")): first_line = e[0] - t0; break
	_row("%-8s approach: walked 20 m to the %s (%s), intro line %s%s | %s" % [id, "pad" if J.pads.has(id) else "giver", "there" if ok else "stuck",
		"heard" if said else "NOT heard", (" after %.1f s" % first_line) if first_line >= 0.0 else "", _evs(["line", "toast"])])

## walk onto the pad from 8 bearings (3.5 m out, on the floor): which ways in reach it, and where the others stop
func _pad_ways(id: String) -> void:
	var pad: Vector3 = J.pads[id].pos
	var got := []; var stuck := []
	for k in 8:
		var a := TAU * k / 8.0
		var s := _floor(pad + Vector3(sin(a) * 3.5, 0, cos(a) * 3.5))
		if absf(s.y - pad.y) > 1.5: stuck.append("%d:no floor" % int(rad_to_deg(a))); continue
		_tp(s, 0.0)
		await _wait(0.3)
		var ok := await _walk_to(pad, 0.7, 2.5)
		var pp: Vector3 = Game.player.global_position
		if ok: got.append(int(rad_to_deg(a)))
		else:
			var what := ""
			for hy in [0.3, 0.9]:
				var q := PhysicsRayQueryParameters3D.create(pp + Vector3(0, hy, 0), Vector3(pad.x, pp.y + hy, pad.z)); q.exclude = [Game.player.get_rid()]
				var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
				if h: what += " h%.1f %s @%s" % [hy, String((h.collider as Node).get_path()).right(60), (h.position as Vector3).snapped(Vector3.ONE * 0.1)]
			stuck.append("%d:%.1fm y%+.1f%s" % [int(rad_to_deg(a)), Vector2(pp.x - pad.x, pp.z - pad.z).length(), pp.y - pad.y, what])
		if not (J.run as Dictionary).is_empty(): J.call("_abort", "")
		J.pads[id].armed = true
		await _wait(0.2)
	ways[id] = got
	_row("%-8s pad ways in: %d/8 reach it %s | stopped short: %s" % [id, got.size(), got, stuck])
	await _wait(1.0)

# ---------------------------------------------------------------- start, idle fail, retry
func _on_pad(id: String) -> void:
	var pad: Vector3 = J.pads[id].pos
	var yaw: float = deg_to_rad(float((ways.get(id, [0]) as Array)[0])) if not (ways.get(id, []) as Array).is_empty() else float(J.lay[id].yaw)
	_tp(_floor(pad + Vector3(sin(yaw), 0, cos(yaw)) * 2.9), 0.0)   # just off it on a side a walk-on works from, then a step on
	await _wait(0.3)
	await _walk_to(pad, 0.6, 2.0)

func _start_and_fail(id: String) -> void:
	var t0 := _mark()
	if id == "stamps":
		await _slam(J.plates[0].pos)
	else:
		await _on_pad(id)
	var started: bool = not (J.run as Dictionary).is_empty()
	var why := ""
	if not started and id != "stamps":
		var pp: Vector3 = Game.player.global_position; var pd: Vector3 = J.pads[id].pos
		why = " (%.1f m from the pad, grounded %s, story fight/set piece on %s, input locked %s)" % [Vector2(pp.x - pd.x, pp.z - pd.z).length(), Game.player.get("grounded"),
			Game.story.get("active") if Game.story else "-", Game.input_locked]
	var go_t := -1.0
	var t1 := t
	while t - t1 < 6.0 and not (J.run as Dictionary).is_empty():
		if J.run.phase == "go": go_t = t - t0; break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var status: String = J.call("_status_line") if not (J.run as Dictionary).is_empty() else "-"
	_row("%-8s start: %s, GO %s | card: %s | %s" % [id, "run started" if started else "NO START" + why, ("at %.1f s" % go_t) if go_t >= 0.0 else "-", status, _evs(["snd"])])
	# idle: do nothing until it ends
	var t2 := _mark()
	while not (J.run as Dictionary).is_empty() and t - t2 < 40.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _wait(0.4)
	_row("%-8s idle fail: ended after %.1f s | %s" % [id, t - t2, _evs()])
	# retry: stay put 3 s
	_mark()
	await _wait(3.0)
	var re1: bool = not (J.run as Dictionary).is_empty()
	var on_pad := id != "stamps" and Game.player.global_position.distance_to(J.pads[id].pos) < 1.6
	if re1: J.call("_abort", ""); await _wait(0.3)
	# then step off and back on (stamps: slam a stamp again)
	var re2 := false
	if id == "stamps": await _slam(J.plates[1].pos); re2 = not (J.run as Dictionary).is_empty()
	else:
		var pad: Vector3 = J.pads[id].pos
		var yw: float = deg_to_rad(float((ways.get(id, [0]) as Array)[0])) if not (ways.get(id, []) as Array).is_empty() else float(J.lay[id].yaw)
		await _walk_to(_floor(pad + Vector3(sin(yw), 0, cos(yw)) * 3.2), 0.6, 2.5)
		await _wait(0.2)
		await _walk_to(pad, 0.6, 2.0)
		await _wait(0.4)
		re2 = not (J.run as Dictionary).is_empty()
	_row("%-8s retry: %s 3 s after the fail: %s; step off and back on: %s" % [id, "standing on the pad" if on_pad else "standing", "restarted" if re1 else "nothing (pad not re-armed)",
		"restarts" if re2 else "NO RESTART"])
	if not (J.run as Dictionary).is_empty(): J.call("_abort", ""); await _wait(0.3)

func _slam(p: Vector3) -> void:
	_tp(p, 0.0)
	await _wait(0.3)
	Input.action_press("jump"); await _wait(0.3); Input.action_release("jump"); await _wait(0.06)
	Input.action_press("jump"); await _wait(0.14); Input.action_release("jump"); await _wait(0.3)
	Input.action_press("melee"); await get_tree().physics_frame; await get_tree().physics_frame; Input.action_release("melee")
	var t0 := t
	while not Game.player.get("grounded") and t - t0 < 2.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _wait(0.3)

# ---------------------------------------------------------------- leave mid-job
func _leave(id: String) -> void:
	if id == "stamps": await _slam(J.plates[0].pos)
	else:
		await _on_pad(id)
		var t1 := t
		while t - t1 < 6.0 and not (J.run as Dictionary).is_empty() and J.run.phase != "go":
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if (J.run as Dictionary).is_empty(): _row("%-8s leave: no run to leave" % id); return
	var c: Vector3 = Game.player.global_position
	var t0 := _mark()
	# walk straight away from the course (opposite the first gate / path / the other stamps), up to 25 s
	var away := Vector3(1, 0, 0)
	match id:
		"sprint": away = Vector3(1, 0, 0)   # sideways off the halt (behind the pad is the station wall)
		"courier": away = (c - (J.lay.courier.path[2] as Vector3)); away.y = 0
		"stamps": away = (c - (J.plates[2].pos as Vector3)); away.y = 0
	away = away.normalized()
	var how := "still running after 25 s"
	Input.action_press("move_forward")
	while t - t0 < 25.0:
		Game.cam.yaw = atan2(away.x, away.z)
		if (J.run as Dictionary).is_empty(): how = "called off after %.1f s, %.0f m away" % [t - t0, Game.player.global_position.distance_to(c)]; break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_rel()
	await _wait(0.4)
	if (J.run as Dictionary).is_empty() == false:
		how += " (%.0f m away)" % Game.player.global_position.distance_to(c); J.call("_abort", "")
	_row("%-8s leave: %s | %s" % [id, how, _evs(["card", "toast", "line"])])
	await _wait(0.5)

# ---------------------------------------------------------------- a route skirmish during / before a job
func _skirmish_rect(id: String) -> Array:
	var spot := "cableway" if id == "courier" else ("lantern" if id != "stamps" else "lantern")
	var RS: Node = Game.main.get_node_or_null("RouteSkirmish")
	if RS == null: return []
	var near := ""
	var nd := INF
	var g := _giver(id)
	for s in RS.SPOTS:
		var r: Rect2 = Game.level.islands.get(s.island, Rect2())
		if r.size.x <= 0.0: continue
		var d := r.get_center().distance_to(Vector2(g.x, g.z))
		if id == "courier" and s.id == "cableway": near = s.id; nd = d; break
		if d < nd: nd = d; near = s.id
	for s in RS.SPOTS:
		if s.id == near: return [s, Game.level.islands[s.island], nd]
	return []

func _fight(id: String) -> void:
	var RS: Node = Game.main.get_node_or_null("RouteSkirmish")
	var sk := _skirmish_rect(id)
	if RS == null or sk.is_empty(): _row("%-8s fight: no route skirmish system" % id); return
	var s: Dictionary = sk[0]; var r: Rect2 = sk[1]
	var d = Game.data.get("skirmishes", {})
	if d is Dictionary: d.erase(s.id)
	if id == "stamps": await _slam(J.plates[0].pos)
	else:
		await _on_pad(id)
		var t1 := t
		while t - t1 < 6.0 and not (J.run as Dictionary).is_empty() and J.run.phase != "go":
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if (J.run as Dictionary).is_empty(): _row("%-8s fight: no run" % id); return
	_mark()
	# the courier's finish line is the station deck: arrive there mid-race (the player takes the cable down); others: the nearest route
	var p := Vector3(r.get_center().x, float(s.y) + 0.1, r.get_center().y)
	_tp(_floor(p), 0.0)
	await _wait(1.6)
	var fight_on: bool = not (RS.active as Dictionary).is_empty()
	var job_on: bool = not (J.run as Dictionary).is_empty()
	_row("%-8s fight: stepped onto the %s route (%.0f m from the job) mid-run: skirmish %s, job %s | %s" % [id, s.id, sk[2],
		"STARTED on top of the job" if fight_on and job_on else ("started" if fight_on else "held"), "still running" if job_on else "over", _evs(["card", "toast", "line"])])
	if job_on: J.call("_abort", "")
	_clear_skirmish(RS)
	d = Game.data.get("skirmishes", {})
	if d is Dictionary: d[s.id] = true   # spent (the finish run must not meet it again)
	await _wait(0.5)

func _clear_skirmish(RS: Node) -> void:
	if (RS.active as Dictionary).is_empty(): return
	for b in RS.active.bots: if is_instance_valid(b) and not b.dead: b.die(true)
	RS.active = {}
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr: fr.set("in_fight", false)

func _busy(id: String) -> void:
	var RS: Node = Game.main.get_node_or_null("RouteSkirmish")
	if RS == null or id == "stamps": return
	# a fight going on right by the pad: spawn two rollers next to it as a skirmish would, then step on
	var pad: Vector3 = J.pads[id].pos
	var bots: Array = []
	var wy: float = deg_to_rad(float((ways.get(id, [0]) as Array)[0])) if not (ways.get(id, []) as Array).is_empty() else 0.0
	for k in 2:
		var at := _floor(pad + Vector3(sin(wy + (k - 0.5) * 0.6), 0, cos(wy + (k - 0.5) * 0.6)) * 6.0)
		var b: Node3D = Game.main.spawn_bot("roller", at, Rect2(pad.x - 15, pad.z - 15, 30, 30))
		if b: bots.append(b)
	RS.active = { spot = { id = "probe", title = "PROBE" }, bots = bots, rect = Rect2(pad.x - 15, pad.z - 15, 30, 30) }
	await _wait(0.6)
	await _on_pad(id)
	await _wait(0.5)
	var started: bool = not (J.run as Dictionary).is_empty()
	var alive := bots.filter(func(b): return is_instance_valid(b) and not b.dead).size()
	_row("%-8s busy: two rollers by the pad (%d up, a fight on): job %s | %s" % [id, alive, "STARTED in the fight" if started else "held", _evs(["toast"])])
	if started: J.call("_abort", "")
	for b in bots: if is_instance_valid(b) and not b.dead: b.die(true)
	RS.active = {}
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr: fr.set("in_fight", false)
	await _wait(1.0)

# ---------------------------------------------------------------- finish (the challenge-test runners)
func _finish(id: String) -> void:
	var d = Game.data.get("side_jobs", {})
	if d is Dictionary: d.erase(id)
	Game.data.collected.erase("skyharbor:washer:job_" + id)
	var nuts0 := Game.nuts()
	if J.pads.has(id): J.pads[id].armed = true   # (the probe's own walk-ons may have left it waiting for a step off)
	J.test_on = true
	_mark()
	var ok := false
	match id:
		"sprint": ok = await J._test_sprint(true)
		"courier": ok = await J._test_courier()
		"stamps": ok = await J._test_stamps()
	J.auto = {}
	J.test_on = false
	_rel()
	await _wait(2.5)
	_row("%-8s finish: %s, record %s, sprockets %d -> %d, washer %s | %s" % [id, "cleared" if ok else "NOT cleared", J.record(id), nuts0, Game.nuts(),
		"got" if Game.is_collected("washer", "job_" + id) else "-", _evs()])

func _cams() -> void:
	var d = Game.data.get("side_jobs", {})
	if d is Dictionary: d.erase("cams"); d.erase("cams_hit")
	for c in J.cams:
		if c.dead:
			c.dead = false; c.add_to_group("targets")
	var nuts0 := Game.nuts()
	var lines := []
	var n := 0
	for c in J.cams:
		_mark()
		var from: Vector3 = c.center() + Vector3(0, 0, 4)
		_tp(_floor(c.global_position + Vector3(0, 0, 4)), PI)
		await _wait(0.3)
		Game.combat._hit(c, 3.0, c.center(), (c.center() - from).normalized(), "arc_lancer")
		await _wait(1.6)
		n += 1
		lines.append("cam %d: %s" % [n, _evs(["toast", "line", "card", "snd"])])
	await _wait(2.0)
	_row("cams     smash each: " + " || ".join(lines))
	_row("cams     finish: record %s, sprockets %d -> %d, washer %s" % [J.record("cams"), nuts0, Game.nuts(), "got" if Game.is_collected("washer", "job_cams") else "-"])

func _done() -> void:
	_row("done")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()
