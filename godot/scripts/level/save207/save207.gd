extends Node
## save207: save / Continue robustness (2026-12-10). `--no-save207` turns every fix off. Test: save207_test.gd
## (`--save207-test`), and the menus' `--continue-test` runs its old-save checks too (old_save_checks()).
## What a quit at an awkward moment used to do, and what this does instead:
##  - Mid-fight, then Quit to Title (or the game is closed and a checkpoint / find had saved mid-fight): the fight
##    starts over on Continue, but the sprockets its bots had dropped were already in the save, so every quit paid
##    them again. A save made while a story fight is running now leaves out what that fight has paid so far (the
##    wallet in memory is untouched; the fight pays it again when it is refought).
##  - Sprockets still in the air (a side job's first-clear pay, the Crane Bot's pile, a zone clear's last drop) when
##    the save is written are counted in, so closing the game a second later doesn't lose them for good (the job /
##    zone is already saved as done and never pays again).
##  - The cutscene after a zone (shift after the turbines, broadcast after the mast) and the outro were lost for good
##    if the game closed while they played (the zone clear is saved first). The save now remembers a cutscene that
##    hasn't finished (data.s207_cut) and Continue plays it.
##  - New Game writes the save before the opening plays: closing the game during it, then Continue, skipped the
##    opening for ever. The save remembers it (data.s207_intro) and Continue plays it.
##  - The Crane Bot down in the save, the game closed during the outro: Continue put the story back at the boss
##    zone, so walking in started the boss fight again. The story now resumes past it (free roam), outro first.
##  - Continue onto a saved spot that is no checkpoint any more (an older layout) dropped Vesk into thin air: it now
##    uses that checkpoint if it is within 2 m, else the checkpoint the progress points at.
##  - Old saves: wrong types (completed / collected / unlocked not a dictionary, nuts as text, a 2-number
##    checkpoint_pos) are mended on load instead of breaking the title and the pause pages. A file cut short (the
##    game closed while writing it) falls back to the last good copy: on desktop the save is written to a side file
##    first and then swapped in (the web build writes as before, its storage sync works per file).
const S495 := preload("res://scripts/level/save495/save495.gd")   # save495: gaps found later (its own file, `--no-save495`)
const O771 := preload("res://scripts/level/o771/o771.gd")   # o771: the disk part on a worker
const O771L := preload("res://scripts/level/o771/o771_log.gd")   # (dev timer, `--o771-log=`)
const CUTS := ["shift", "broadcast", "outro"]

static var _earned := 0          # sprockets the running story fight has paid so far
static var _last := -1
static var _fight := false
static var _zone := -1           # the running fight's zone
const F888 := preload("res://scripts/level/f888/f888.gd")   # f888: a fight's pay that was spent before a quit isn't paid again

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-save207")

func _ready() -> void:
	_earned = 0; _last = -1; _fight = false; F888.reset()
	if not on(): set_physics_process(false); return
	Game.nuts_changed.connect(_on_nuts)
	Game.cutscene_started.connect(_on_cut_started)
	Game.cutscene_finished.connect(_on_cut_finished)

func _physics_process(_dt: float) -> void:
	var st: Node = Game.story
	var now: bool = st != null and st.active and st.index >= 0 and st.index < st.zones.size() and not Game.is_complete(st.zones[st.index].id)
	if now != _fight:
		_fight = now; _earned = 0; _last = Game.nuts()
		if now: S495.fight_began(); F888.fight_began()
		else: F888.fight_over(st != null and _zone >= 0 and _zone < st.zones.size() and Game.is_complete(st.zones[_zone].id))
		_zone = st.index if now else -1

func _on_nuts(v: int) -> void:
	if _fight and _last >= 0 and v > _last: _earned += v - _last
	_last = v

func _on_cut_started(id: String) -> void:
	if id in CUTS and str(Game.data.get("s207_cut", "")) != id: Game.data["s207_cut"] = id; Game.save()

func _on_cut_finished(id: String) -> void:
	var dirty := false
	if id == "intro" and Game.data.has("s207_intro"): Game.data.erase("s207_intro"); dirty = true
	if str(Game.data.get("s207_cut", "")) == id: Game.data.erase("s207_cut"); dirty = true
	if dirty: Game.save()

# ---------------------------------------------------------------- the file
## what goes in the file: the data, with the wallet as it should be read back after a quit right now
static func payload(data: Dictionary) -> Dictionary:
	if not on(): return data
	var n := int(data.get("nuts", 0))
	if S495.ON: n = S495.wallet(n, _earned, _fight)     # save495: a zone cleared this tick has paid; one-time finds stay paid
	elif _fight: n -= mini(_earned, n)
	elif Game.combat and "pickups" in Game.combat:
		for p in Game.combat.pickups: if p.get("kind", "") == "nut": n += 10
	var owed := F888.to_save(_fight)
	if n == int(data.get("nuts", 0)) and owed == int(data.get(F888.KEY, 0)): return data
	var d := data.duplicate(); d["nuts"] = n
	if owed > 0: d[F888.KEY] = owed
	else: d.erase(F888.KEY)
	return d

static func write(path: String, data: Dictionary) -> void:
	O771L.mark("begin")
	var d := payload(data)
	O771L.mark("payload")
	var text := JSON.stringify(d, "\t")
	O771L.mark("text")
	if not on() or OS.has_feature("web"):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f: f.store_string(text)
		return
	O771.put(path, text)
	O771L.mark("disk"); O771L.done(text.length())

## the save as a dictionary, or null: the file, else the side file a cut-short write left
static func read(path: String) -> Variant:
	O771.flush()     # o771: a save still on its way to the disk
	for p in [path, path + ".tmp"]:
		if not FileAccess.file_exists(p): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary:
			if on(): mend(d)
			return d
		if not on(): return null
	return null

## wrong or old types put right in place (so `data.completed.get(...)` and friends can't break)
static func mend(d: Dictionary) -> Dictionary:
	for k in ["unlocked", "collected", "completed"]:
		var v = d.get(k)
		if v is Array:      # a list of keys (hand-made / very old): each one true
			var o := {}
			for x in v: o[str(x)] = true
			d[k] = o
		elif not (v is Dictionary): d[k] = {}
	if not (d["unlocked"] as Dictionary).has("arc_lancer"): d["unlocked"]["arc_lancer"] = true
	var n = d.get("nuts", 0)
	d["nuts"] = maxi(0, int(n) if (n is int or n is float) else (int(n) if n is String and n.is_valid_float() else 0))
	F888.mend(d)
	if not (d.get("level") is String) or d.level == "": d["level"] = "skyharbor"
	var cp = d.get("checkpoint_pos")
	if cp != null:
		var ok: bool = cp is Array and cp.size() == 3
		if ok: for x in cp: if not (x is int or x is float) or is_nan(float(x)) or absf(float(x)) > 1e5: ok = false
		if not ok: d.erase("checkpoint_pos"); d.erase("checkpoint_yaw")
	var yaw = d.get("checkpoint_yaw")
	if yaw != null and not (yaw is int or yaw is float): d.erase("checkpoint_yaw")
	for k in ["side_jobs", "locks", "mods", "sec_hints", "gripes", "skirmishes"]:
		if d.has(k) and not (d[k] is Dictionary): d.erase(k)
	var sj = d.get("side_jobs")
	if sj is Dictionary:
		for id in sj.keys():
			if id == "cams_hit":
				if not (sj[id] is Array): sj.erase(id)
			elif not (sj[id] is Dictionary): sj.erase(id)
	preload("res://scripts/level/f850/f850.gd").mend(d)     # f850: a beat whose cutscene was cut off is due again
	preload("res://scripts/level/f911/f911.gd").mend(d)     # f911: the zone line that waited for a cutscene to end
	preload("res://scripts/level/save497/save497.gd").mend(d)     # save497: the keys added since 12-21
	preload("res://scripts/level/prog288/prog288.gd").mend(d)     # prog288: old vault nibs join the spendable ones
	return d

# ---------------------------------------------------------------- Continue
## a saved spot that is no checkpoint (an older layout): the checkpoint within 2 m, else the one the progress points at
static func safe_spot(menus: Node, p: Vector3) -> Variant:
	if not on() or Game.level == null or not ("checkpoints" in Game.level): return p
	for c in Game.level.checkpoints:
		if (c.pos as Vector3).distance_to(p) < 2.0: return c.pos
	var fb = menus._fallback_checkpoint()
	print("[save207] saved spot %s is no checkpoint: %s" % [p, fb if fb != null else "start"])
	return fb

## menus._start, just before the opening is let go: New Game remembers the opening until it has played;
## Continue plays one that didn't finish, then a cutscene that was cut off, and steps past a Crane Bot that is down
static func started(menus: Node, continue_game: bool) -> void:
	if continue_game: preload("res://scripts/level/prog288/prog288.gd").after_continue()     # prog288: the HUD strip counts the loaded save
	S495.started()
	if not on(): return
	if not continue_game:
		if menus.held_intro: Game.data["s207_intro"] = true; Game.save()
		return
	if Game.data.get("s207_intro", false) and menus.held_intro:
		menus._release_intro(true)
		print("[save207] the opening never finished: playing it")
	var st: Node = Game.story
	if st == null: return
	var cut := str(Game.data.get("s207_cut", ""))
	_resume_late(st, cut)

static func _resume_late(st: Node, cut: String) -> void:
	# (the story's start() waits for the opening to end before it resumes: wait for it too)
	while is_instance_valid(st) and st.is_inside_tree() and (st.index < 0 or (Game.main.get_node_or_null("Cutscenes") != null and str(Game.main.get_node("Cutscenes").get("playing")) == "intro")):
		await st.get_tree().process_frame
	if not is_instance_valid(st) or not st.is_inside_tree(): return   # soak258: quit to title again before the story began (the old story is gone)
	var zs: Array = st.zones
	var bi := -1
	for i in zs.size(): if zs[i].get("kind", "") == "boss": bi = i
	if bi >= 0 and Game.is_complete(zs[bi].id) and st.index == bi and not st.finished:
		st._apply_effects(zs[bi], true)
		st.finished = true; st.index = zs.size()
		Snd.music("skyharbor", 2.0)
		print("[save207] the Crane Bot is down in the save: free roam")
	if cut != "":
		print("[save207] the %s cutscene was cut off: playing it" % cut)
		st.play_cutscene(cut)
