extends Node
## Small story beats between the big cutscenes, from level data (story30). A level (or one of its area files) fills
## `story_beats` on the level node with dictionaries; this node fires each one once, when its gate is open and Vesk
## comes by, and remembers it in the save (Game.data.collected["beat:<id>"]). Levels without `story_beats` are
## untouched, so the same runner serves later planets.
##
## Beat keys:
##   id        String   unique per level (save key, log, --no-beat-<id>)
##   after     Array    zone ids that must be done (Game.is_complete) before the beat can fire
##   before    String   zone id: once it is done the beat is stale and never fires
##   at, r     Vector3, float   fire when Vesk is within r metres of `at` (on XZ; y_range, default 4, vertical)
##   cut       String   a cutscene id to play (systems/cutscenes.gd; scripts register theirs with
##                      Cutscenes.register_scene). With cutscenes off (--no-cutscenes, --no-cut-<id>) the beat's
##                      `talk` plays as ordinary in-game lines instead, so the story point still lands.
##   talk      Array    in-game lines, in order: [speaker, text, voice id] (voiced when the .ogg exists, a subtitle
##                      otherwise), or a Callable (an action between lines; may return a float: seconds to wait)
##   gap       float    seconds between talk lines (default 0.35)
##   start     Callable run as the beat fires (before its talk), e.g. to set actors moving
##   quiet     bool     wait for quiet: no cutscene, nobody talking, no story fight close by (default true)
##   stale     Callable run once if the beat can no longer fire (its `before` zone is done first), e.g. to clear props
## A beat never fires during a cutscene or while another beat is talking.
## `--no-story-beats` turns the runner off; `--beat-log` prints each beat as it fires;
## `--story-auto` fires a beat as soon as its gate is open (wherever Vesk is), so the flow test plays them.
## `--beat-tour=<dir>` (stills, with --no-bots): stands Vesk at each beat's `view` ([pos, yaw] or a list of them),
## saves <dir>/<id>_<n>.png after a moment and quits.

var beats: Array = []
var busy := false          # a beat's talk is playing
var _tick := 0.0
var _off := OS.get_cmdline_user_args().has("--no-story-beats")
var _log := OS.get_cmdline_user_args().has("--beat-log")

func _ready() -> void:
	if _off: return
	# the level is built before the systems are added
	if Game.level and "story_beats" in Game.level: beats = Game.level.story_beats
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beat-tour="): _tour.call_deferred(a.substr(12))

func _place(pos: Vector3, yaw: float, pitch := -0.08) -> void:
	var pl: Node3D = Game.player
	pl.global_position = pos; pl.velocity = Vector3.ZERO
	if "face_yaw" in pl: pl.face_yaw = yaw
	if Game.cam and "yaw" in Game.cam:
		Game.cam.yaw = yaw; Game.cam.pitch = pitch
		if Game.cam.has_method("snap"): Game.cam.snap(pl)

func _tour(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	busy = true
	await get_tree().create_timer(3.0).timeout
	while Game.input_locked: await get_tree().create_timer(0.5).timeout
	for b in beats:
		var views: Array = b.get("view", [])
		if not views.is_empty() and not (views[0] is Array): views = [views]
		for i in views.size():
			var v: Array = views[i]
			_place(v[0], v[1], v[2] if v.size() > 2 else -0.08)
			for k in 50: await get_tree().process_frame
			_place(v[0], v[1], v[2] if v.size() > 2 else -0.08)
			for k in 10: await get_tree().process_frame
			var path := "%s/%s_%d.png" % [dir, b.id, i]
			get_viewport().get_texture().get_image().save_png(path)
			print("[beat] tour still ", path)
		# and a top-down plan round each trigger spot (40 m across), for placing props
		# (`maps`: more plan centres, e.g. each prop of the beat; 20 m across)
		var centres: Array = [b.get("at", Vector3.INF)] + b.get("maps", [])
		for ci in centres.size():
			var at: Vector3 = centres[ci]
			if at == Vector3.INF or not OS.get_cmdline_user_args().has("--beat-tour-map"): continue
			var cam := Camera3D.new(); Game.main.add_child(cam)
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 40.0 if ci == 0 else 20.0; cam.far = 200.0
			cam.global_position = at + Vector3(0, 60, 0); cam.rotation = Vector3(-PI / 2, 0, 0); cam.current = true
			for k in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/%s_map%d.png" % [dir, b.id, ci])
			cam.queue_free()
			for k in 2: await get_tree().process_frame
	get_tree().quit()

func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

func seen(id: String) -> bool:
	return _data().has("beat:" + id)

func _gate_open(b: Dictionary) -> bool:
	var before: String = b.get("before", "")
	if before != "" and Game.is_complete(before): return false
	for z in b.get("after", []):
		if not Game.is_complete(z): return false
	return true

func _quiet() -> bool:
	if Game.input_locked or Snd.talking(): return false
	var st = Game.story
	if st and st.active and Game.player:
		for bot in st.alive:
			if is_instance_valid(bot) and not bot.dead and bot.global_position.distance_to(Game.player.global_position) < 25.0: return false
	return true

func _near(b: Dictionary, p: Vector3) -> bool:
	var at: Vector3 = b.get("at", Vector3.INF)
	if at == Vector3.INF: return true
	return Vector2(p.x - at.x, p.z - at.z).length() < float(b.get("r", 6.0)) and absf(p.y - at.y) < float(b.get("y_range", 4.0))

func _process(dt: float) -> void:
	if beats.is_empty() or busy or Game.player == null: return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	var auto: bool = Game.story != null and Game.story.get("debug_auto") == true
	var p: Vector3 = Game.player.global_position
	for b in beats:
		if seen(b.id) or OS.get_cmdline_user_args().has("--no-beat-" + b.id): continue
		if not _gate_open(b):
			var before: String = b.get("before", "")
			if before != "" and Game.is_complete(before) and not b.get("_staled", false):
				b["_staled"] = true
				if b.get("stale") is Callable: (b.stale as Callable).call()
			continue
		if not auto and not _near(b, p): continue
		if b.get("quiet", true) and not _quiet(): return
		if Game.input_locked: return
		fire(b)
		return

## Fire a beat now (also for tests): its start action, then its cutscene or its talk.
func fire(b: Dictionary) -> void:
	_data()["beat:" + b.id] = true
	Game.save()
	if _log: print("[beat] %s fires (cut %s)" % [b.id, b.get("cut", "-")])
	busy = true
	var start = b.get("start")
	if start is Callable: start.call()
	var cut: String = b.get("cut", "")
	if cut != "" and _cut_plays(cut):
		Game.cutscene_started.emit(cut)
		while true:
			var done: String = await Game.cutscene_finished
			if done == cut: break
	else:
		await talk(b.get("talk", []), float(b.get("gap", 0.35)))
	busy = false
	if _log: print("[beat] %s done" % b.id)

func _cut_plays(id: String) -> bool:
	var a := OS.get_cmdline_user_args()
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	return cs != null and Game.main.has_method("has_cutscenes") and Game.main.has_cutscenes() \
		and not a.has("--no-cutscenes") and not a.has("--no-cut-" + id) and cs.get("playing") == ""

## Play lines in order (each waits for the one before); a Callable entry runs between lines.
func talk(rows: Array, gap := 0.35) -> void:
	for row in rows:
		if row is Callable:
			var w = row.call()
			if w is float and w > 0.0: await get_tree().create_timer(w).timeout
			continue
		# wait for whoever is talking (a Dodger call, a PA) and for cutscenes
		var guard := 0.0
		while (Snd.talking() or Game.input_locked) and guard < 12.0:
			await get_tree().create_timer(0.2).timeout; guard += 0.2
		var who: String = row[0]; var text: String = row[1]; var id: String = row[2] if row.size() > 2 else ""
		var len := 0.0
		if id != "" and Snd.has_voice(id): len = Snd.voice(id)
		else:
			Snd.line_started.emit(id if id != "" else "beat", who, text)
			len = 1.0 + text.length() * 0.055
			if row.size() > 3 and row[3] is Callable: row[3].call()
		await get_tree().create_timer(len + gap).timeout
