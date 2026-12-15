extends Node
## oldsave450 maker (kept here to re-make the saves; never part of the game): add it as an autoload in a TEMPORARY worktree of an old main commit.
## `--os450-out=<dir>`: after 3 s sets non-default settings and saves them with the build's own menus._save_settings();
## once 3 zones are done, picks up 2 finds + a washer and gets 2-3 upgrades (wrench parts where the build has them)
## through Game.collect / Game.unlock (what the pickups and the shop call); snapshots the save file every time the
## number of cleared zones changes (one file per checkpoint step).
var out := ""
var t := 0.0
var did_set := false
var did_items := false
var last_n := -1
var poll := 0.0
var _last_txt := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--os450-out="): out = a.substr(12)
	if out == "": set_process(false); return
	DirAccess.make_dir_recursive_absolute(out)

func _w(name: String, d) -> void:
	var f := FileAccess.open(out.path_join(name), FileAccess.WRITE); f.store_string(JSON.stringify(d, "\t")); f.close()

func _process(dt: float) -> void:
	t += dt
	if Game.main == null: return
	var m: Node = Game.main.get_node_or_null("Menus")
	if m == null: return
	if not did_set and t > 3.0:
		did_set = true
		var s: Dictionary = m.settings
		var want := { look = 137.0, invert_y = true, aim_assist = 1, master = 90.0, music = 55.0, sfx = 66.0, voice = 77.0,
			difficulty = 2, shake = 0, hitstop = 1, sub_size = 1, sub_bg = 1, flashing = 1 }
		for k in want: if s.has(k): s[k] = want[k]
		m._save_settings()
		_w("settings_expected.json", s)
		print("[os450] settings saved: ", s)
	poll -= dt
	if poll > 0.0: return
	poll = 1.0
	var done: int = (Game.data.completed as Dictionary).size()
	if not did_items and done >= 3 and Game.player != null:
		did_items = true
		var fa: Array = m.FIND_AREAS
		for i in mini(2, fa.size()): Game.data.collected[str(fa[i].keys[0])] = true
		Game.collect("washer", "w1")
		var U = load("res://scripts/systems/upgrades.gd")
		for id in ["spring_coil", "spark_wrench", "torque_grip"]:
			if U.ITEMS.has(id): Game.unlock(id)
		Game.save()
		print("[os450] items: collected %s unlocked %s" % [Game.data.collected.keys().filter(func(k): return not str(k).begins_with("beat:") and not str(k).begins_with("hint:") and not str(k).begins_with("l61")), Game.data.unlocked.keys()])
	if FileAccess.file_exists(Game.SAVE_PATH):
		var txt := FileAccess.get_file_as_string(Game.SAVE_PATH)
		if txt == _last_txt: return
		_last_txt = txt
		var d = JSON.parse_string(txt)
		if not (d is Dictionary): return
		var n: int = (d.get("completed", {}) as Dictionary).size()
		var f := FileAccess.open(out.path_join("snap_%02d.json" % n), FileAccess.WRITE); f.store_string(txt); f.close()
		if n != last_n: print("[os450] snapshot %d zones" % n); last_n = n
