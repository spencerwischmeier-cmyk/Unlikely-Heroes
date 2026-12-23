extends Node
## o1052 (`--no-o1052`; PC only): music in memory only while it can be heard soon. After the load spike294, warm500 and music519 read
## all 7 areas' panic and calm themes with their layers and the three boss themes, and kept them for the session; the title's and the
## cutscenes' music stayed after its last note too. Now an area's theme is there while Vesk is in that area or the story leads
## there next, a boss's from the step before its fight, and what is over or far away goes KEEP s after it was last heard. The fight themes stay:
## they start on the busiest frame.
##   ahead     step() reads what want() lists on worker threads and sets it up silent (Snd.ready_track), one player at a time
##   title     both ways out of the title are ready: New Game's area, and the area the save stands in
##   surprise  Vesk somewhere nobody expected: Snd.set_track keeps the old theme going the moment the file takes to come in
##   twice     prophitch408 unpacks the most-used effects; the packed files they came from were kept beside them for nothing
## Hooks: snd.gd set_track; spike294.gd and music519.gd leave these files out. A theme that was let go starts from its beginning.
const Device := preload("res://scripts/device.gd")
const M495 := preload("res://scripts/level/music495/music495.gd")
const M518 := preload("res://scripts/level/music518/music518.gd")
const O838 := preload("res://scripts/level/o838/o838.gd")
static var ON: bool = M518.ON and Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-o1052")
const KEEP := 45.0         # s unheard before a theme is let go
const EVERY := 0.5         # s between looks
const BOSS := {"boss": "yard", "boss_b": "yard", "boss_chief": "mast_pylon"}      # theme -> the story step its fight is in
const AHEAD := 1           # story steps ahead

static var me: Node
static var _ask := {}      # path -> its AudioStream once it is in, else null
static var _next := []     # [theme, fade, db]: asked for before its files were in
static var log_on := OS.get_cmdline_user_args().has("--o1052-log")
var _t := 0.0
var _packed := false       # twice(): done
var _far := {}             # theme -> s it has been neither wanted nor heard

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	me = self

func _exit_tree() -> void:
	if me == self: me = null; _next = []

## a theme this file looks after (the fight themes and the shop's are not)
static func mine(t: String) -> bool:
	return ON and (t.begins_with("area_") or BOSS.has(t))

static func files(t: String) -> Array:
	var a := [Snd.MUSIC_DIR + t + ".ogg"]
	if M495.usable() and M495.BPM.has(t): a.append_array([M495.STEMS + t + "_r.ogg", M495.STEMS + t + "_m.ogg"])
	return a

## spike294: this file is not read ahead with the rest
static func later(p: String) -> bool:
	return ON and mine(p.get_file().trim_suffix(".ogg").trim_suffix("_r").trim_suffix("_m")) and p.contains("/music/")

## Snd.set_track: true = its files are on their way, the theme that plays goes on until then
static func wait(t: String, fade: float, db: float) -> bool:
	_next = []
	if not mine(t) or me == null or Snd.tracks.has(t) or Snd.track == "title" or _in(t): return false      # (leaving the title: at once, as before)
	_next = [t, fade, db]
	return true

## all of theme t's files are in memory (asks for those that aren't)
static func _in(t: String) -> bool:
	var ok := true
	for p in files(t):
		if _ask.get(p) != null or (not _ask.has(p) and (ResourceLoader.has_cached(p) or not ResourceLoader.exists(p))): continue
		if not _ask.has(p) and O838.ask(p) == OK: _ask[p] = null
		if _ask.has(p):
			var st := ResourceLoader.load_threaded_get_status(p)
			if st == ResourceLoader.THREAD_LOAD_LOADED: _ask[p] = ResourceLoader.load_threaded_get(p); continue
			if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: _ask.erase(p); continue      # it can't be read: set_track's own load() says so
		ok = false
	return ok

## the themes that may be heard soon
func want() -> Array:
	var out := []
	var d = Snd.director
	if d == null or not is_instance_valid(d) or Game.level == null or not is_instance_valid(Game.level): return out
	if d.island_count != Game.level.islands.size(): d._map_islands()
	if Snd.track == "title":
		var s := _saved()
		if s != "": out.append(s)
	else: _save_t = "?"
	var A673: GDScript = load("res://scripts/level/a673/a673.gd")      # (not at the top: Snd reads this file before the level's scripts)
	var areas := {}
	if Game.player != null and is_instance_valid(Game.player): areas[d._locate(Game.player.global_position)] = true
	if d.AREAS.has(d.area): areas[d.area] = true
	var st = Game.story
	if st != null and is_instance_valid(st) and not d.calm:
		var ids := []
		for i in range(maxi(st.index, 0), mini(st.index + AHEAD + 1, st.zones.size())):
			var z: Dictionary = st.zones[i]
			ids.append(String(z.id))
			if z.get("rect") is Rect2:
				var c: Vector2 = z.rect.get_center()
				areas[d._locate(Vector3(c.x, float(z.get("y", 0.0)), c.y))] = true
		for t in BOSS: if ids.has(BOSS[t]): out.append(t)
		for a in A673.AREAS: if ids.has(String(A673.AREAS[a].zone)): out.append("area_%s_calm" % a)      # about to be freed
	for a in areas:
		if a == "": continue
		var t := "area_" + String(a)
		if d.calm or d.calm_areas.has(a) or A673.freed(a): t += "_calm"
		if not out.has(t): out.append(t)
	return out.filter(func(t): return Snd.has_music(t))

## the theme Continue starts on: the area of the save's checkpoint, calm once the save has freed it (read once a title)
var _save_t := "?"
func _saved() -> String:
	if _save_t != "?": return _save_t
	_save_t = ""
	if not FileAccess.file_exists(Game.SAVE_PATH): return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	if not (d is Dictionary and d.get("checkpoint_pos") is Array and (d.checkpoint_pos as Array).size() == 3 and d.get("completed") is Dictionary): return ""
	var a: String = Snd.director._locate(Vector3(float(d.checkpoint_pos[0]), float(d.checkpoint_pos[1]), float(d.checkpoint_pos[2])))
	if a == "": return ""
	var has := func(z: String) -> bool: return bool(d.completed.get("%s:%s" % [d.get("level", Game.data.level), z], false))
	var A: Dictionary = load("res://scripts/systems/liberation.gd").AREAS
	_save_t = "area_" + a + ("_calm" if has.call("yard") or (A.has(a) and has.call(A[a].zone)) else "")
	return _save_t

func _process(dt: float) -> void:
	if not _next.is_empty() and _in(_next[0]):
		var n := _next
		if log_on: print("[o1052] %s came in after it was asked for" % n[0])
		Snd.set_track(n[0], n[1], n[2]); _done(n[0])
	_t += dt
	if _t < EVERY: return
	step(_t); _t = 0.0
	if not _packed: twice()

func step(dt: float) -> void:
	var w := want()
	for t in w:
		_far.erase(t)
		if Snd.tracks.has(t) or not _in(t): continue
		var u := Time.get_ticks_usec()
		Snd.ready_track(t); _done(t)
		if log_on: print("[o1052] + %s set up in %.1f ms" % [t, (Time.get_ticks_usec() - u) / 1000.0])
		break      # one a look
	for t in Snd.tracks.keys():
		if t == Snd.track or w.has(t) or t.begins_with("combat_") or t == "shop" or not _silent(Snd.tracks[t]): _far.erase(t); continue
		_far[t] = float(_far.get(t, 0.0)) + dt
		if _far[t] >= KEEP: _drop(t)
	# read, but not needed any more before it was set up
	for p in _ask.keys():
		if w.any(func(t): return files(t).has(p)) or (not _next.is_empty() and files(_next[0]).has(p)): continue
		if _ask[p] == null and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED: _ask[p] = ResourceLoader.load_threaded_get(p)
		if _ask[p] != null: _ask.erase(p)

static func _silent(tr: Dictionary) -> bool:
	return float(tr.fade) <= 0.0 and (not tr.p.playing or M518.parked(tr.p))

## the track holds the streams now
static func _done(t: String) -> void:
	for p in files(t): if _ask.get(p) != null: _ask.erase(p)

func _drop(t: String) -> void:
	var p: AudioStreamPlayer = Snd.tracks[t].p
	Snd.tracks.erase(t); Snd.music_players.erase(p); M495.layers.erase(t); _far.erase(t)
	p.stop(); p.stream = null; p.queue_free()
	if log_on: print("[o1052] - %s let go" % t)

## once the unpacking is over: let go of the packed files whose sound plays unpacked now
func twice() -> void:
	var L := get_parent()
	if L == null or L.get_node_or_null("Spike294Prewarm") != null: return
	var ph := L.find_child("Prophitch408", false, false)
	if ph != null and ph.is_processing(): return
	_packed = true
	var held: Dictionary = load("res://scripts/level/spike294/spike294.gd")._held
	var n := 0
	for p in held.keys():
		if String(p).begins_with(Snd.DIR) and Snd.streams.get(String(p).get_file().get_basename()) is AudioStreamWAV: held.erase(p); n += 1
	if log_on: print("[o1052] %d packed files let go, their sounds are unpacked" % n)
