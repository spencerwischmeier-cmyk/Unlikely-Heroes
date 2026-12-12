extends Node
## truth302 logger (`--truth302-log[=out.tsv]`): everything the player is told (voice lines and subtitles, hint cards and
## toasts, banners, prompts, objectives, text-only Dodger calls), one row each with the game state at that moment, for the
## "do the lines say true things" audit. Rows (tab separated):
##   t  kind  text  id  zone  done  vesk  island  state
## zone = story index:id; done = zones completed so far; vesk = x,y,z; island = the island rect Vesk is over (or -);
## state = flags that make a line stale (lift ridden, turbines on, dish aligned, resumed save ...).
## Events (kind "event") mark zone entered / cleared, checkpoint, Continue, cutscenes, unlocks so the rows read as a timeline.
## Dev tool only: nothing happens unless the flag is given.

var out := "user://truth302.tsv"
var rows: PackedStringArray = []
var t := 0.0
var _toasts := {}
var _banner := ""
var _prompt := ""
var _sub := ""
var _flush := 0.0
var resumed := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--truth302-log="): out = a.substr(15)
	Snd.line_started.connect(func(id, sp, text): _row("voice", "%s: %s" % [sp, text], id))
	Game.objective_set.connect(func(id, text): _row("objective", text, id))
	Game.zone_entered.connect(func(id): _row("event", "zone_entered", id))
	Game.zone_cleared.connect(func(id): _row("event", "zone_cleared", id))
	Game.checkpoint_reached.connect(func(p): _row("event", "checkpoint %.0f,%.0f,%.0f" % [p.x, p.y, p.z]))
	Game.progress_restored.connect(func(z): resumed = true; _row("event", "progress_restored (Continue)", ",".join(z)))
	Game.item_unlocked.connect(func(id): _row("event", "item_unlocked", id))
	Game.cutscene_started.connect(func(id): _row("event", "cutscene_started", id))
	Game.cutscene_finished.connect(func(id): _row("event", "cutscene_finished", id))
	Game.player_fell.connect(func(): _row("event", "player_fell"))
	Game.player_respawned.connect(func(p): _row("event", "player_respawned %.0f,%.0f,%.0f" % [p.x, p.y, p.z]))
	Game.level_complete.connect(func(id): _row("event", "level_complete", id))
	rows.append("t\tkind\ttext\tid\tzone\tdone\tvesk\tisland\tstate")

func _zone() -> String:
	var st = Game.story
	if st == null or not is_instance_valid(st): return "-"
	var i := int(st.get("index"))
	if i < 0 or i >= st.zones.size(): return "%d:-" % i
	return "%d:%s" % [i, st.zones[i].id]

func _done() -> String:
	var n := 0
	var last := ""
	if Game.story != null and is_instance_valid(Game.story):
		for z in Game.story.zones:
			if Game.is_complete(z.id): n += 1; last = z.id
	return "%d(%s)" % [n, last]

func _vesk() -> Vector3:
	return Game.player.global_position if Game.player != null and is_instance_valid(Game.player) else Vector3.ZERO

func _island() -> String:
	var p := _vesk()
	var L = Game.level
	if L == null or not ("islands" in L): return "-"
	var best := "-"
	var by := -999.0
	for k in L.islands:
		var r: Rect2 = L.islands[k]
		if r.has_point(Vector2(p.x, p.z)):
			var h: float = float(L.heights.get(k, 0.0)) if "heights" in L else 0.0
			if h <= p.y + 1.5 and h > by: by = h; best = str(k)
	return best

func _state() -> String:
	var s: Array = []
	if resumed: s.append("resumed")
	var st = Game.story
	if st != null and is_instance_valid(st):
		s.append("active" if st.get("active") else "idle")
		if st.get("finished"): s.append("story_finished")
	var d: Dictionary = Game.data
	s.append("nuts=%d" % int(d.get("nuts", 0)))
	var un: Dictionary = d.get("unlocked", {})
	s.append("items=" + ",".join(un.keys()))
	var jobs = d.get("side_jobs", null)
	if jobs is Dictionary: s.append("jobs=" + JSON.stringify(jobs).left(120))
	if Game.input_locked: s.append("locked")
	var pl = Game.player
	if pl != null and is_instance_valid(pl):
		if pl.get("riding") == true: s.append("riding")
	var done: Array = []
	for k in (d.get("completed", {}) as Dictionary): done.append(str(k).get_slice(":", 1))
	s.append("completed=" + ",".join(done))
	return " ".join(s)

func _row(kind: String, text: String, id := "") -> void:
	var v := _vesk()
	rows.append("%.1f\t%s\t%s\t%s\t%s\t%s\t%.0f,%.1f,%.0f\t%s\t%s" % [t, kind, text.replace("\t", " ").replace("\n", " "), id,
		_zone(), _done(), v.x, v.y, v.z, _island(), _state()])

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	var h = Game.hud
	if h != null and is_instance_valid(h):
		var box = h.get("toast_box")
		if box != null:
			for c in box.get_children():
				var id: int = c.get_instance_id()
				if _toasts.has(id): continue
				_toasts[id] = true
				var d: Dictionary = c.get_meta("d", {})
				_row("toast", "%s | %s" % [d.get("title", ""), d.get("sub", "")])
		var b := str(h.get("banner_title"))
		if b != _banner:
			_banner = b
			if b != "" and float(h.get("banner_t")) > 0.0: _row("banner", "%s | %s" % [b, h.get("banner_sub")])
		var pr := str(h.get("ext_prompt"))
		if pr != _prompt:
			_prompt = pr
			if pr != "": _row("prompt", pr)
		var sb := str(h.get("sub_text"))
		if sb != _sub:
			_sub = sb
			if sb != "" and float(h.get("sub_t")) > 0.0 and not _voiced(sb): _row("subtitle_only", "%s: %s" % [h.get("sub_who"), sb])
	_flush += dt
	if _flush > 20.0: _flush = 0.0; _write()

var _voiced_cache := {}
func _voiced(text: String) -> bool:
	# a subtitle that came with a voice line was already logged by line_started
	for r in rows.slice(maxi(0, rows.size() - 6)):
		if r.contains("\tvoice\t") and r.contains(text.left(30)): return true
	return false

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")

func _exit_tree() -> void:
	_write()
	print("[truth302] %d rows -> %s" % [rows.size() - 1, ProjectSettings.globalize_path(out)])
