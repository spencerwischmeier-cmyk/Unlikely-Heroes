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
##   also_at   Array    more Vector3 spots that count as `at` (flow34: a beat missed at one spot can fire at the next)
##   cut       String   a cutscene id to play (systems/cutscenes.gd; scripts register theirs with
##                      Cutscenes.register_scene). With cutscenes off (--no-cutscenes, --no-cut-<id>) the beat's
##                      `talk` plays as ordinary in-game lines instead, so the story point still lands.
##   talk      Array    in-game lines, in order: [speaker, text, voice id] (voiced when the .ogg exists, a subtitle
##                      otherwise), or a Callable (an action between lines; may return a float: seconds to wait)
##   gap       float    seconds between talk lines (default 0.35)
##   start     Callable run as the beat fires (before its talk), e.g. to set actors moving
##   quiet     bool     wait for quiet: no cutscene, nobody talking, no story fight close by (default true)
##   wait_setpiece bool (flow34) quiet also means no set piece running (the drum chase is no time to read a notice);
##                      `--no-f34-notice` / `--no-flow34` ignore it
##   stale     Callable run once if the beat can no longer fire (its `before` zone is done first), e.g. to clear props
## A beat never fires during a cutscene or while another beat is talking.
## `--no-story-beats` turns the runner off; `--beat-log` prints each beat as it fires;
## `--story-auto` fires a beat as soon as its gate is open (wherever Vesk is, without waiting for quiet), and the
## flow test waits while a beat is talking (story.gd _debug_step), so it plays them all.
## `--beat-tour=<dir>` (stills, with --no-bots): stands Vesk at each beat's `view` ([pos, yaw] or a list of them),
## saves <dir>/<id>_<n>.png after a moment and quits (`--beat-tour-only=<id>`: one beat; `--beat-tour-map`: plans too).

const F850 := preload("res://scripts/level/f850/f850.gd")
const P32 := preload("res://scripts/polish32.gd")
const S495 := preload("res://scripts/level/story495/story495.gd")
var beats: Array = []
var busy := false          # a beat's talk is playing
var _tick := 0.0
var _off := OS.get_cmdline_user_args().has("--no-story-beats")
var _log := OS.get_cmdline_user_args().has("--beat-log")
var _pace := OS.get_cmdline_user_args().has("--flow-pace")
## (flow34) a beat Vesk came by while the cast was talking stays due out to LATCH_R x its radius (at least LATCH_MIN m),
## so it fires when the talk ends instead of being lost (the gardens' clear lines ran over the whole haul spot, r 6, for
## a player heading straight for the mast). `--no-f34-latch` (or `--no-flow34`) turns it off.
const LATCH_R := 2.5
const LATCH_MIN := 18.0
var _latch_on := not (OS.get_cmdline_user_args().has("--no-f34-latch") or OS.get_cmdline_user_args().has("--no-flow34"))
var _sp_quiet := not (OS.get_cmdline_user_args().has("--no-f34-notice") or OS.get_cmdline_user_args().has("--no-flow34"))

func _ready() -> void:
	if _off: return
	# the level is built before the systems are added
	if Game.level and "story_beats" in Game.level: beats = Game.level.story_beats
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beat-tour="): _tour.call_deferred(a.substr(12))

## f1037: Continue has just read the save (menus.gd): a beat it has seen is over, and what stood there for it is gone
func reload_from_save() -> void:
	if not preload("res://scripts/level/f1037/f1037.gd").ON: return
	for b in beats:
		if seen(b.id) and not b.get("_staled", false) and b.get("stale") is Callable:
			b["_staled"] = true
			(b.stale as Callable).call()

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
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	while Game.input_locked:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--beat-tour-only="): only = a.substr(17)
	for b in beats:
		if only != "" and b.id != only: continue
		var views: Array = b.get("view", [])
		if not views.is_empty() and not (views[0] is Array): views = [views]
		for i in views.size():
			var v: Array = views[i]
			_place(v[0], v[1], v[2] if v.size() > 2 else -0.08)
			for k in 50:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			_place(v[0], v[1], v[2] if v.size() > 2 else -0.08)
			for k in 10:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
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
			for k in 20:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			get_viewport().get_texture().get_image().save_png("%s/%s_map%d.png" % [dir, b.id, ci])
			cam.queue_free()
			for k in 2:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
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

func _quiet(b: Dictionary = {}) -> bool:
	if Game.input_locked or Snd.talking(): return false
	if S495.beat_waits(b): return false   # story495: not on top of a clear, a fight or someone's line
	if _sp_quiet and b.get("wait_setpiece", false):
		var sp: Node = Game.main.get_node_or_null("Setpieces") if Game.main else null
		if sp and sp.has_method("running") and sp.running(): return false
	var st = Game.story
	if st and st.active and Game.player:
		for bot in st.alive:
			if is_instance_valid(bot) and not bot.dead and bot.global_position.distance_to(Game.player.global_position) < 25.0: return false
	return true

func _near(b: Dictionary, p: Vector3, latched := false) -> bool:
	var at: Vector3 = b.get("at", Vector3.INF)
	if at == Vector3.INF: return true
	var r := float(b.get("r", 6.0))
	if latched: r = maxf(r * LATCH_R, LATCH_MIN)
	for a: Vector3 in [at] + b.get("also_at", []):
		if Vector2(p.x - a.x, p.z - a.z).length() < r and absf(p.y - a.y) < float(b.get("y_range", 4.0)) * (2.0 if latched else 1.0): return true
	return false

func _process(dt: float) -> void:
	if beats.is_empty() or busy or Game.player == null: return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	# (flow34: `--flow-pace` walks Vesk along the route, so the beats keep their real range and quiet rules)
	var auto: bool = Game.story != null and Game.story.get("debug_auto") == true and not _pace
	var p: Vector3 = Game.player.global_position
	for b in beats:
		if seen(b.id) or OS.get_cmdline_user_args().has("--no-beat-" + b.id): continue
		if not _gate_open(b):
			var before: String = b.get("before", "")
			if before != "" and Game.is_complete(before) and not b.get("_staled", false):
				b["_staled"] = true
				if b.get("stale") is Callable: (b.stale as Callable).call()
			continue
		if not auto and not _near(b, p, b.get("_latched", false)): continue
		if b.get("quiet", true) and not auto and not _quiet(b):
			# (flow34 latch) came by while someone was talking: it stays due a little way on, so walking past
			# the spot mid-sentence does not lose the beat
			if _latch_on: b["_latched"] = true
			return
		if Game.input_locked: return
		fire(b)
		return

## Fire a beat now (also for tests): its start action, then its cutscene or its talk.
func fire(b: Dictionary) -> void:
	var cut: String = b.get("cut", "")
	var scene: bool = cut != "" and _cut_plays(cut)
	_data()["beat:" + b.id] = true
	if scene: F850.began(b.id)      # f850: the game closed during the scene: it is still due
	Game.save()
	if _log: print("[beat] %s fires (cut %s)" % [b.id, b.get("cut", "-")])
	busy = true
	var start = b.get("start")
	if start is Callable: start.call()
	if scene:
		Game.cutscene_started.emit(cut)
		while true:
			var done: String = await Game.cutscene_finished
			if done == cut: break
		F850.ended()
	else:
		await talk(b.get("talk", []), float(b.get("gap", 0.35)), b)
	busy = false
	if _log: print("[beat] %s done" % b.id)

func _cut_plays(id: String) -> bool:
	var a := OS.get_cmdline_user_args()
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	return cs != null and Game.main.has_method("has_cutscenes") and Game.main.has_cutscenes() \
		and not a.has("--no-cutscenes") and not a.has("--no-cut-" + id) and cs.get("playing") == ""

func _on_line_started(lid, _sp, _t, started: Dictionary) -> void: started[lid] = true

## Play lines in order (each waits for the one before); a Callable entry runs between lines. With a beat `b`, the
## rest is dropped once the beat goes stale (its `before` zone is done: the moment has passed).
## polish32 (`--no-polish32-pair`): when a voiced line is followed straight away by another, the second is queued at
## the front of the voice queue as the first starts, with the voice channel held for the gap between them, so a
## bark or a zone line that comes up meanwhile waits until the pair is done instead of landing between them
## (--no-cutscenes had Vesk's outbound reply a minute after Dodger's line). (`--no-polish32-chatter`): a line
## with no voice (the crew bots' subtitles) waits for quiet like a voiced one, then holds the voice channel
## while it shows, so nobody talks over it.
func talk(rows: Array, gap := 0.35, b: Dictionary = {}) -> void:
	var pair := P32.on("pair")
	var quiet_subs := P32.on("chatter")
	var started := {}
	var on_line := _on_line_started.bind(started)   # fix165: a method on this node (not a lambda), so it goes when the node does (a lambda outlived the scene)
	Snd.line_started.connect(on_line)
	var queued := ""          # the id put at the front of the voice queue for the next row
	for ri in rows.size():
		var row = rows[ri]
		if not b.is_empty() and (not _gate_open(b) or S495.beat_broken(b)): break   # story495: a set piece began under it
		if row is Callable:
			var w = row.call()
			if (w is float and w > 0.0) and not await preload("res://scripts/level/flake265/flake265.gd").wait(self, w): return
			continue
		var who: String = row[0]; var text: String = row[1]; var id: String = row[2] if row.size() > 2 else ""
		var voiced := id != "" and Snd.has_voice(id)
		if not (voiced and id == queued):
			# wait out cutscenes, and whoever is talking (a Dodger call, a PA; at most 12 s); a subtitle with no
			# voice waits for the PA's hold too, and longer
			var guard := 0.0
			var cap := 12.0 if voiced or not quiet_subs else 30.0
			while Game.input_locked or (guard < cap and (Snd.talking() or (not voiced and quiet_subs and _voice_busy() and not S495.floor_held()))):
				await get_tree().create_timer(0.2, not preload("res://scripts/level/f939/f939.gd").ON).timeout; guard += 0.2
			if not b.is_empty() and not _gate_open(b): break
		var len := 0.0
		if voiced:
			# (a PA's hold keeps the voice player busy with silence: then the line queues, so time it from its start)
			if id == queued:
				len = (load(Snd.vpath(id)) as AudioStream).get_length()
			else:
				started.erase(id)
				len = Snd.voice(id)
				S495.to_front(id)   # story495: the beat keeps its order over lines asked for meanwhile
			queued = ""
			var w := 0.0
			while not started.has(id) and w < 30.0:
				await get_tree().create_timer(0.1, not preload("res://scripts/level/f939/f939.gd").ON).timeout; w += 0.1
			var began := started.has(id)
			started.erase(id)
			var nxt = rows[ri + 1] if ri + 1 < rows.size() else null
			if pair and nxt is Array and (nxt as Array).size() > 2 and Snd.has_voice(nxt[2]) and Snd.voice_player:
				queued = nxt[2]
				started.erase(queued)
				Snd.voice_queue.erase(queued)
				if began:
					Snd.voice_queue.push_front(queued)
					var rem := len - Snd.voice_player.get_playback_position() if Snd.talking() else 0.0
					Snd.hold_voice(maxf(0.0, rem) + gap)
				else:
					# still waiting in the queue (a long run of story lines): the reply goes right behind it
					var k := Snd.voice_queue.find(id)
					if k >= 0: Snd.voice_queue.insert(k + 1, queued)
					else: Snd.voice_queue.push_front(queued)
		else:
			len = 1.0 + text.length() * 0.055
			if quiet_subs: Snd.hold_voice(S495.hold_for(len + gap - 0.1))   # (ends just before the next row looks)
			Snd.line_started.emit(id if id != "" else "beat", who, text)
			if row.size() > 3 and row[3] is Callable: row[3].call()
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, len + gap): return
	if queued != "" and not started.has(queued): Snd.voice_queue.erase(queued)   # the beat went stale meanwhile
	if Snd.line_started.is_connected(on_line): Snd.line_started.disconnect(on_line)
	S495.beat_over()

## the voice channel is busy: a line, or a hold's silence (a PA on the yard loudspeaker)
func _voice_busy() -> bool:
	return Snd.voice_player != null and Snd.voice_player.playing
