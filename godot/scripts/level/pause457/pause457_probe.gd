extends Node
## pause457 probe (dev): `--pause457-probe[=state,state]` (with --no-title --no-capture --save=<name>; bots and
## cutscenes as the states need them). For each state it sets the moment up, then pauses through the real menu
## (open_pause, the progress page and the settings page opened and closed, ~1.5 s of real time paused) and resumes
## with close_pause, the way a player would. Snapshots, diffed:
##   S0  the physics tick before the pause          Sp  while paused (after the tabs)
##   S1  the first physics tick after the resume    S2  1.0 s of game time after the resume (duck, subtitles)
## A snapshot holds every script variable (numbers, bools, strings, vectors) of Vesk, combat, the camera, FX, Snd,
## the HUD, the story, the knockout and the plaza PA, plus Engine.time_scale, every audio player in the tree
## (playing / paused / position), every bus volume and the held input actions.
## Checks per state (one "[p457] CHECK <state> <check> PASS|FAIL" line each):
##   frozen    nothing of the game's own moved while paused (Sp vs S0; the menu's own duck and UI animation aside)
##   state     Vesk's position, velocity and move state and the game timers at S1 are S0 plus at most two physics
##             ticks (not reset, not advanced by the time spent paused)
##   time scale  Engine.time_scale at S1 is the one at S0 (a hit-stop, a slow-mo, the knockout's fall)
##   audio     every sound playing at S0 is still playing at S1 at its S0 spot (+- 2 ticks; not restarted, not
##             run on under the menu, not doubled)
##   duck      the music bus, its low-pass and Snd's menu duck are back where they were by S2
##   subs      the subtitle on screen at S0 is the same at S1 with the same time left (+- 2 ticks)
##   input     the actions held at S0 are held at S1, and no press fired on the resume (no jump / dash / fire)
##   (voice_timer) a cast line asked for under the menu (and a world sound) waits, and plays after the resume
## "[p457] DIFF <state> <when> <key> <a> -> <b>" lists what moved; "[p457] RESULT ..." ends the run.
const STATES := ["idle", "jump", "dash", "glide", "rail", "swing", "lift", "voice", "pa", "hitstop", "slowmo", "shake",
	"rumble", "pickup", "toast", "knockout", "wave", "pa_ding", "voice_timer", "cutscene"]
## `--pause457-probe=boss` with --story-from=yard: the Crane Bot's drop into the arena (pauses at its first moment
## with the controls free) and the fight a few seconds on

var only: Array = []
## (`--pause457-break` moves Vesk under the menu on purpose, `--no-pause457` drops the pass: both must end FAILED)
var control := OS.get_cmdline_user_args().has("--pause457-control")   # the same states and snapshots, no pause (what plain play does over the same ticks)
var fails: Array = []
var table := {}
var tick := 0
var _gt := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pause457-by="): by = a.substr(14)
		if a.begins_with("--pause457-probe="): only = Array(a.substr(17).split(",", false))
	_run.call_deferred()

func _physics_process(dt: float) -> void:
	if not get_tree().paused: tick += 1; _gt += dt

func _menus() -> Node: return Game.main.get_node_or_null("Menus") if Game.main else null

func _ticks(n: int) -> void:
	var t0 := tick
	while tick < t0 + n: await get_tree().physics_frame

func _real_frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _until(c: Callable, secs: float) -> bool:
	var g0 := _gt
	while _gt - g0 < secs:
		if c.call(): return true
		await get_tree().physics_frame
	return c.call()

# ---------------------------------------------------------------- snapshot
func _vars(o: Object, pre: String, out: Dictionary) -> void:
	if o == null or not is_instance_valid(o): return
	for p in o.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
		var v = o.get(p.name)
		match typeof(v):
			TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_VECTOR3: out[pre + p.name] = v

func _snap() -> Dictionary:
	var s := {}
	var pl = Game.player
	_vars(pl, "vesk.", s)
	if pl: s["vesk.pos"] = pl.global_position; s["vesk.vel"] = pl.velocity
	_vars(Game.combat, "combat.", s)
	_vars(Game.cam, "cam.", s)
	_vars(FX, "fx.", s)
	_vars(Snd, "snd.", s)
	_vars(Game.hud, "hud.", s)
	_vars(Game.story, "story.", s)
	var ko: Node = Game.main.get_node_or_null("Knockout") if Game.main else null
	_vars(ko, "ko.", s)
	if ko and ko.get("fade"): s["ko.fade_a"] = (ko.fade as ColorRect).color.a
	var pz: Node = Game.level.find_child("PlazaLife", true, false) if Game.level else null
	_vars(pz, "pa.", s)
	s["engine.time_scale"] = Engine.time_scale
	s[FRAMES] = Vector2i(Engine.get_process_frames(), Engine.get_physics_frames())
	s["game.input_locked"] = Game.input_locked
	if Game.combat and "pickups" in Game.combat:
		s["combat.pickups_n"] = (Game.combat.pickups as Array).size()
		var i := 0
		for p in Game.combat.pickups:
			if p.node and is_instance_valid(p.node): s["pickup%d.pos" % i] = (p.node as Node3D).global_position; s["pickup%d.vel" % i] = p.vel
			i += 1
	if Game.level and "movers" in Game.level:
		for m in Game.level.movers: if m.body and is_instance_valid(m.body): s["mover.%s.pos" % m.id] = (m.body as Node3D).global_position; s["mover.%s.t" % m.id] = float(m.t)
	for n in get_tree().root.find_children("*", "", true, false):
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D:
			if (n.playing or n.stream_paused) and n.stream:
				var k := "audio.%s|%s|%d" % [String(n.get_parent().name), n.stream.resource_path.get_file() if n.stream.resource_path != "" else n.stream.get_class(), n.get_instance_id() % 100000]
				if Snd.loops.values().has(n): k = "audio.LOOP|" + k.substr(6)
				elif (n is AudioStreamPlayer and Snd.music_players.has(n)) or str(n.bus) in ["Music", "Amb"] or n == Snd.loops.get("wind_loop") or n == Snd.loops.get("city_loop"): k = "audio.MUSIC|" + k.substr(6)
				s[k] = { pos = n.get_playback_position(), playing = n.playing, held = n.stream_paused, len = n.stream.get_length() }
	for b in AudioServer.bus_count: s["bus.%s" % AudioServer.get_bus_name(b)] = AudioServer.get_bus_volume_db(b)
	var held: Array = []
	for a in InputMap.get_actions():
		if not String(a).begins_with("ui_") and Input.is_action_pressed(a): held.append(String(a))
	held.sort()
	s["input.held"] = ",".join(held)
	return s

## what moved between two snapshots: [key, a, b] (floats over tol, vectors over vtol)
static func _diff(a: Dictionary, b: Dictionary, tol := 0.0005, vtol := 0.001) -> Array:
	var out: Array = []
	for k in a:
		if not b.has(k): out.append([k, a[k], "<gone>"]); continue
		var x = a[k]; var y = b[k]
		var moved := false
		match typeof(x):
			TYPE_FLOAT, TYPE_INT: moved = absf(float(x) - float(y)) > tol
			TYPE_VECTOR2, TYPE_VECTOR3: moved = (x - y).length() > vtol
			TYPE_DICTIONARY: moved = absf(float(x.pos) - float(y.pos)) > 0.02 or x.playing != y.playing
			_: moved = str(x) != str(y)
		if moved: out.append([k, x, y])
	for k in b: if not a.has(k): out.append([k, "<none>", b[k]])
	return out

# ---------------------------------------------------------------- the cycle
## UI-side keys that are meant to move while the menu is up (the menu's own duck and animation, real-time clocks)
## (cam._scan_t / _quiet_t: the threat scan's 0.15 s period, it fires on whichever tick it falls)
## (cam._clear_t: how long the lens has been clear; any tick of play in which something squeezes the boom sets it to 0)
## (snd.sting_* / snd.impact: a music sting and the music ducks under it and under big hits; the music plays on under the menu, by design)
const UI_KEYS := ["snd.impact", "snd.sting_", "cam._scan_t", "cam._quiet_t", "cam._clear_t", "engine.time_scale", "snd.track", "snd.music_name", "snd.adaptive", "cam._sight", "snd.menu_amt", "snd.menu_duck", "bus.Music", "hud.", "cam.title", "snd._", "snd.duck", "fx.t_real",
	"vesk.aim_point", "vesk._prev_hv", "vesk.jet_power", "cam._boom_v", "vesk._r637_at"]   # (the aim ray, last tick's speed, the jet's
	# fall-off on the glide's tick and the boom spring's speed (per drawn frame, not per tick): they jump the same in a
	# --pause457-control run, no pause; jet_power to the same digits. _r637_at: where he stood when the pads near him were last listed)
## t787: a script variable that holds a frame number (when a cached answer was worked out: _r637_f, _aim_f, _sw_f) follows the engine's
## frame count, which runs on under the menu. It is known by its value: within STAMP frames of the count, both before and after
const FRAMES := "frames"
const STAMP := 90
func _stamp(k: String, a: Dictionary, b: Dictionary) -> bool:
	if not (a.get(k) is int and b.get(k) is int) or not k.contains("_") or not k.ends_with("_f"): return false
	for i in 2: if absi(int(a[k]) - a[FRAMES][i]) <= STAMP and absi(int(b[k]) - b[FRAMES][i]) <= STAMP: return true
	return false

func _ui(k: String) -> bool:
	for p in UI_KEYS: if k.begins_with(p): return true
	return false

func _cycle(st: String) -> void:
	var m := _menus()
	await get_tree().physics_frame
	if not m._can_pause():
		print("[p457] %s: the pause menu can't open here (input locked %s, paused %s): nothing to resume" % [st, Game.input_locked, get_tree().paused])
		table[st] = { pause = "refused (by design)" }
		_check(st, "pause refused, nothing moves", true)
		return
	var sm1 := _snap()
	await get_tree().physics_frame
	var s0 := _snap()
	if Snd.voice_player and Snd.voice_player.stream: print("[p457] %s: voice %s playing %s held %s at %.2f, subtitle '%s' %.2f s left" % [st, Snd.voice_player.stream.resource_path.get_file(), Snd.voice_player.playing, Snd.voice_player.stream_paused, Snd.voice_player.get_playback_position(), Game.hud.sub_text, Game.hud.sub_t])
	var t0 := tick
	var r0 := Time.get_ticks_usec()
	var r_open := Time.get_ticks_usec()
	var sp := s0
	var r_close := r_open
	if control:
		await get_tree().physics_frame
	elif by != "":      # f1062: the shop or the level-up card stops the game instead of the menu
		if not await _other(st): return
		sp = _sp
		r_close = Time.get_ticks_usec()
		while get_tree().paused: await get_tree().physics_frame
		await get_tree().physics_frame
	else:
		m.open_pause()
		await _real_frames(20)
		m._open_progress(); await _real_frames(15); m._close_progress()
		m._open_settings(); await _real_frames(15); m._close_settings()
		if _during.is_valid(): _during.call(); _during = Callable()
		await _real_frames(40)
		if OS.get_cmdline_user_args().has("--pause457-break"): Game.player.global_position += Vector3(0.6, 0, 0)     # t787: the probe's own check: "frozen" and "state" must fail
		sp = _snap()
		if Snd.voice_player and Snd.voice_player.stream: print("[p457] %s paused: voice playing %s held %s at %.2f, subtitle %.2f s left" % [st, Snd.voice_player.playing, Snd.voice_player.stream_paused, Snd.voice_player.get_playback_position(), Game.hud.sub_t])
		if OS.get_cmdline_user_args().has("--pause457-audio-list"):
			for n in get_tree().root.find_children("*", "", true, false):
				if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.playing and not n.stream_paused and n.stream:
					print("[p457] UNDER MENU %s %s bus %s pos %.2f/%.2f vol %.1f" % [n.get_path(), n.stream.resource_path if n.stream.resource_path != "" else str(n.stream), n.bus, n.get_playback_position(), n.stream.get_length(), n.volume_db])
		r_close = Time.get_ticks_usec()
		m.close_pause()
		while get_tree().paused: await get_tree().physics_frame
		await get_tree().physics_frame

	var s1 := _snap()
	var r1 := Time.get_ticks_usec()
	var dt_ticks := tick - t0
	await _until(func(): return false, 1.0)
	var s2 := _snap()
	# ---- frozen while paused
	var dp := _diff(s0, sp).filter(func(d): return not _ui(d[0]) and not str(d[0]).begins_with("audio.") and not str(d[0]).begins_with("bus.") and d[0] != "game.input_locked" and d[0] != FRAMES)
	for d in dp: print("[p457] DIFF %s paused %s %s -> %s" % [st, d[0], d[1], d[2]])
	_check(st, "frozen", dp.is_empty(), "%d moved" % dp.size())
	# ---- state after the resume: S1 is S0 plus the ticks that ran (each value at its own rate, read from S1 -> S2,
	# 1 s of play after): not reset, not advanced by the time spent paused
	var lim := float(dt_ticks) / float(Engine.physics_ticks_per_second)
	var bad: Array = []
	for d in _diff(s0, s1):
		var k: String = d[0]
		if _ui(k) or k == FRAMES or _stamp(k, s0, s1) or k.begins_with("audio.") or k.begins_with("bus.") or k == "input.held": continue
		var x = d[1]; var y = d[2]
		var z = s2.get(k, y)
		var w = sm1.get(k, x)
		if (x is float or x is int) and (y is float or y is int) and (w is float or w is int):
			var step := absf(float(x) - float(w))      # what it moved in the tick before the pause
			if absf(float(y) - float(x)) <= step * float(dt_ticks) * 2.0 + 0.02: continue
		if (x is float or x is int) and (y is float or y is int) and (z is float or z is int):
			var rate := absf(float(z) - float(y))      # per second of play
			if absf(float(y) - float(x)) <= rate * lim * 2.5 + 0.02: continue
		elif x is Vector3 and y is Vector3 and w is Vector3 and (y - x).length() <= (x - w).length() * float(dt_ticks) * 2.0 + 0.03: continue
		elif x is Vector3 and y is Vector3 and z is Vector3:
			var vk := k.replace(".pos", ".vel")
			if k.ends_with(".pos") and s0.has(vk) and (y - x).length() <= (s0[vk] as Vector3).length() * lim * 1.5 + 0.03: continue
			if k.ends_with(".vel") and (y - x).length() <= 40.0 * lim + 0.05: continue
			if (y - x).length() <= (z - y).length() * lim * 2.5 + 0.03: continue
		elif x is Vector2 and y is Vector2 and z is Vector2:
			if (y - x).length() <= (z - y).length() * lim * 2.5 + 0.03: continue
		bad.append(d)
	for d in bad: print("[p457] DIFF %s resumed %s %s -> %s (1 s later %s)" % [st, d[0], d[1], d[2], s2.get(d[0], "-")])
	_check(st, "state", bad.is_empty(), "%d ticks between, %d off" % [dt_ticks, bad.size()])
	# ---- audio in place: a world sound paused with the game and goes on from its spot (it may run for the real time
	# outside the pause: S0 -> open, close -> S1); music and the ambience under the menu play on by design
	var run_real := (r1 - r_close) / 1e6 + (r_open - r0) / 1e6 + 0.15
	var abad: Array = []
	for k in s0:
		if not str(k).begins_with("audio.") or _plays_under_menu(k) or _menu_sound(k): continue
		var a: Dictionary = s0[k]
		if not a.playing or a.held: continue
		if float(a.len) - float(a.pos) < run_real + 0.3: continue      # ending anyway
		if not s1.has(k): abad.append("%s stopped at %.2f/%.2f" % [k, a.pos, a.len]); continue
		var b: Dictionary = s1[k]
		var adv := float(b.pos) - float(a.pos)
		if not b.playing or adv < -0.05 or adv > run_real + 0.05:   # (+ a mix block or two: the playback position moves in steps)
			abad.append("%s %.2f -> %.2f (allowed %.2f)%s" % [k, a.pos, b.pos, run_real, "" if b.playing else " (not playing)"])
	var files0 := {}
	for k in s0: if str(k).begins_with("audio.") and (s0[k] as Dictionary).playing: files0[str(k).get_slice("|", str(k).get_slice_count("|") - 2)] = true
	for k in s1:
		if str(k).begins_with("audio.") and not s0.has(k) and not _menu_sound(k) and not _plays_under_menu(k):
			var b: Dictionary = s1[k]
			var f := str(k).get_slice("|", str(k).get_slice_count("|") - 2)
			if b.playing and float(b.pos) > run_real + 0.05 and files0.has(f) and not f.begins_with("Audio"): abad.append("%s doubled: a second copy at %.2f" % [k, b.pos])
	for k in sp:
		if not str(k).begins_with("audio.") or _menu_sound(k) or _plays_under_menu(k): continue
		var b: Dictionary = sp[k]
		var was: bool = s0.has(k) and (s0[k] as Dictionary).playing and absf(float(s0[k].pos) - float(b.pos)) < 0.3
		if b.playing and not b.held and not was: abad.append("%s started under the menu (at %.2f, before %s)" % [k, b.pos, s0.get(k, "silent")])
	for x in abad: print("[p457] DIFF %s audio %s" % [st, x])
	_check(st, "audio", abad.is_empty(), str(abad.size()))
	# ---- time scale: the hit-stop / slow-mo / knockout fall's time scale as it was (the menu runs at 1)
	var ts0 := float(s0.get("engine.time_scale", 1.0)); var ts1 := float(s1.get("engine.time_scale", 1.0))
	_check(st, "time scale", absf(ts1 - ts0) < 0.01, "%.2f -> %.2f" % [ts0, ts1])
	# ---- duck released
	var dbad: Array = []
	for k in ["bus.Music", "snd.menu_amt", "snd.menu_duck"]:
		if s0.has(k) and s2.has(k) and str(_diff({k: s0[k]}, {k: s2[k]}, 0.25)) != "[]": dbad.append("%s %s -> %s" % [k, s0[k], s2[k]])
	_check(st, "duck", dbad.is_empty(), str(dbad))
	# ---- subtitles
	var sb := ""
	if str(sp.get("hud.sub_text", "")) != str(s0.get("hud.sub_text", "")): sb = "a new line went up under the menu: '%s'" % str(sp.get("hud.sub_text", "")).left(50)
	elif str(s0.get("hud.sub_text", "")) != "" and float(s0.get("hud.sub_t", 0)) > 0.0:   # (a line still up: one gone by
		# S0 may be replaced on the resume by a line asked for under the menu, which waited for it)
		if str(s1.get("hud.sub_text", "")) != str(s0["hud.sub_text"]): sb = "text changed"
		elif absf(float(s1.get("hud.sub_t", 0)) - float(s0.get("hud.sub_t", 0))) > lim * 1.5 + 0.02: sb = "time left %.2f -> %.2f" % [s0.get("hud.sub_t"), s1.get("hud.sub_t")]
	_check(st, "subs", sb == "", sb)
	# ---- input
	var ib := ""
	if str(s0["input.held"]) != str(s1["input.held"]): ib = "held %s -> %s" % [s0["input.held"], s1["input.held"]]
	for k in ["vesk.jumps", "combat.shots"]:
		if s0.has(k) and s1.has(k) and int(s1[k]) > int(s0[k]) and st not in ["jump", "glide"]: ib += " %s %s -> %s" % [k, s0[k], s1[k]]
	_check(st, "input", ib == "", ib)
	if st == "voice_timer":
		var said := await _until(func(): return Snd.voice_player.stream != null and Snd.voice_player.stream.resource_path == Snd.vpath(_timer_line) and Snd.voice_player.playing, 15.0)
		_check(st, "line asked for under the menu plays after the resume", said, "accepted %.2f s" % _timer_secs)

## f1062: `--pause457-by=shop` / `=card`: Gizmart's counter, or the level-up card, in each of the moments
var by := ""
var _sp := {}
func _system(file: String) -> Node:
	for n in Game.main.get_children(): if n.get_script() and str(n.get_script().resource_path).get_file() == file: return n
	return null

func _other(st: String) -> bool:
	if by == "shop":
		var g: Node = _system("gizmart.gd")
		if g == null or g.kiosks.is_empty(): _check(st, "shop found", false); return false
		g._open(0)
		await _real_frames(90)
		if _during.is_valid(): _during.call(); _during = Callable()
		await _real_frames(120)
		_sp = _snap()
		g._close()
		return true
	var lv: Node = _system("levelup_show.gd")
	if lv == null: _check(st, "card found", false); return false
	lv.play("arc_lancer", 2)
	await _real_frames(2)
	if not get_tree().paused: _check(st, "card stops the game", false); return false
	await _real_frames(60)
	if _during.is_valid(): _during.call(); _during = Callable()
	_sp = _snap()
	var t := Time.get_ticks_msec()
	while get_tree().paused and Time.get_ticks_msec() - t < 15000: _sp = _snap(); await _real_frames(5)
	_check(st, "card ends", not get_tree().paused, "%.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	return true

func _menu_sound(k: String) -> bool:
	if by != "" and (k.contains("lvup") or k.contains("gizmart") or k.contains("cutaway")): return true
	return k.contains("ui_") or k.contains("pause_in")
## plays on under the pause menu by design: the music (muffled) and the ambience beds of the always-running
## directors (they dip); Snd.menu_duck / audio_director handle those
func _plays_under_menu(k: String) -> bool:
	for a in ["audio.Windsnd365|", "audio.Beds|", "audio.Menu495|"]: if k.begins_with(a): return true
	return k.begins_with("audio.MUSIC|") or k.begins_with("audio.LOOP|") or k.begins_with("audio.AudioDirector|") or k.begins_with("audio.AudioSpace|")

func _check(st: String, name: String, ok: bool, extra := "") -> void:
	if not table.has(st): table[st] = {}
	table[st][name] = "PASS" if ok else "FAIL"
	print("[p457] CHECK %s %s %s%s" % [st, name, "PASS" if ok else "FAIL", ("  (" + extra + ")") if extra != "" else ""])
	if not ok: fails.append("%s:%s" % [st, name])

# ---------------------------------------------------------------- the states
func _home() -> void:
	if _boss_on: return     # (the boss states run in the arena)
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "fire", "hook"]: Input.action_release(a)
	var pl = Game.player
	Game.input_locked = false
	FX.hitstop = 0.0; FX.slow_t = 0.0; Engine.time_scale = 1.0
	pl.riding = false; pl.swing_hook = null
	pl.global_position = Game.level.checkpoints[0].pos + Vector3(0, 0.2, 0); pl.velocity = Vector3.ZERO
	await _ticks(40)

func _line(id: String, sp: String, tx: String) -> void:
	if not get_tree().paused: return
	var where: Array = []
	for f in get_stack().slice(1, 7): where.append("%s:%d %s" % [str(f.source).get_file(), int(f.line), f.function])
	print("[p457] LINE UNDER MENU %s (%s) '%s' from %s" % [id, sp, tx.left(60), where])

func _run() -> void:
	Snd.line_started.connect(_line)
	await _until(func(): return Game.level != null and Game.player != null and _menus() != null and Game.story != null, 600.0)
	var cs0: Node = Game.main.get_node_or_null("Cutscenes")
	await _until(func(): return Game.story.index >= 0 and not Game.input_locked and (cs0 == null or str(cs0.get("playing")) == ""), 600.0)
	await _ticks(240)
	var sts: Array = only if not only.is_empty() else STATES
	for st in sts:
		print("[p457] ---- ", st)
		await _home()
		var ok: bool = await Callable(self, "_set_" + st).call()
		if not ok: print("[p457] %s: could not set up, skipped" % st); table[st] = { setup = "skipped" }; continue
		await _cycle(st)
		await _ticks(30)
	print("[p457] TABLE ", JSON.stringify(table))
	print("[p457] RESULT %s %s" % ["ALL PASS" if fails.is_empty() else "FAILED", fails])
	get_tree().quit(0 if fails.is_empty() else 1)

func _set_idle() -> bool: return true

func _set_jump() -> bool:
	Input.action_press("jump"); await _ticks(3); Input.action_release("jump")
	return await _until(func(): return Game.player.velocity.y > 2.0 and not Game.player.grounded, 1.0)

func _set_dash() -> bool:
	Input.action_press("move_forward"); await _ticks(10)
	Input.action_press("dash"); await _ticks(2); Input.action_release("dash")
	return await _until(func(): return float(Game.player.dash_t) > 0.05, 1.0)

func _set_glide() -> bool:
	var pl = Game.player
	pl.global_position += Vector3(0, 12, 0); pl.velocity = Vector3.ZERO
	Input.action_press("move_forward"); await _ticks(20)
	Input.action_press("jump")
	await _ticks(40)
	return not pl.grounded

func _set_rail() -> bool:
	var L = Game.level
	if L.rails.is_empty(): return false
	for r in L.rails:
		if bool(r.get("locked", false)): continue
		var c: Curve3D = r.curve
		var p0: Vector3 = (r.path as Node3D).global_transform * c.sample_baked(c.get_baked_length() * 0.3)
		Game.player.global_position = p0 + Vector3(0, 0.6, 0); Game.player.velocity = Vector3(0, -2, 0)
		if await _until(func(): return Game.player.riding, 1.5):
			await _ticks(20)
			return Game.player.riding
	return false

func _set_swing() -> bool:
	var L = Game.level
	if L.hooks.is_empty(): return false
	var pl = Game.player
	for h in L.hooks:
		pl.global_position = (h as Node3D).global_position + Vector3(4.5, -3.0, 0); pl.velocity = Vector3(-6, 6, 0)
		await _ticks(2)
		Input.action_press("hook"); await _ticks(3); Input.action_release("hook")
		if await _until(func(): return pl.swing_hook != null, 0.6):
			await _ticks(12)
			if pl.swing_hook != null: return true
	return false

func _set_lift() -> bool:
	var L = Game.level
	for m in L.movers:
		if not bool(m.get("powered", true)) or m.body == null: continue
		m.powered = true
		var b: Node3D = m.body
		Game.player.global_position = b.global_position + Vector3(0, 1.2, 0); Game.player.velocity = Vector3.ZERO
		await _ticks(60)
		if Game.player.global_position.distance_to(b.global_position) < 3.0: return true
	return false

func _first_voice(pre: String) -> String:
	Snd._load_script()
	var ks: Array = Snd.script_lines.keys()
	ks.sort()
	for k in ks: if String(k).begins_with(pre) and Snd.has_voice(k) and (load(Snd.vpath(k)) as AudioStream).get_length() > 3.0: return k
	return ""

func _set_voice() -> bool:
	Snd._load_script()
	var ks: Array = Snd.script_lines.keys()
	ks.sort()
	for k in ks:
		if not (String(k).begins_with("dodger_") or String(k).begins_with("vesk_")) or not Snd.has_voice(k): continue
		if (load(Snd.vpath(k)) as AudioStream).get_length() < 3.5: continue
		Snd.voice(k, true)
		await _ticks(2)
		if Snd.voice_player != null and Snd.voice_player.playing and Snd.voice_player.stream.resource_path == Snd.vpath(k):
			await _ticks(50)
			print("[p457] voice: %s, subtitle '%s'" % [k, Game.hud.sub_text])
			return Snd.voice_player.playing
	return false

func _set_pa() -> bool:
	var pz: Node = Game.level.find_child("PlazaLife", true, false)
	if pz == null: return false
	var c: Rect2 = pz.PLAZA
	Game.player.global_position = Vector3(c.get_center().x, 0.3, c.get_center().y)
	await _ticks(10)
	var v: AudioStreamPlayer3D = pz._voice
	for i in 20:
		if not v.playing: pz.pa_t = 0.0
		if await _until(func(): return v.playing and v.get_playback_position() > 0.6, 1.0): return true
	print("[p457] pa: no advert (near %s, world_ok %s, chime %s)" % [pz.PLAZA.has_point(Vector2(Game.player.global_position.x, Game.player.global_position.z)),
		preload("res://scripts/level/voice176/voice176.gd").world_ok("pa", 8.0), pz._chime.playing])
	return false

## the plaza PA's ding: its advert starts 1.6 s later; pause in that gap
func _set_pa_ding() -> bool:
	var pz: Node = Game.level.find_child("PlazaLife", true, false)
	if pz == null: return false
	var c: Rect2 = pz.PLAZA
	Game.player.global_position = Vector3(c.get_center().x, 0.3, c.get_center().y)
	await _ticks(10)
	var v: AudioStreamPlayer3D = pz._voice
	for i in 30:
		if not v.playing and not pz._chime.playing: pz.pa_t = 0.0
		if await _until(func(): return pz._chime.playing and not v.playing and str(pz._chime.stream.resource_path).ends_with("plaza_pa.ogg"), 1.0):
			await _ticks(20)
			return not v.playing
	return false

## a line talking, and another one asked for while the menu is up (what a timer or an always-running system does)
var _during: Callable
var _timer_line := ""
var _timer_secs := 0.0
func _set_voice_timer() -> bool:
	Snd._load_script()
	var ks: Array = Snd.script_lines.keys().filter(func(k): return String(k).begins_with("dodger_") and Snd.has_voice(k) and (load(Snd.vpath(k)) as AudioStream).get_length() > 3.5)
	ks.sort()
	if ks.size() < 6: return false
	Snd.voice(ks[2], true)
	await _ticks(40)
	if not Snd.talking(): return false
	# the line asked for under the menu: a cast line (not Dodger's, which dodgerctx405 judges by the moment) that is
	# still true (truth302), so nothing but the menu could keep it from playing
	var T302 := preload("res://scripts/level/truth302/truth302.gd")
	var cs: Array = Snd.script_lines.keys().filter(func(k): return not String(k).begins_with("dodger") and str(Snd.script_lines[k][0]) not in ["dodger", ""] and Snd.has_voice(k) and not T302.stale(k) and (load(Snd.vpath(k)) as AudioStream).get_length() > 2.0)
	cs.sort()
	if cs.is_empty(): return false
	_timer_line = cs[cs.size() / 2]
	_during = func():
		for k in cs:      # (voice176 may turn a line down as low priority while one talks: the next one)
			_timer_secs = Snd.voice(k)
			if _timer_secs > 0.0: _timer_line = k; break
		Snd.at("lift_move", Game.player.global_position + Vector3(2, 0, 0))
		print("[p457] voice_timer: asked for %s under the menu: %.2f s" % [_timer_line, _timer_secs])
	print("[p457] voice_timer: %s talking, %s and a world sound asked for under the menu" % [ks[2], _timer_line])
	return true

func _set_hitstop() -> bool:
	FX.hitstop = 0.5
	await get_tree().process_frame
	await get_tree().process_frame
	return Engine.time_scale < 0.5

func _set_slowmo() -> bool:
	FX.slow_t = 2.0; FX.slow_scale = 0.35
	await get_tree().process_frame
	await get_tree().process_frame
	return Engine.time_scale < 0.5

func _set_shake() -> bool:
	Game.cam.shake = 1.0
	await _ticks(2)
	return float(Game.cam.shake) > 0.1

func _set_rumble() -> bool:
	preload("res://scripts/pad.gd").rumble(0.6, 0.9, 1.5)
	await _ticks(2)
	return true

func _set_pickup() -> bool:
	Game.combat.drop_nuts(Game.player.global_position + Vector3(3, 1.5, 0), 3)
	await _ticks(6)
	return (Game.combat.pickups as Array).size() > 0

func _set_toast() -> bool:
	Game.hud.toast("PAUSE457", "a tip card under the pause", Color(1, 0.8, 0.4), 4.0)
	await _ticks(20)
	return true

func _set_knockout() -> bool:
	Game.player_downed.emit()
	await _ticks(8)
	return true

func _set_wave() -> bool:
	var st = Game.story
	if st == null or st.index < 0 or st.index >= st.zones.size(): return false
	var z: Dictionary = st.zones[st.index]
	if z.get("kind", "") == "boss": return false
	var rc: Vector2 = z.rect.get_center()
	Game.player.global_position = Vector3(rc.x, float(z.get("y", 0.0)) + 0.4, rc.y)
	var ok: bool = await _until(func(): return st.active and int(st.get("wave_size")) > 0, 15.0)
	print("[p457] wave: zone %d %s (%s) active %s wave_size %s at %s" % [st.index, z.id, z.get("kind", ""), st.active, st.get("wave_size"), Game.player.global_position])
	return ok

var _boss_on := false
func _set_boss() -> bool:
	Game.boss_started.connect(func(_n): _boss_on = true, CONNECT_ONE_SHOT)
	var st = Game.story
	var bi := -1
	for i in st.zones.size(): if st.zones[i].get("kind", "") == "boss": bi = i
	if bi < 0 or st.index != bi: print("[p457] boss: story at %d, boss zone %d (run with --story-from=yard)" % [st.index, bi]); return false
	var z: Dictionary = st.zones[bi]
	var rc: Vector2 = z.rect.get_center()
	Game.player.global_position = Vector3(rc.x, float(z.get("y", 0.0)) + 0.4, rc.y + 6.0)
	if not await _until(func(): return _boss_on, 120.0):
		print("[p457] boss: not started (story %d active %s, at %s, zone rect %s y %s)" % [st.index, st.active, Game.player.global_position, z.rect, z.get("y", 0.0)])
		return false
	await _until(func(): return not Game.input_locked, 30.0)
	print("[p457] boss: up, controls free at t %.1f" % _gt)
	return true

func _set_boss_fight() -> bool:
	if not _boss_on: return false
	await _ticks(240)
	return true

func _set_cutscene() -> bool:
	var st = Game.story
	if st == null or not st.has_method("play_cutscene"): return false
	st.play_cutscene("shift")
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	return await _until(func(): return cs != null and str(cs.get("playing")) != "", 5.0)
