extends Node
## roam245 probe (`--roam245-probe[=out]`): free roam after the level, area by area. Starts once the level is done and Vesk is
## free (3 s after the outro ends, or 3 s after a Continue of a finished save), then for each area puts Vesk on the floor near
## the area's story zone, waits DWELL s and records what he meets:
##   music       the track (expects the area's calm theme)
##   panic       liberation's own leftovers there: fires, flames, low lamps, wrecked stalls; people not liberated, running
##               people, dropped luggage still lying about
##   bots        live bots within 80 m; crew barricades within 40 m; force-field gates still shut anywhere
##   jobs        side jobs whose pad / start is in the area: enabled, done, can start now
##   finds       washers / pages left in the area (and in all), whether a Ping now lays a trail (it follows the objective)
##   alarms      the yard's alarm work lights flashing, panic sirens / PA / crowd barks, the objective text
##   lines       every voice line heard while there
## The Ping goes out at the end of the dwell and the dots are counted once its route search is done (small490).
## Run: Continue  `--auto-continue --save=<finished save> --roam245-probe=out`  (~2 min headless)
##      live      `--no-title --enemy-test=zone --story-from=yard --et-bot --et-kill --et-god --et-stay --save=X --roam245-probe=out`
## Prints "[roam245]" rows and a per-area summary, writes them to out, quits.
const DWELL := 10.0
const AREAS := [["junkyard", "junkyard"], ["plaza", "plaza"], ["docks", "docks"], ["terrace", "terrace"], ["gardens", "gardens"],
	["mast", "mast"], ["yard", "yard"]]   # [area, story zone near it]

var out := ""
var rows: Array = []
var t := 0.0
var _start := -1.0
var _i := -1
var _at := 0.0
var _lines: Array = []
var _sum: Array = []
var _outro_end := -1.0
var _cont := false
var _ping_at := -1.0      # small490: when this area's Ping went out (its trail is searched on a worker thread)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam245-probe="): out = a.substr(16)
	Game.cutscene_finished.connect(func(id): if id == "outro": _start = t + 3.0)
	Game.progress_restored.connect(func(_z): if Game.is_complete("yard"): _cont = true; _start = t + 3.0)
	Game.level_complete.connect(func(_id): if OS.get_cmdline_user_args().has("--no-cutscenes"): _start = t + 8.0)
	Snd.line_started.connect(func(id, sp, _tx): if _i >= 0: _lines.append("%s(%s)" % [id, sp]))

func _row(s: String) -> void:
	rows.append(s); print("[roam245] ", s)

func _zone(id: String) -> Dictionary:
	for z in Game.story.zones: if z.id == id: return z
	return {}

func _floor_spot(z: Dictionary) -> Vector3:
	var r: Rect2 = z.rect
	var y := float(z.get("y", 0.0))
	var ss := Game.main.get_world_3d().direct_space_state
	for k in 12:
		var c := r.get_center() + Vector2(cos(k * 2.4), sin(k * 2.4)) * (0.0 if k == 0 else minf(r.size.x, r.size.y) * 0.08 * k)
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, y + 8.0, c.y), Vector3(c.x, y - 3.0, c.y)); q.collision_mask = 1
		var hit := ss.intersect_ray(q)
		if not hit.is_empty() and hit.normal.y > 0.8: return hit.position + Vector3(0, 0.3, 0)
	return Vector3(r.get_center().x, y + 0.5, r.get_center().y)

func _process(dt: float) -> void:
	t += dt
	if _start < 0.0 or t < _start: return
	if _i < 0:
		_i = 0; _row("free roam (%s) at %.1f s; objective: %s" % ["Continue" if _cont else "after the outro", t, Game.hud.get("obj_text") if Game.hud else "?"])
		_global()
		_go(); return
	if t - _at < DWELL: return
	# small490: Ping at the end of the dwell, then wait for ping273's threaded search to lay the trail (dodger_ping's
	# `pend` empties; it gives up by itself after 6 s) before counting dots. Counting in the frame of try_ping()
	# always read 0 dots and so a false "no trail" (health487 issue 3).
	var ping: Node = Game.main.get_node_or_null("DodgerPing")
	if ping and ping.has_method("try_ping"):
		if _ping_at < 0.0:
			ping.set("charge", ping.get("MAX")); ping.call("try_ping"); _ping_at = t
			return
		if not (ping.get("pend") as Dictionary).is_empty() and t - _ping_at < 8.0: return
	_record(AREAS[_i][0])
	_i += 1
	if _i >= AREAS.size(): _finish(); get_tree().quit(); return
	_go()

func _go() -> void:
	var z := _zone(AREAS[_i][1])
	if z.is_empty(): _at = t - DWELL; return
	var p := _floor_spot(z)
	Game.player.global_position = p; Game.player.velocity = Vector3.ZERO
	_at = t; _lines.clear(); _ping_at = -1.0

func _global() -> void:
	var L = Game.level
	var shut: Array = []
	for id in L.gates: if is_instance_valid(L.gates[id]): shut.append(id)
	_row("gates still shut: %s" % [shut])
	var jobs: Node = Game.main.get_node_or_null("SideJobs")
	if jobs:
		var lst: Array = []
		for j in jobs.JOBS:
			var id: String = j.id if j is Dictionary else str(j)
			if jobs.has_method("enabled") and not jobs.enabled(id): continue
			var sv: Dictionary = (Game.data.get("side_jobs") if Game.data.get("side_jobs") is Dictionary else {}).get(id, {})
			lst.append("%s done %s" % [id, sv.get("done", false)])
		_row("side jobs: %s; can start now %s" % [", ".join(lst), jobs.call("_can_start") if jobs.has_method("_can_start") else "?"])
	var col: Node = Game.main.get_node_or_null("Collectibles")
	for k in ["washer", "page"]:
		var c = col.call("_count", k) if col and col.has_method("_count") else Vector2i(-1, -1)
		_row("%s found %d / %d" % [k, c.x, c.y])
	var ping: Node = Game.main.get_node_or_null("DodgerPing")
	var obj = ping.call("_objective") if ping and ping.has_method("_objective") else null
	_row("ping trail target (the objective): %s" % [obj])
	var rs: Node = Game.main.get_node_or_null("RouteSkirmish")
	if rs: _row("route skirmishes: active %s" % [rs.get("active")])

func _record(a: String) -> void:
	var L = Game.level
	var pp: Vector3 = Game.player.global_position
	var issues: Array = []
	# music
	var tr: String = Snd.track
	var mus_ok := tr.ends_with("_calm") or tr == "shop"
	if not mus_ok: issues.append("music " + tr)
	# liberation state
	var lib: Node = Game.main.get_node_or_null("Liberation")
	var st: Dictionary = lib.call("_state", a) if lib and lib.has_method("_state") else {}
	if not st.is_empty():
		if int(st.fires) + int(st.flames) > 0: issues.append("fires %d flames %d" % [st.fires, st.flames])
		if int(st.lamps_low) > 0: issues.append("lamps low %d" % st.lamps_low)
		if int(st.wrecks) > 0: issues.append("wrecks %d" % st.wrecks)
		if not bool(st.lib): issues.append("not liberated")
	# crowd
	var cr: Node = L.get_node_or_null("Panic/Crowd")
	var n := 0; var nlib := 0; var run := 0; var lug := 0
	var roles := {}
	if cr:
		for p in cr.get("people"):
			var nd = p.get("node")
			if not is_instance_valid(nd) or not (nd as Node3D).visible: continue
			if ((nd as Node3D).global_position - pp).length() > 45.0: continue
			n += 1
			if not p.get("lib", false):
				nlib += 1
				var k := "%s/%s/%s" % [p.get("role", "?"), p.get("state", "?"), p.get("clip", p.get("anim", "?"))]
				roles[k] = int(roles.get(k, 0)) + 1
			if float(p.get("speed", 0.0)) > 4.0: run += 1
			var lg = p.get("luggage")
			if lg != null and is_instance_valid(lg) and (lg as Node3D).is_visible_in_tree(): lug += 1
	if run > 0: issues.append("%d running" % run)
	# bots / barricades
	var bots := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not b.get("dead") and ((b as Node3D).global_position - pp).length() < 80.0: bots += 1
	if bots > 0: issues.append("%d live bots" % bots)
	var bar := 0
	for b in get_tree().get_nodes_in_group("barricade"):
		if is_instance_valid(b) and ((b as Node3D).global_position - pp).length() < 40.0: bar += 1
	if bar > 0: issues.append("%d crew barricades" % bar)
	# yard alarms
	var yl: Node = L.find_child("YardLife", true, false)
	if a == "yard" and yl and bool(yl.get("boss_on")): issues.append("yard alarm (boss_on)")
	# a Ping here: does it lead anywhere?
	var ping: Node = Game.main.get_node_or_null("DodgerPing")
	var dots := -1
	var left := 0
	var near := INF
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col:
		for it in col.items:
			var nd = it.get("node")
			if nd is Node3D and is_instance_valid(nd) and (nd as Node3D).is_inside_tree() and (nd as Node3D).visible:
				left += 1; near = minf(near, (nd as Node3D).global_position.distance_to(pp))
	if ping and ping.has_method("try_ping"):
		dots = (ping.get("trail") as Array).filter(func(m): return is_instance_valid(m) and m.visible).size()
	var pinned: int = (ping.get("reveals") as Array).filter(func(r): return r.icon != "sprocket").size() if ping else 0     # roam495: finds and job pads are pinned too
	if left > 0 and near > 30.0 and dots <= 0 and pinned == 0: issues.append("ping: nothing pinned, no trail (nearest find %.0f m)" % near)
	# lines heard
	var stale: Array = _lines.filter(func(x): return String(x).begins_with("panic_") or String(x).begins_with("yard_pa") or String(x).contains("arrive"))
	if stale.size() > 0: issues.append("lines " + ", ".join(stale))
	var line := "%-9s finds out %d (nearest %.0f m), ping trail dots %d | music %-22s people %2d (not freed %d, running %d, luggage %d)  bots %d  barricades %d  lines %s  -> %s" % [a, left, near, dots, tr, n, nlib, run, lug,
		bots, bar, _lines, "OK" if issues.is_empty() else "ISSUES: " + "; ".join(issues)]
	_row(line)
	if not roles.is_empty(): _row("          not freed: %s" % [roles])
	_sum.append([a, issues])

func _finish() -> void:
	var bad := _sum.filter(func(x): return not (x[1] as Array).is_empty()).size()
	_row("summary: %d / %d areas with issues" % [bad, _sum.size()])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
