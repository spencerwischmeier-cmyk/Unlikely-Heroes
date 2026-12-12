extends Node
## prog288 probe (`--prog288-probe`, with --no-title --no-bots --no-cutscenes --save=prog288): drives the level's
## progress through a set of checkpoints and, at each one, reads every counter the player can see and compares it
## with the save data, the save file on disk and the world:
##   fresh  -> mid-story (some washers, finds, bots met, a part bought) -> after each zone (one more washer + find,
##   side jobs done / gold) -> after the boss -> free roam -> knockout -> Quit to Title (title line) -> Continue
##   -> an old save (list-typed collected, text wallet, the vault's old chrome_nibs, a gallery record) -> Continue.
## Screen values read: the LEVEL PROGRESS rows (progress39.rows with the menus' ctx), the pause card's where line,
## SIDE JOBS a/b, its stat tiles (from hud.collect_counts, as _draw_pause formats them), UPGRADES n/m, the bot file,
## the HUD wallet strip, the title's Continue line. Text fit: the progress rows' "fits" meta (page opened for real),
## the where line, the stat tiles and the UPGRADES label against the pause card. Writes one TSV row per checkpoint
## (user://prog288_<tag>.tsv, tag from --prog288-tag=) and prints "[prog288] MISMATCH ..." lines; quits at the end.
## Lives on the tree root so it survives Quit to Title's scene reload.

const P39 := preload("res://scripts/systems/progress39.gd")
const Jobs := preload("res://scripts/systems/side_jobs.gd")
const Upg := preload("res://scripts/systems/upgrades.gd")
const Kit := preload("res://scripts/player/wrench_kit.gd")
const S207 := preload("res://scripts/level/save207/save207.gd")
const P288 := preload("res://scripts/level/prog288/prog288.gd")

var tag := "run"
var rows_out: Array = []
var mism := 0
var _fit_fail := 0
var _find_order: Array = []
var _washer_order: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prog288-tag="): tag = a.substr(14)
	_run.call_deferred()

func _w(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func _menus() -> Node:
	return get_tree().root.find_child("Menus", true, false)

func _col() -> Node:
	return Game.main.get_node_or_null("Collectibles") if Game.main else null

func _jobs_node() -> Node:
	if Game.main == null: return null
	for c in Game.main.get_children():
		var s: Script = c.get_script()
		if s and s.resource_path.ends_with("side_jobs.gd"): return c
	return null

func _run() -> void:
	await _w(4.0)
	print("[prog288] probe start, save %s" % Game.SAVE_PATH)
	Game.reset_save(); Game.reset_data()
	var m := _menus()
	if m: m._start(false)
	await _w(2.0)
	_orders()
	await _snap("fresh")
	# ---- mid-story: junkyard + plaza freed, 3 washers, 2 finds, two bots met, a wrench part bought, a gripe step
	for zid in ["junkyard", "dodger_launch", "plaza"]: _free_zone(zid)
	for i in 3: _take_washer()
	for i in 2: _take_find()
	Game.data.collected["seen:roller"] = true; Game.data.collected["seen:hornet"] = true
	Game.add_nuts(2000); Game.unlock("torque_grip"); Game.add_nuts(-700)
	var col := _col()
	if col: col.add_gripe("return_to_sender")
	await _w(1.0)
	await _snap("mid-story")
	# ---- each later zone freed, with a washer and a find on the way; side jobs as they come
	var jn := _jobs_node()
	for zid in ["docks", "turbines", "terrace", "gardens", "mast", "yard_gate", "yard_row"]:
		_free_zone(zid)
		_take_washer(); _take_find()
		if zid == "turbines": _job_done(jn, "sprint", true)
		if zid == "terrace": _job_done(jn, "cams", false)
		if zid == "gardens":
			_job_done(jn, "courier", true)
			if col:
				for k in 20: col.add_gripe("return_to_sender")
		if zid == "mast": Game.data.collected["seen:crew"] = true
		await _w(0.8)
		await _snap("freed " + zid)
	# ---- the boss
	_free_zone("yard")
	Game.data.collected["seen:crane"] = true
	if Game.story: Game.story.finished = true; Game.story.active = false; Game.story.index = Game.story.zones.size()
	await _w(1.0)
	await _snap("after boss")
	# ---- free roam: the rest of the washers and finds, the last job
	while _take_washer(): pass
	while _take_find(): pass
	_job_done(jn, "stamps", true)
	await _w(1.0)
	await _snap("free roam")
	# ---- a knockout
	if Game.combat: Game.combat.hull = 1
	Game.player_downed.emit()
	await _w(3.5)
	await _snap("after KO")
	# ---- quit to title, then Continue
	m = _menus()
	var mem_before: Dictionary = (Game.data.collected as Dictionary).duplicate()
	var nibs_before := int(Game.data.get("nibs", 0))
	m._quit_to_title()
	await _w(5.0)
	m = _menus()
	var title_line: String = m._title_info_text() if m else ""
	print("[prog288] title line: %s" % title_line)
	m._start(true)
	await _w(3.0)
	var lost: Array = mem_before.keys().filter(func(k): return not (Game.data.collected as Dictionary).has(k))
	if not lost.is_empty() or int(Game.data.get("nibs", 0)) != nibs_before:
		mism += 1; print("[prog288] MISMATCH continue lost %d keys %s nibs %d -> %d" % [lost.size(), lost.slice(0, 6), nibs_before, int(Game.data.get("nibs", 0))])
	await _snap("continue", title_line)
	# ---- an old save
	m._quit_to_title()
	await _w(5.0)
	m = _menus()
	_write_old_save()
	title_line = m._title_info_text() if m else ""
	m._start(true)
	await _w(3.0)
	_orders()
	await _snap("old save", title_line)
	_write_tsv()
	print("[prog288] DONE %d checkpoints, %d mismatches, %d text-fit failures" % [rows_out.size(), mism, _fit_fail])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	get_tree().quit(0)

# ---------------------------------------------------------------- actions (through the game's own paths)
func _orders() -> void:
	_washer_order.clear(); _find_order.clear()
	var spots = Game.level.get("pickup_spots") if Game.level else []
	for s in spots:
		if s.kind == "washer" and not s.get("reward", false) and not s.has("lock"): _washer_order.append(s.id)
	var m := _menus()
	for a in m.FIND_AREAS:
		if m._area_finds_on(a): _find_order.append_array(a.keys)
		if a.has("more") and m._area_finds_on({ src = a.more_src }): _find_order.append_array(a.more)

func _take_washer() -> bool:
	var col := _col()
	while not _washer_order.is_empty():
		var id: String = _washer_order.pop_front()
		if Game.is_collected("washer", id): continue
		if col:
			for i in col.items.size():
				var it: Dictionary = col.items[i]
				if it.kind == "washer" and it.id == id:
					col._pickup(it); col.items.remove_at(i); return true
		print("[prog288] note: washer %s had no world pickup; collected directly" % id)
		Game.collect("washer", id); return true
	return false

func _take_find() -> bool:
	while not _find_order.is_empty():
		var k: String = _find_order.pop_front()
		if Game.data.collected.get(k, false): continue
		Game.data.collected[k] = true     # (the polish scripts write the key straight in, as here)
		return true
	return false

## frees every story zone up to and including zid, in story order (as playing through would)
func _free_zone(zid: String) -> void:
	var zs: Array = Game.level.zones if Game.level and "zones" in Game.level else []
	for i in zs.size():
		var z: Dictionary = zs[i]
		if not Game.is_complete(z.id):
			Game.complete(z.id); Game.zone_cleared.emit(z.id)
			if Game.story and Game.story.has_method("_apply_effects"): Game.story._apply_effects(z, true)
			if Game.story: Game.story.index = mini(i + 1, zs.size() - 1); Game.story.active = false
		if z.id == zid: break
	Game.save()

func _job_done(jn: Node, id: String, gold: bool) -> void:
	if not Jobs.enabled(id): return
	var r := Jobs.record(id).duplicate(); r["done"] = true
	if gold: r["gold"] = true
	Jobs._set_record(id, r)
	if jn: jn._pay(id, true, gold)
	elif gold: Game.collect("washer", "job_" + id)
	Game.save()

func _write_old_save() -> void:
	var d: Dictionary = _disk()     # (the save Quit to Title just wrote)
	var keys: Array = []
	for k in d.collected: keys.append(k)
	d["collected"] = keys.slice(0, keys.size() / 2)                 # an old list-typed collected, half the finds
	d["collected"].append("skyharbor:washer:job_gallery")           # the gallery's gold washer, from before gal191
	d["nuts"] = "1234"                                              # wallet as text
	d["chrome_nibs"] = 3                                            # the vault's nibs, kept apart in older builds
	d["nibs"] = 1
	var sj = d.get("side_jobs", {})
	if sj is Dictionary: sj["gallery"] = { done = true, gold = true, best = 12 }
	d.erase("gripes")
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d)); f.close()
	print("[prog288] wrote an old-style save (%d collected keys as a list, nuts \"1234\", chrome_nibs 3, gallery record)" % d.collected.size())

# ---------------------------------------------------------------- reading the screen and the truth
func _disk() -> Dictionary:
	var d = S207.read(Game.SAVE_PATH)
	return d if d is Dictionary else {}

func _snap(cp: String, title_line := "") -> void:
	var m := _menus()
	var spots = Game.level.get("pickup_spots") if Game.level else []
	var col := _col()
	var disk := _disk()
	var dcol: Dictionary = disk.get("collected", {})
	var lvl := str(Game.data.level)
	var out := { cp = cp }
	# ---- the progress page
	var rs: Array = P39.rows(m.progress_ctx())
	var row := {}
	for r in rs: row[r.kind + (":" + str(r.icon) if r.kind == "pickups" else "")] = r
	# ---- truth
	for kind in ["washer", "page"]:
		var have := 0; var tot := 0; var world := 0; var want_world := 0; var ondisk := 0
		for s in spots:
			if s.kind != kind: continue
			tot += 1
			var got: bool = Game.is_collected(kind, s.id)
			if got: have += 1
			if dcol.get("%s:%s:%s" % [lvl, kind, s.id], false): ondisk += 1
			if not got and not s.get("reward", false) and (not s.has("lock") or preload("res://scripts/level/gadget_locks.gd").is_open(s.lock)): want_world += 1
		if col:
			for it in col.items: if it.kind == kind and is_instance_valid(it.node): world += 1
		var stray := 0
		for k in Game.data.collected:
			var p := str(k).split(":")
			if p.size() == 3 and p[0] == lvl and p[1] == kind and not spots.any(func(s): return s.kind == kind and s.id == p[2]): stray += 1
		var pr: Dictionary = row.get("pickups:" + kind, {})
		var hud := _hud_count(kind)
		out[kind] = "%s|%d/%d hud %s tile %s disk %d world %d/%d%s" % [str(pr.get("count", "-")), have, tot, hud, _tile(kind), ondisk, world, want_world,
			(" stray %d" % stray) if stray else ""]
		_cmp(cp, kind + " page row", str(pr.get("count", "")), "%d/%d" % [have, tot])
		_cmp(cp, kind + " HUD strip", hud, "%d/%d" % [have, tot])
		_cmp(cp, kind + " pickups in the world", str(world), str(want_world))
		_cmp(cp, kind + " ticks saved", str(ondisk), str(have))
	# finds
	var fr: Dictionary = row.get("finds", {})
	var ft := 0; var fh := 0; var fd := 0
	for k in _all_find_keys(m):
		ft += 1
		if Game.data.collected.get(k, false): fh += 1
		if dcol.get(k, false): fd += 1
	var wl: Array = m._where_line()
	out["finds"] = "%s|%d/%d where '%s' disk %d" % [str(fr.get("count", "-")), fh, ft, wl[2], fd]
	_cmp(cp, "finds page row", str(fr.get("count", "")), "%d/%d" % [fh, ft])
	_cmp(cp, "finds where line", wl[2], "ALL FINDS %d/%d" % [fh, ft])
	_cmp(cp, "finds ticks saved", str(fd), str(fh))
	# gripe
	var gr: Dictionary = row.get("gripe", {})
	var gc: int = P39.gripe_count("return_to_sender")
	var gdone: bool = Game.is_collected("gripe", "return_to_sender")
	out["gripe"] = "%s|%d%s" % [str(gr.get("count", "-")), gc, " done" if gdone else ""]
	var goal := int(gr.get("total", 0))
	_cmp(cp, "gripe page row", str(gr.get("count", "")), "%d/%d" % [goal if gdone else mini(gc, goal), goal])
	# nibs
	var nr: Dictionary = row.get("nibs", {})
	var nibs := int(Game.data.get("nibs", 0))
	out["nibs"] = "%s|%d (chrome_nibs %d) hud %s tile %s disk %d" % [str(nr.get("count", "-")), nibs, int(Game.data.get("chrome_nibs", 0)), _hud_count("nib"), _tile("nib"), int(disk.get("nibs", 0))]
	_cmp(cp, "nibs page row", str(nr.get("count", "")), str(nibs))
	if nibs > 0: _cmp(cp, "nibs HUD strip", _hud_count("nib"), str(nibs))
	if _tile("nib") != "-": _cmp(cp, "nibs pause tile", _tile("nib"), str(nibs))
	# side jobs
	var jd: Vector2i = Jobs.done_count()
	var jt := 0; var jh := 0; var jdisk := 0
	for j in Jobs.JOBS:
		if not Jobs.enabled(j.id): continue
		jt += 1
		if Jobs.record(j.id).get("done", false): jh += 1
		var dj = disk.get("side_jobs", {})
		if dj is Dictionary and dj.get(j.id) is Dictionary and dj[j.id].get("done", false): jdisk += 1
	out["jobs"] = "%d/%d|%d/%d disk %d" % [jd.x, jd.y, jh, jt, jdisk]
	_cmp(cp, "side jobs pause", "%d/%d" % [jd.x, jd.y], "%d/%d" % [jh, jt])
	_cmp(cp, "side jobs ticks saved", str(jdisk), str(jh))
	# upgrades / wrench parts
	var parts := Kit.PARTS.keys().filter(func(id): return Kit.owned(id)).size()
	var owned_ids := Upg.ITEMS.keys().filter(func(id): return Game.has(id) and not Upg.is_off())
	out["upgrades"] = "UPGRADES %d/%d|%d, wrench parts %d" % [Upg.owned().size(), Upg.ITEMS.size(), owned_ids.size(), parts]
	# bot file
	var met := 0; var shown := 0; var mdisk := 0
	for b in m._bot_rows():
		shown += 1
		if m.bot_seen(b[0]): met += 1
		if dcol.get("seen:" + b[0], false): mdisk += 1
	out["bots"] = "%d met of %d rows|disk %d" % [met, shown, mdisk]
	_cmp(cp, "bot file met saved", str(mdisk), str(met))
	# zones and sprockets
	var zdone := 0; var ztot := 0
	if Game.level and "zones" in Game.level:
		for z in Game.level.zones:
			ztot += 1
			if Game.is_complete(z.id): zdone += 1
	out["zones"] = "%d/%d" % [zdone, ztot]
	var wallet_hud: int = int(Game.hud.get("nuts")) if Game.hud and Game.hud.get("nuts") != null else -1
	out["sprockets"] = "%d hud %d disk %d" % [Game.nuts(), wallet_hud, int(disk.get("nuts", -1))]
	if title_line != "": out["title"] = title_line
	# ---- text fit: the page for real, then the pause card's lines measured as drawn
	out["fit"] = await _fit(m)
	rows_out.append(out)
	print("[prog288] CP %s: %s" % [cp, JSON.stringify(out)])

func _all_find_keys(m: Node) -> Array:
	var ks: Array = []
	for a in m.FIND_AREAS:
		if m._area_finds_on(a): ks.append_array(a.keys)
		if a.has("more") and m._area_finds_on({ src = a.more_src }): ks.append_array(a.more)
	return ks

func _hud_count(kind: String) -> String:
	if Game.hud == null: return "-"
	for c in Game.hud.collect_counts:
		if c[0] == kind: return str(c[2]) if c[3] < 0 else "%d/%d" % [c[2], c[3]]
	return "-"

## the pause card tile's big text, as menus._draw_pause() formats it
func _tile(kind: String) -> String:
	if Game.hud == null: return "-"
	for k in Game.hud.collect_counts:
		if k[0] == kind: return str(P288.tile(k)[2])
	return "-"

func _cmp(cp: String, what: String, shown: String, truth: String) -> void:
	if shown == truth: return
	mism += 1
	print("[prog288] MISMATCH %s: %s shows '%s', truth '%s'" % [cp, what, shown, truth])

func _fit(m: Node) -> String:
	var bad: Array = []
	m.open_pause()
	await _w(0.4)
	# pause card: the where line, the stat tiles, the UPGRADES label against ARSENAL
	var W: float = m.PAUSE_SIZE.x
	var cr := Rect2(492, 112, W - 498, 406)
	var x0 := cr.position.x + 26
	var f: Font = m.font; var b: Font = m.body
	var wl: Array = m._where_line()
	var wx := x0 + 24 + f.get_string_size("YOU'RE IN  " + wl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	for k in [1, 2]:
		if wl[k] == "": continue
		wx += 28 + f.get_string_size(wl[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	if wx > cr.end.x - 20: bad.append("where line %.0f px past the card" % (wx - (cr.end.x - 20)))
	var tiles := [["sprocket", Color.WHITE, m._thousands(Game.nuts()), "SPROCKETS"]]
	for k in Game.hud.collect_counts: tiles.append(P288.tile(k))
	var tw := (cr.size.x - 52 - 16.0 * (tiles.size() - 1)) / maxf(1.0, tiles.size())
	for t in tiles:
		var ft: Array = P288.tile_fit(f, b, tw, t)
		var w := 72.0 + f.get_string_size(t[2], HORIZONTAL_ALIGNMENT_LEFT, -1, ft[0]).x
		if w > tw - 6: bad.append("tile %s '%s' %.0f px over" % [t[0], t[2], w - (tw - 6)])
		var lw := 72.0 + b.get_string_size(ft[1], HORIZONTAL_ALIGNMENT_LEFT, -1, ft[2]).x
		if lw > tw - 6: bad.append("tile label %s %.0f px over" % [ft[1], lw - (tw - 6)])
	if not Upg.is_off():
		var ux := cr.end.x - 26 - 15.0 - 35.0 * Upg.ITEMS.size()
		var lbl := "UPGRADES %d/%d" % [Upg.owned().size(), Upg.ITEMS.size()]
		var left := ux + 6 - f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var arsenal_end := x0 + 32 + f.get_string_size("ARSENAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		if left < arsenal_end + 8: bad.append("UPGRADES label %.0f px into ARSENAL" % (arsenal_end + 8 - left))
	# the progress page, opened and drawn
	m._open_progress()
	await _w(0.5)
	for c in m.progress_list.get_children():
		if not c.get_meta("fits", true): bad.append("page row '%s' cut" % c.get_meta("title", "?"))
	m._close_progress()
	await _w(0.1)
	m.state = "pause"
	if m.has_method("_resume"): m._resume()
	elif m.has_method("close_pause"): m.close_pause()
	await _w(0.6)
	if not bad.is_empty(): _fit_fail += bad.size(); print("[prog288] TEXT %s" % "; ".join(bad))
	return "ok" if bad.is_empty() else "; ".join(bad)

func _write_tsv() -> void:
	var cols := ["cp", "washer", "page", "finds", "gripe", "nibs", "jobs", "upgrades", "bots", "zones", "sprockets", "fit", "title"]
	var f := FileAccess.open("user://prog288_%s.tsv" % tag, FileAccess.WRITE)
	f.store_line("\t".join(cols))
	for r in rows_out:
		var line: Array = []
		for c in cols: line.append(str(r.get(c, "")))
		f.store_line("\t".join(line))
	print("[prog288] table -> %s" % ProjectSettings.globalize_path("user://prog288_%s.tsv" % tag))
