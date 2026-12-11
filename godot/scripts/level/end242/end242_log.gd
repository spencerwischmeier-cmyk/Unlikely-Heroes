extends Node
## end242 timeline (`--end242-log[=out]`): everything from the Crane Bot fight to free roam after the outro, one row per event,
## seconds since the level loaded. Drive the fight with
##   --no-title --enemy-test=zone --story-from=yard --et-bot --et-kill --et-god --et-stay
## (cutscenes ON: the crane intro and the outro are part of what is timed). The run quits END_AFTER s after the outro ends.
## Rows: boss states / half health / defeat, banners, music (track, fade, why), stings, voice lines (gap to the last one,
## OVERLAP when a line starts while another plays, LATE when it waits > 3 s in the queue), cutscenes, input lock / HUD,
## saves, objective, the yard crowd (people within 45 m of the arena every 5 s), director calm / combat flags.
## Flags at the end: STALE (a fight hint / taunt line after the killing blow), SILENT (no music > 2 s outside a cutscene's own silence), COMBAT_AFTER (combat music after the boss is
## down), STUCK (input still locked or HUD hidden 3 s after the outro), OBJ (the objective still points at the boss),
## PANIC (sirens / panic theme after the boss), MARKER (the objective marker / beacons still lead somewhere), PA (Grudd's
## yard PA after the boss is down), CALM (the director / crowd / panic sirens not calm).
## After the checks Vesk is put in the Crane Yard for PA_WAIT s (the PA's own timer), then on the plaza for a marker check.
## Continue: run again with `--auto-continue` (no --no-title) on that save: the same checks 3 s after the save is restored.
var PA_WAIT := 70.0   # `--end242-pa=<s>`: shorter (stills runs)

var out := ""
var rows: Array = []
var t := 0.0
var flags := { STALE = 0, SILENT = 0, COMBAT_AFTER = 0, STUCK = 0, OBJ = 0, OVERLAP = 0, LATE = 0, PANIC = 0, MARKER = 0, PA = 0, CALM = 0 }
var _track := "-"
var _fade := -1.0
var _boss: Node = null
var _bstate := ""
var _half := false
var _down_t := -1.0
var _outro_end := -1.0
var _cut := ""
var _locked := false
var _hud := true
var _banner := ""
var _obj := ""
var _sting_pos := 0.0
var _line_end := -1.0
var _line_id := ""
var _silent_t := 0.0
var _save_mt := 0
var _crowd_t := 0.0
var _calm := false
var _combat := false
var _stuck_said := false
var _done := false
var _free_t := -1.0     # when the free-roam checks run (outro end or Continue + 3 s)
var _phase := 0

var _nocuts := false
var shots := ""        # `--end242-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, best with --no-cutscenes): stills
var _shot_at := {}     # name -> time

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_nocuts = OS.get_cmdline_user_args().has("--no-cutscenes")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--end242-log="): out = a.substr(13)
		if a.begins_with("--end242-shots="): shots = a.substr(15)
		if a.begins_with("--end242-pa="): PA_WAIT = a.substr(12).to_float()
	Game.boss_defeated.connect(func(n): _row("BOSS DEFEATED %s" % n); if n == "CRANE BOT": _down_t = t; _shot_at["2_scrapped"] = t + 0.6; _shot_at["3_calm"] = t + 3.5)
	Game.boss_started.connect(func(n): _row("boss started %s" % n))
	Game.zone_cleared.connect(func(id): _row("zone cleared %s" % id))
	Game.level_complete.connect(func(id): _row("level_complete %s" % id); if _nocuts: _outro_end = t)
	Game.cutscene_started.connect(func(id): _cut = id; _row("cutscene start %s" % id))
	Game.cutscene_finished.connect(func(id): _cut = ""; _row("cutscene end %s" % id); if id == "outro": _outro_end = t)
	Game.objective_set.connect(func(id, txt): _row("objective %s: %s" % [id, txt]))
	Game.progress_restored.connect(func(z): _row("progress restored (%d zones)" % z.size()); if Game.is_complete("yard") and _free_t < 0.0: _down_t = t; _free_t = t + 3.0)
	Snd.line_started.connect(_on_line)

func _row(s: String) -> void:
	var line := "%7.1f  %s" % [t, s]
	rows.append(line); print("[end242] ", line)

func _on_line(id: String, speaker: String, text: String) -> void:
	var gap := t - _line_end if _line_end >= 0.0 else -1.0
	var tag := ""
	if _line_end > t + 0.05: tag = "  OVERLAP with %s" % _line_id; flags.OVERLAP += 1
	var vp: AudioStreamPlayer = Snd.voice_player
	var len := vp.stream.get_length() if vp and vp.stream else 2.0
	_line_end = t + len; _line_id = id
	if (_bstate == "dying" or (_down_t >= 0.0 and _outro_end < 0.0)) and (id.contains("First") or id.begins_with("boss_") or id.begins_with("bp_grudd") or id.contains("deck")):
		flags.STALE += 1; tag += "  STALE (boss already going down)"
	if id.begins_with("yard_pa") and _down_t >= 0.0: flags.PA += 1; tag += "  PA after the boss"
	_row("line %-26s %-7s %4.1f s  gap %s%s  \"%s\"" % [id, speaker, len, ("%.1f s" % gap) if gap >= 0.0 else "-", tag, text.left(60)])

func _process(dt: float) -> void:
	t += dt
	_shots()
	# boss
	if _boss == null or not is_instance_valid(_boss):
		var bs := get_tree().get_nodes_in_group("boss")
		_boss = bs[0] if bs.size() > 0 else null
	if _boss and is_instance_valid(_boss):
		var s := String(_boss.get("state"))
		if s != _bstate:
			_bstate = s; _row("boss state %s  hp %.0f" % [s, float(_boss.get("hp"))])
			if s == "dying": _shot_at["1_dying"] = t + 0.8
		if not _half and _boss.get("phase") == 2: _half = true; _row("boss phase 2")
	# music
	var tr: String = Snd.track
	if tr != _track:
		var why := "cutscene " + _cut if _cut != "" else ("adaptive" if Snd.adaptive else "plain")
		var d: Node = Snd.director
		var info := ""
		if d: info = "  area %s calm %s combat %s" % [d.get("area"), d.get("calm"), d.get("combat")]
		var tk: Dictionary = Snd.tracks.get(tr, {})
		var fade := 1.0 / float(tk.get("rate", 1.0)) if tk.has("rate") and float(tk.get("rate", 0.0)) > 0.0 else 0.0
		_row("music %s -> %s  (%s, fade %.1f s)%s" % [_track, tr if tr != "" else "(none)", why, fade, info])
		if _down_t >= 0.0 and tr.begins_with("combat_"): flags.COMBAT_AFTER += 1; _row("  COMBAT_AFTER")
		if _down_t >= 0.0 and tr.begins_with("area_") and not tr.ends_with("_calm") and _cut == "": flags.PANIC += 1; _row("  PANIC theme after the boss")
		_track = tr
	var total := 0.0
	for k in Snd.tracks: total += float(Snd.tracks[k].get("fade", 0.0))
	if total < 0.05 and _cut == "" and _down_t >= 0.0:
		_silent_t += dt
		if _silent_t > 2.0 and _silent_t - dt <= 2.0: flags.SILENT += 1; _row("SILENT: no music for 2 s (track '%s')" % tr)
	else: _silent_t = 0.0
	var d2: Node = Snd.director
	if d2:
		if bool(d2.get("calm")) != _calm: _calm = bool(d2.get("calm")); _row("director calm %s" % _calm)
		if bool(d2.get("combat")) != _combat: _combat = bool(d2.get("combat")); _row("director combat %s" % _combat)
	# stings
	var sp: AudioStreamPlayer = Snd.sting_player
	if sp and sp.playing:
		var p := sp.get_playback_position()
		if _sting_pos == 0.0 or p < _sting_pos - 0.05:
			_row("sting %s%s" % [sp.stream.resource_path.get_file().get_basename(), "  over line " + _line_id if Snd.talking() else ""])
		_sting_pos = maxf(p, 0.001)
	else: _sting_pos = 0.0
	# input / HUD / banner / objective
	if Game.input_locked != _locked: _locked = Game.input_locked; _row("input %s" % ("locked" if _locked else "free"))
	if Game.hud:
		if Game.hud.visible != _hud: _hud = Game.hud.visible; _row("HUD %s" % ("shown" if _hud else "hidden"))
		var b := String(Game.hud.get("banner_title"))
		if float(Game.hud.get("banner_t")) > 3.0 and b != _banner: _banner = b; _row("banner %s / %s" % [b, Game.hud.get("banner_sub")])
		if float(Game.hud.get("banner_t")) <= 0.0: _banner = ""
		var o := String(Game.hud.get("obj_text"))
		if o != _obj: _obj = o; _row("HUD objective: %s" % o)
	# saves
	if FileAccess.file_exists(Game.SAVE_PATH):
		var mt := FileAccess.get_modified_time(Game.SAVE_PATH)
		if mt != _save_mt:
			if _save_mt != 0: _row("save written (story finished %s, yard done %s)" % [Game.story.get("finished") if Game.story else "?", Game.is_complete("yard")])
			_save_mt = mt
	# crowd
	_crowd_t -= dt
	if _crowd_t <= 0.0 and _down_t >= 0.0:
		_crowd_t = 5.0
		var c := 0
		var ap := Vector3(28, 0, -97)
		var cr: Node = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
		var mood := ""
		if cr:
			mood = " (crowd calm %s)" % cr.get("calm")
			for pp in cr.get("people"):
				var n = pp.get("node")
				if is_instance_valid(n) and n.visible and ((n as Node3D).global_position - ap).length() < 45.0: c += 1
		_row("yard people within 45 m: %d%s" % [c, mood])
	# after the outro
	if _outro_end >= 0.0 and _free_t < 0.0: _free_t = _outro_end + 3.0
	if _free_t >= 0.0 and t >= _free_t:
		match _phase:
			0:
				_phase = 1; _free_checks("free roam")
				var st: Node = Game.story
				var z: Dictionary = st.zones[st.index] if st and st.index >= 0 and st.index < st.zones.size() else {}
				var yz: Array = st.zones.filter(func(q): return q.id == "yard") if st else []
				if yz.size() > 0:
					var c: Vector2 = (yz[0].rect as Rect2).get_center()
					Game.player.global_position = Vector3(c.x, float(yz[0].get("y", 0.0)) + 0.3, c.y); Game.player.velocity = Vector3.ZERO
					_row("Vesk put in the Crane Yard for %.0f s (PA check)" % PA_WAIT)
			1:
				if t >= _free_t + PA_WAIT:
					_phase = 2
					var pz: Array = Game.story.zones.filter(func(q): return q.id == "plaza")
					var pc: Vector2 = (pz[0].rect as Rect2).get_center() if pz.size() > 0 else Vector2.ZERO
					Game.player.global_position = Vector3(pc.x, float(pz[0].get("y", 0.0)) + 0.3 if pz.size() > 0 else 0.3, pc.y); Game.player.velocity = Vector3.ZERO
					_row("Vesk put on the plaza (marker check)")
			2:
				if t >= _free_t + PA_WAIT + 4.0:
					_phase = 3; _free_checks("plaza")
			3:
				if t >= _free_t + PA_WAIT + 5.5: _phase = 4; _finish(); get_tree().quit()

func _shots() -> void:
	if shots == "": return
	for k in _shot_at.keys():
		if t >= float(_shot_at[k]):
			_shot_at.erase(k)
			var img := get_viewport().get_texture().get_image()
			if img: img.save_png("%s_%s.png" % [shots, k]); _row("still %s_%s.png" % [shots, k])

func _free_checks(where: String) -> void:
	_shot_at["4_" + where.replace(" ", "_")] = t + 0.5
	var st: Node = Game.story
	var stuck := Game.input_locked or (Game.hud and not Game.hud.visible) or Game.player.process_mode == Node.PROCESS_MODE_DISABLED
	if stuck: flags.STUCK += 1
	_row("%s: input %s, HUD %s, Vesk at %s%s" % [where, "locked" if Game.input_locked else "free", Game.hud.visible if Game.hud else "?",
		Game.player.global_position.snapped(Vector3(0.1, 0.1, 0.1)), "  STUCK" if stuck else ""])
	_row("  story finished %s active %s index %d boss_dropped %s" % [st.get("finished"), st.get("active"), int(st.get("index")), st.get("boss_dropped")])
	var o := _obj.to_lower()
	if o.contains("crane") or o.contains("whatever is in"): flags.OBJ += 1; _row("  OBJ: objective still points at the boss (%s)" % _obj)
	var w = Game.hud.call("_objective_world") if Game.hud and Game.hud.has_method("_objective_world") else null
	if w != null: flags.MARKER += 1; _row("  MARKER: objective marker / beacons still lead to %s" % [w])
	var d: Node = Snd.director
	var pn: Node = Game.level.get_node_or_null("Panic") if Game.level else null
	var cr: Node = pn.get_node_or_null("Crowd") if pn else null
	var calm_ok := d != null and (bool(d.get("calm")) or Snd.track.ends_with("_calm")) and (pn == null or bool(pn.get("calm"))) and (cr == null or bool(cr.get("calm")))
	if not calm_ok: flags.CALM += 1
	_row("  music %s, director calm %s, panic calm %s, crowd calm %s%s" % [Snd.track, d.get("calm") if d else "?", pn.get("calm") if pn else "-",
		cr.get("calm") if cr else "-", "" if calm_ok else "  CALM: not calm"])

func _finish() -> void:
	if _done: return
	_done = true
	var s := "[end242] boss down at %.1f, outro ended at %.1f | " % [_down_t, _outro_end]
	for k in flags: s += "%s %d  " % [k, flags[k]]
	print(s)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n" + s + "\n")

func _exit_tree() -> void:
	_finish()
