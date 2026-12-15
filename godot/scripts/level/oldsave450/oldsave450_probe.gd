extends Node
## oldsave450 probe (dev): `--oldsave450-probe --oldsave450-orig=<old save .json> [--oldsave450-set=<settings .json>]
## [--oldsave450-tag=<name>]`, run WITHOUT --no-title (it presses Continue) and with --save=<name> pointing at a copy
## of the old save. Checks a save made by an older build, the way a player would meet it: the title offers Continue,
## the settings file read back, Continue lands on the saved checkpoint on solid floor with controls free, the story
## resumes at the first zone not done, every zone / find / washer / upgrade / wrench part / sprocket / nib of the old
## file is kept, the LEVEL PROGRESS page rows fit their totals and agree with the save, gates / rails / lift / arena
## doors match the cleared zones, and Vesk can walk (no soft-lock). One "[os450] CHECK <name> PASS|FAIL" line each,
## then "[os450] RESULT <tag> ..." and quit. Lives on the tree root.
const P39 := preload("res://scripts/systems/progress39.gd")
const Kit := preload("res://scripts/player/wrench_kit.gd")
const Upg := preload("res://scripts/systems/upgrades.gd")

var tag := "old"
var orig := {}
var want_set := {}
var fails: Array = []
var row := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--oldsave450-tag="): tag = a.get_slice("=", 1)
		if a.begins_with("--oldsave450-orig="): orig = _json(a.get_slice("=", 1))
		if a.begins_with("--oldsave450-set="): want_set = _json(a.get_slice("=", 1))
	_run.call_deferred()

static func _json(p: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	return d if d is Dictionary else {}

func _ok(name: String, ok: bool, extra := "") -> void:
	row[name] = "PASS" if ok else "FAIL"
	print("[os450] CHECK %s %s%s" % [name, "PASS" if ok else "FAIL", ("  (" + extra + ")") if extra != "" else ""])
	if not ok: fails.append(name)

func _menus() -> Node: return get_tree().root.find_child("Menus", true, false)

func _until(c: Callable, secs: float) -> bool:
	var t := 0.0     # game time
	while t < secs:
		if c.call(): return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return c.call()

func _playing() -> String:
	var c: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	return str(c.get("playing")) if c else ""

func _run() -> void:
	await _until(func(): return Game.level != null and Game.player != null and Game.story != null and _menus() != null and _menus().state == "title", 600.0)
	for i in 30: await get_tree().physics_frame
	var m := _menus()
	print("[os450] ---- %s: old file nuts %s, %d completed, %d collected, unlocked %s" % [tag, orig.get("nuts"), (orig.get("completed", {}) as Dictionary).size(),
		(orig.get("collected", {}) as Dictionary).size(), (orig.get("unlocked", {}) as Dictionary).keys()])
	# ---- settings
	var bad_set: Array = []
	for k in want_set:
		if not m.settings.has(k): continue      # a setting this build no longer has
		var a = m.settings[k]; var b = want_set[k]
		var same: bool = (absf(float(a) - float(b)) < 0.001) if (a is float or a is int) and (b is float or b is int) else str(a) == str(b)
		if not same: bad_set.append("%s %s -> %s" % [k, b, a])
	_ok("settings carried", want_set.is_empty() or bad_set.is_empty(), "%d keys; %s" % [want_set.size(), bad_set])
	# ---- title
	var line: String = m._title_info_text()
	_ok("title offers Continue", not m.continue_btn.disabled, line)
	# ---- Continue
	m._start(true)
	await _until(func(): return m.state != "title", 30.0)
	for i in 30: await get_tree().physics_frame
	if _playing() != "": await _until(func(): return _playing() == "", 300.0)
	var pl: CharacterBody3D = Game.player
	var landed := await _until(func(): return pl.is_on_floor() or bool(pl.get("grounded")), 8.0)
	var free := await _until(func(): return not Game.input_locked and not get_tree().paused and is_equal_approx(Engine.time_scale, 1.0), 20.0)
	var p := pl.global_position
	var near_cp := INF
	for c in Game.level.checkpoints: near_cp = minf(near_cp, (c.pos as Vector3).distance_to(p))
	var saved = orig.get("checkpoint_pos")
	var d_saved := -1.0
	if saved is Array and saved.size() == 3: d_saved = Vector3(float(saved[0]), float(saved[1]), float(saved[2])).distance_to(p)
	_ok("Continue lands on the saved checkpoint", landed and near_cp < 1.5 and (d_saved < 0.0 or d_saved < 2.5), "at %s, %.1f m from a checkpoint, %.1f m from the saved spot" % [p.snapped(Vector3.ONE * 0.1), near_cp, d_saved])
	# ---- story position
	var first := -1
	var zs: Array = Game.level.zones
	for i in zs.size(): if first < 0 and not Game.is_complete(zs[i].id): first = i
	var st: Node = Game.story
	var story_ok: bool = (first < 0 and (st.finished or st.index >= zs.size())) or st.index == first
	_ok("story resumes at the first zone not done", story_ok, "index %d (%s), first not done %d (%s)" % [st.index, st.current_id(), first, zs[first].id if first >= 0 else "all done"])
	# ---- nothing lost
	var lost: Array = []
	for k in ["completed", "collected", "unlocked"]:
		var o = orig.get(k, {})
		if o is Dictionary:
			for kk in o: if o[kk] and not (Game.data[k] as Dictionary).get(kk, false): lost.append("%s %s" % [k, kk])
	_ok("zones, finds, washers, upgrades kept", lost.is_empty(), str(lost))
	var nuts_ok: bool = Game.nuts() == int(orig.get("nuts", 0))
	var nib_have := int(Game.data.get("nibs", 0)) + int(Game.data.get("chrome_nibs", 0))
	var nib_old := int(orig.get("nibs", 0)) + int(orig.get("chrome_nibs", 0))
	_ok("sprockets and nibs kept", nuts_ok and nib_have == nib_old, "sprockets %d (file %s), nibs %d (file %d)" % [Game.nuts(), orig.get("nuts"), nib_have, nib_old])
	# ---- wrench parts / upgrades
	var parts_old: Array = Kit.PARTS.keys().filter(func(id): return (orig.get("unlocked", {}) as Dictionary).get(id, false))
	var parts_now: Array = Kit.PARTS.keys().filter(func(id): return Kit.owned(id))
	var kit: Dictionary = Kit.stats()
	_ok("wrench parts kept and fitted", parts_old.all(func(id): return parts_now.has(id)) and (parts_old.is_empty() or float(kit.cool) < float(Kit.BASE.cool)),
		"old %s now %s, swing %.2f s (base %.2f)" % [parts_old, parts_now, float(kit.cool), float(Kit.BASE.cool)])
	# ---- progress page
	var bad_rows: Array = []
	var rs: Array = P39.rows(m.progress_ctx())
	var fr := {}
	for r in rs:
		if int(r.get("total", 0)) > 0 and int(r.get("have", 0)) > int(r.total): bad_rows.append("%s %d/%d" % [r.get("title", r.kind), int(r.have), int(r.total)])
		if r.kind == "finds": fr = r
	var ft := 0; var fh := 0
	for a in m.FIND_AREAS:
		var ks: Array = []
		if m._area_finds_on(a): ks.append_array(a.keys)
		if a.has("more") and m._area_finds_on({ src = a.more_src }): ks.append_array(a.more)
		for k in ks:
			ft += 1
			if Game.data.collected.get(k, false): fh += 1
	if not fr.is_empty() and str(fr.get("count", "")) != "%d/%d" % [fh, ft]: bad_rows.append("finds row %s, save %d/%d" % [fr.get("count"), fh, ft])
	var zr := ""
	for r in rs: zr += "%s %s; " % [r.get("title", r.kind), r.get("count", "%s/%s" % [r.get("have"), r.get("total")])]
	_ok("progress page true", bad_rows.is_empty(), "%s %s" % [bad_rows, zr.left(400)])
	# ---- gates, rails, lift, arena doors
	var bad_g: Array = []
	var L: Node = Game.level
	for z in zs:
		var done := Game.is_complete(z.id)
		for g in z.get("open_gates", []):
			var shut: bool = (L.gates as Dictionary).has(g)
			if done == shut: bad_g.append("gate %s %s, %s %s" % [g, "shut" if shut else "open", z.id, "done" if done else "not done"])
		for r in z.get("unlock_rails", []):
			if int(r) < 0 or int(r) >= L.rails.size(): continue
			var lk := bool(L.rails[int(r)].get("locked", false))
			if done == lk: bad_g.append("rail %d %s, %s %s" % [int(r), "locked" if lk else "open", z.id, "done" if done else "not done"])
		for mv in z.get("power", []):
			for mo in L.movers: if mo.id == mv and done and not bool(mo.get("powered", true)): bad_g.append("lift %s unpowered, %s done" % [mv, z.id])
	var yl: Node = L.find_child("YardLife", true, false)
	var doors := ""
	if yl and yl.get("doors") is Array:
		for d in yl.doors:
			doors += "%s %.2f " % [d.id, float(d.open)]
			var g_open: bool = not (L.gates as Dictionary).has(d.id)
			if g_open and float(d.open) < 0.99: bad_g.append("arena door %s at %.2f with its field gone" % [d.id, float(d.open)])
	_ok("gates and doors match the save", bad_g.is_empty(), "%s doors: %s" % [bad_g, doors])
	# ---- no soft-lock: controls free, and he walks
	var p0 := pl.global_position
	Input.action_press("move_forward")
	for i in 60: await get_tree().physics_frame
	Input.action_release("move_forward")
	var moved := pl.global_position.distance_to(p0)
	if moved < 0.8:
		p0 = pl.global_position
		Input.action_press("move_back")
		for i in 60: await get_tree().physics_frame
		Input.action_release("move_back")
		moved = maxf(moved, pl.global_position.distance_to(p0))
	_ok("no soft-lock (controls free, he walks)", free and moved >= 0.8 and _playing() == "" and pl.global_position.y > -20.0,
		"locked %s paused %s walked %.1f m" % [Game.input_locked, get_tree().paused, moved])
	print("[os450] RESULT %s %s %s" % [tag, "ALL PASS" if fails.is_empty() else "FAILED", fails])
	print("[os450] ROW %s %s" % [tag, JSON.stringify(row)])
	get_tree().quit(0 if fails.is_empty() else 1)
