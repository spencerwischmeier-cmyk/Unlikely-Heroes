extends Node
## uisnd374 logger: `--uisnd374-log=<file>` (works with story-auto, the padnav348 menu audit, or play).
## One line per family sound and per UI event, written as it happens (survives a timeout kill):
##   SND  t frame key fam call_db out_db est_db pitch paused talking pile pile_est caller
##        est = the file group's loudest 100 ms (levels.json) + out_db (+ file trim): how loud it lands before the buses
##        pile = family sounds already ringing when it starts; pile_est = their energy sum with this one
##   CUT  t frame key why        (uisnd374 stopped the newest SND of that key: one sound per action)
##   EVT  t frame kind detail       (toast, objective, checkpoint, find, nuts, unlock, zone_clear, hurt, pause, unpause,
##        slider, level_complete, boss_defeated)
## tools/uisnd374_sum.py reads it: level spread per family, piles, doubles, sounds under pause, sounds over voice,
## UI events with no sound, event-to-sound frames.
const U := preload("res://scripts/level/uisnd374/uisnd374.gd")

var f: FileAccess
var lv := {}            # key -> median file level
var flv := {}           # file -> level
var was_paused := false
var sliders := {}
var t0 := 0

static func ensure() -> void:
	if not U.LOG or (U.log_node != null and is_instance_valid(U.log_node)): return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null: return
	var n := Node.new(); n.set_script(load("res://scripts/level/uisnd374/uisnd374_log.gd")); n.name = "Uisnd374Log"
	U.log_node = n
	ml.root.add_child.call_deferred(n)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var path := "user://uisnd374.log"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--uisnd374-log="): path = a.substr(15)
	f = FileAccess.open(path, FileAccess.WRITE)
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/level/uisnd374/levels.json"))
	if j is Dictionary:
		var by := {}
		for k in j:
			flv[k] = float(j[k].lvl)
			(by.get_or_add(String(j[k].key), []) as Array).append(float(j[k].lvl))
		for k in by:
			var a: Array = by[k]; a.sort(); lv[k] = a[a.size() / 2]
	t0 = Time.get_ticks_msec()
	_w("HDR uisnd374 %s" % ("ON" if U.ON else "OFF"))

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _t() -> String:
	return "%.3f %d" % [(Time.get_ticks_msec() - t0) / 1000.0, Engine.get_process_frames()]

func _ready() -> void:
	for sg in ["objective_set", "checkpoint_reached", "collectible_found", "nuts_changed", "item_unlocked", "zone_cleared",
			"player_hurt", "level_complete", "boss_defeated"]:
		if Game.has_signal(sg): Game.connect(sg, _evt.bind(sg))

func _evt(a = null, b = null, sg := "") -> void:
	# signals carry 0-2 args; the bound name comes last
	var args := [a, b, sg]
	var name_: String = ""
	var det := []
	for x in args:
		if x is String and (x as String) in ["objective_set", "checkpoint_reached", "collectible_found", "nuts_changed",
				"item_unlocked", "zone_cleared", "player_hurt", "level_complete", "boss_defeated"] and name_ == "": name_ = x
		elif x != null and str(x) != "": det.append(str(x).replace(" ", "_").left(40))
	_w("EVT %s %s %s" % [_t(), name_, ",".join(det)])

func _process(_dt: float) -> void:
	var p := get_tree().paused
	if p != was_paused: _w("EVT %s %s -" % [_t(), "pause" if p else "unpause"]); was_paused = p
	if Game.hud and is_instance_valid(Game.hud) and "toast_box" in Game.hud:
		var tb: Node = Game.hud.toast_box
		if not tb.child_entered_tree.is_connected(_toast): tb.child_entered_tree.connect(_toast)
	if Engine.get_process_frames() % 30 == 0:
		for m in get_tree().root.find_children("*", "HSlider", true, false):
			if not sliders.has(m):
				sliders[m] = true
				(m as HSlider).value_changed.connect(func(v): _w("EVT %s slider %s=%.0f" % [_t(), String(m.get_parent().name), v]))

func _toast(c: Node) -> void:
	var d = c.get_meta("d") if c.has_meta("d") else {}
	_w("EVT %s toast %s" % [_t(), String(d.get("title", "?")).replace(" ", "_").left(40) if d is Dictionary else "?"])

func cut(n: String, why: String) -> void:
	_w("CUT %s %s %s" % [_t(), n, why.replace(" ", "_")])

func heard(n: String, fm: String, db: float, out: float, pitch: float) -> void:
	if fm == "": return
	var pile := 0; var e := 0.0
	for q in Snd.pool:
		if q.playing and U.FAM.has(String(q.get_meta("n", ""))) and q.get_playback_position() < 0.6:
			pile += 1
			e += db_to_linear(float(lv.get(String(q.get_meta("n")), -15.0)) + q.volume_db) ** 2
	var est: float = float(lv.get(n, -15.0)) + out + (float(Snd.FILE_TRIM.get(n, 0.0)) if Snd.audio20 else 0.0)
	e += db_to_linear(est) ** 2
	var caller := "?"
	for s in get_stack():
		var src: String = s.source
		if src.ends_with("snd.gd") or src.contains("uisnd374"): continue
		caller = "%s:%d" % [src.get_file(), s.line]; break
	if caller == "?" and get_stack().size() > 0: caller = "uisnd374_live"
	_w("SND %s %s %s %.1f %.1f %.1f %.2f %d %d %d %.1f %s" % [_t(), n, fm, db, out, est, pitch, int(get_tree().paused),
		int(Snd.talking()), pile, linear_to_db(sqrt(e)), caller])
