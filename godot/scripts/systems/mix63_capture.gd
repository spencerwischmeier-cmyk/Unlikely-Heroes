extends Node
## mix63 (2026-12-06): debug captures of the Master mix in context, one scripted moment per run, for the loudness
## table in docs/audio_mix.md. `-- --no-title --no-capture --no-cutscenes --save=x --mix63-cap=<moment>=<out.wav>`
## moments: plaza (stroll), market (bazaar stroll, crowd chatter), docks (stroll), fight (blaster bursts, blasts, bot
## deaths), banter (idle stretch, lines61 over the ambience), cutscene (a line over cutscene music), stack (the densest
## ambience cluster, no voice). Prints "[mix63] voice a b" = seconds (from record start) a line plays; --mix63-mute=Voice,... mutes buses, so a run
## with Voice muted gives the bed under the same window (dialogue margin = full run minus muted run).
## Not part of the game: only runs when asked for.
static var _arg := _find()
static func _find() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--mix63-cap="): return a.substr(12)
	return ""

static func wanted() -> bool: return _arg != ""

const BUSES := ["Master", "Music", "SFX", "Voice", "Amb", "World"]
var t0 := 0

func start() -> void:
	call_deferred("_run")

func _walk(pts: Array, secs: float) -> void:
	var t := 0.0
	while t < secs:
		var f: float = t / secs * (pts.size() - 1)
		var i := mini(int(f), pts.size() - 2)
		Game.player.global_position = (pts[i] as Vector3).lerp(pts[i + 1], f - i)
		Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
		t += 0.25

var _sil := ""; var _silt := 0.0
func _silence(dt: float) -> void:   # --mix63-silence=Panic,CrowdAudio : players under those nodes are paused (ablation)
	if _sil == "": return
	_silt -= dt
	if _silt > 0.0: return
	_silt = 0.4
	if AudioServer.get_bus_index("M63Null") < 0:
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "M63Null"); AudioServer.set_bus_mute(AudioServer.bus_count - 1, true)
	for n in get_tree().root.find_children("*", "", true, false):
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D): continue
		var ps := str(n.get_path())
		for k in _sil.split(","): if ps.contains(k): n.bus = "M63Null"

var _vp := false; var _vstart := 0.0
func _process(_dt: float) -> void:
	_silence(_dt)
	if t0 == 0: return
	var now := (Time.get_ticks_msec() - t0) / 1000.0
	var v: bool = Snd.voice_player != null and Snd.voice_player.playing
	if v and not _vp: _vstart = now
	if _vp and not v: print("[mix63] voice %.2f %.2f" % [_vstart, now])
	_vp = v

func _beds_near(sound: String) -> Vector3:
	var E: Node = Game.level.get_node_or_null("AmbientEmitters")
	var best := Vector3.ZERO; var bn := -1
	if E == null: return best
	for b in E.beds:
		var s = b.get("sound", "")
		if str(s).find(sound) < 0 and str(b.get("s", "")).find(sound) < 0: continue
		var k := 0
		for c in E.beds: if (c.pos as Vector3).distance_to(b.pos) < 26.0: k += 1
		if k > bn: bn = k; best = b.pos
	print("[mix63] densest ", sound, " at ", best, " beds in range ", bn)
	return best

func _run() -> void:
	var parts := _arg.split("=", true, 1)
	var what := parts[0].split(":")[0]; var path := parts[1] if parts.size() > 1 else "/tmp/mix63.wav"
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	Game.input_locked = false
	seed(63)   # the same random one-shots every run, so before/after compare
	var sp: Dictionary = Game.level.debug_spots
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--mix63-silence="): _sil = a.substr(16)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mix63-mute="):
			for b in a.substr(13).split(","): AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	var P: Vector3 = sp.plaza[0]
	Snd.music("skyharbor", 0.5)
	match what:
		"plaza": Game.player.global_position = P
		"docks": Game.player.global_position = sp.docks[0]
		"market":
			var c := _beds_near("mk_market"); Game.player.global_position = c if c != Vector3.ZERO else P
		"stack":
			var c := _beds_near("plaza_crowd"); Game.player.global_position = c if c != Vector3.ZERO else P
		_: Game.player.global_position = P
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 5.0): return   # beds fade in
	rec.set_recording_active(true); t0 = Time.get_ticks_msec()
	var pp: Vector3 = Game.player.global_position
	match what:
		"plaza": await _walk([P, P + Vector3(10, 0, -6), P + Vector3(-10, 0, -10), P + Vector3(0, 0, 8)], 24.0)
		"stack": await _walk([pp, pp + Vector3(6, 0, 0), pp + Vector3(0, 0, 6), pp], 20.0)
		"market":
			await _walk([pp, pp + Vector3(8, 0, 4), pp + Vector3(-8, 0, 6), pp], 18.0)
			Game.say("dock_intro_1", true); await get_tree().create_timer(6.0).timeout
		"docks":
			var D: Vector3 = sp.docks[0]; var D2: Vector3 = sp.get("docks_plaza", [D + Vector3(20, 0, 6)])[0]
			await _walk([D, D2, D], 18.0)
			Game.say("dock_intro_1", true); await get_tree().create_timer(6.0).timeout
		"fight":
			Snd.music("combat_a", 0.5)
			for i in 3: Game.main.spawn_bot("roller", pp + Vector3(5 + i * 2, 0, 4), Game.level.islands.plaza)
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
			for i in 40:
				Snd.play("blaster", -9, 0.07, 0.0)
				if i % 2 == 0: Snd.at("blaster", pp + Vector3(7, 1, 3), -6, 0.07, 0.0)
				if i % 5 == 4: Snd.at("explode_small", pp + Vector3(6, 0.5, 4), 0.0)
				if i % 4 == 0: Snd.at("bolt_hit", pp + Vector3(6, 0.5, 4), -6)
				if i % 5 == 0: Snd.play("step_metal", -12, 0.12)
				if i % 9 == 8: Snd.at("explode_big", pp + Vector3(5, 0.5, 5), -1)
				if i == 30: Snd.play("hurt", -2); Game.say("dock_intro_1", true)
				if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.15): return
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
			for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
		"banter":
			await _walk([P, P + Vector3(2, 0, 1)], 4.0)
			var ok := false
			Game.complete("dodger_launch")
			for k in 2:
				ok = preload("res://scripts/systems/lines61.gd").say("idle", {"area": "plaza", "force": true}) or ok
				if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 16.0): return
			print("[mix63] banter accepted=", ok)
		"cutscene":
			Game.input_locked = true; Game.cutscene_started.emit("broadcast"); Snd.music("cut_broadcast", 0.5)
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
			Game.say("cs_bc_grudd_1", true); await get_tree().create_timer(6.0).timeout
			Game.say("cs_bc_dodger_1", true); await get_tree().create_timer(6.0).timeout
			Game.input_locked = false
	if _arg.contains("list"): _dump()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	rec.set_recording_active(false)
	var w := rec.get_recording()
	if w: w.save_to_wav(path); print("[mix63] saved ", path, " ", w.get_length(), " wall=", (Time.get_ticks_msec() - t0) / 1000.0)
	get_tree().quit()

## --mix63-cap=docks:list=...  prints every player sounding at the end (bus, volume, distance to the hero, stream)
func _dump() -> void:
	var rows := []
	for n in get_tree().root.find_children("*", "", true, false):
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D): continue
		if not n.playing or n.stream_paused: continue
		var d := -1.0
		if n is AudioStreamPlayer3D: d = n.global_position.distance_to(Game.player.global_position)
		rows.append("%s vol=%.1f dist=%.1f %s %s" % [n.bus, n.volume_db, d, _nm(n.stream), n.get_path()])
	rows.sort()
	for r in rows: print("[mix63] playing ", r)

func _nm(st) -> String:
	if st == null: return "-"
	for k in Snd.streams: if Snd.streams[k] == st: return k
	for k in Snd.groups: for x in Snd.groups[k]: if Snd.streams.get(x) == st: return k + "*"
	return st.resource_path.get_file()
