extends Node
## seams340 recorder (`--seams340-log=<dir>/<tag>`, test-only; headless is fine: audio really mixes there).
## Records, from launch to quit:
##   <tag>.f32     the Master bus (AudioEffectCapture, float32 stereo), for clicks / hard cuts (tools/s340_scan.py);
##                 each frame row's aS = samples captured so far, which puts every sample on the frame clock
##   <tag>.jsonl   one row per frame: screen covers (full-screen ColorRect / TextureRect alpha and shade), the active
##                 camera (id, position), the HUD (layer shown, root alpha, which panels show), mouse mode, pause,
##                 menus state, Gizmart open, the music players (stream, position, volume) and the voice player
##   events        rows {"ev": ...}: title, start, continue, pause, shop, cutscene in/out, knockout/respawn, zone,
##                 music track, boss, boss card, level end, lift/ride (from the drive and the game's signals)
## `--seams340-drive=menus` drives title -> New Game -> pause -> Gizmart -> quit to title -> Continue -> knockout.
## Other transitions come from runs it rides along with (story-auto, the end242 boss run, the ride276 probe).
## `--seams340-secs=<s>` stops after that long (default: when the drive ends, else never).
var out := ""
var drive := ""
var secs := 0.0
var f: FileAccess
var cap: AudioEffectCapture
var raw: FileAccess
var asamp := 0
var thumbs: FileAccess = null         # --seams340-frames: every frame as a 96x54 RGB thumbnail (<tag>.rgb), for flashes                     # Master samples captured so far (each frame row carries it: audio -> time)
var t0 := 0
var covers: Array = []
var frame := 0
var M: Node = null
var last := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10000          # after everything else this frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seams340-log="): out = a.substr(15)
		if a.begins_with("--seams340-drive="): drive = a.substr(17)
		if a.begins_with("--seams340-secs="): secs = a.substr(16).to_float()
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f = FileAccess.open(out + ".jsonl", FileAccess.WRITE)
	cap = AudioEffectCapture.new(); cap.buffer_length = 2.0
	AudioServer.add_bus_effect(0, cap, AudioServer.get_bus_effect_count(0))
	raw = FileAccess.open(out + ".f32", FileAccess.WRITE)
	if OS.get_cmdline_user_args().has("--seams340-frames"): thumbs = FileAccess.open(out + ".rgb", FileAccess.WRITE)
	t0 = Time.get_ticks_usec()
	_ev("rec_start", {mix_rate = AudioServer.get_mix_rate()})
	for s in [["cutscene_started", "cut_in"], ["cutscene_finished", "cut_out"], ["player_respawned", "respawned"],
			["zone_entered", "zone"], ["boss_started", "boss"], ["boss_defeated", "boss_down"], ["level_complete", "level_end"]]:
		if Game.has_signal(s[0]): Game.connect(s[0], _s1.bind(s[1]))
	for s in [["player_downed", "downed"], ["player_fell", "fell"]]:
		if Game.has_signal(s[0]): Game.connect(s[0], _s0.bind(s[1]))
	get_tree().node_added.connect(_added)
	for n in get_tree().root.find_children("*", "", true, false): _added(n)
	if secs > 0.0: get_tree().create_timer(secs, true, false, true).timeout.connect(_finish)
	if drive != "": _drive.call_deferred()

## every sound player, to catch a sound cut dead (stopped, freed or swapped mid-way while it was audible)
var players := {}      # instance id -> [node, was playing, pos, len, est dB, name]
func _added(n: Node) -> void:
	if n is ColorRect or n is TextureRect: covers.append(n)   # (no frame late)
	if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
		if players.has(n.get_instance_id()): return   # (the full refresh sees it again)
		players[n.get_instance_id()] = [n, false, 0.0, 0.0, -80.0, ""]
		if not n.tree_exiting.is_connected(_gone.bind(n.get_instance_id())): n.tree_exiting.connect(_gone.bind(n.get_instance_id()), CONNECT_ONE_SHOT)

func _gone(id: int) -> void:
	var e = players.get(id)
	if e == null: return
	players.erase(id)
	if e[1] and e[3] > 0.0 and e[2] > 0.05 and e[2] < e[3] - 0.15 and e[4] > -30.0 and not bool(e[0].get("stream_paused")):
		_ev("acut", {arg = "%s freed at %.2f/%.2f s, %.0f dB" % [e[5], e[2], e[3], e[4]]})

func _est_db(p: Node) -> float:
	var db: float = p.volume_db
	if p is AudioStreamPlayer3D:
		var cam := get_viewport().get_camera_3d()
		if cam == null: return -80.0
		var d: float = (p as Node3D).global_position.distance_to(cam.global_position)
		var p3 := p as AudioStreamPlayer3D
		if p3.max_distance > 0.0 and d > p3.max_distance: return -80.0
		db += -20.0 * log(maxf(1.0, d / maxf(0.1, p3.unit_size))) / log(10.0)
	var bi := AudioServer.get_bus_index(p.bus)
	if bi >= 0: db += AudioServer.get_bus_volume_db(bi)
	return db

func _scan_players() -> void:
	for id in players.keys():
		var e: Array = players[id]
		var p: Node = e[0]
		if not is_instance_valid(p): players.erase(id); continue
		var on: bool = p.playing and not bool(p.stream_paused)
		var st: AudioStream = p.stream
		var nm := ""
		if st: nm = st.resource_path.get_file() if st.resource_path != "" else str(p.name)
		var handed: bool = Engine.get_process_frames() - int(p.get_meta("s340_h", -99)) <= 2   # seams340 handoff: carried on
		if handed:
			if e[1] and int(p.get_meta("s340_h")) != int(e[6] if e.size() > 6 else -1):
				if e.size() < 7: e.append(0)
				e[6] = int(p.get_meta("s340_h")); _ev("handoff", {arg = "%s at %.2f/%.2f s" % [e[5], e[2], e[3]]})
		elif e[1] and p.playing == false and e[3] > 0.0 and e[2] > 0.05 and e[2] < e[3] - 0.15 and e[4] > -30.0 and not get_tree().paused:
			_ev("acut", {arg = "%s stopped at %.2f/%.2f s, %.0f dB" % [e[5], e[2], e[3], e[4]]})
		elif e[1] and on and nm != e[5] and e[5] != "" and e[3] > 0.0 and e[2] > 0.05 and e[2] < e[3] - 0.15 and e[4] > -30.0:
			_ev("acut", {arg = "%s swapped for %s at %.2f/%.2f s, %.0f dB" % [e[5], nm, e[2], e[3], e[4]]})
		e[1] = on
		if on:
			# (the position runs in real seconds when the pitch is raised: a 0.35 s snap at pitch 1.9 ends at 0.18, so the
			#  length is taken at the playing pitch, or the natural end of a sped-up one-shot reads as a cut)
			e[2] = p.get_playback_position(); e[3] = (st.get_length() / maxf(1.0, p.pitch_scale)) if st else 0.0; e[4] = _est_db(p); e[5] = nm

func _s1(x, name: String) -> void:
	_ev(name, {arg = str(x)})

func _s0(name: String) -> void:
	_ev(name)

func _t() -> float:
	return (Time.get_ticks_usec() - t0) / 1e6

func _ev(name: String, extra := {}) -> void:
	var d := {ev = name, t = _t(), fr = frame}
	d.merge(extra)
	if f == null or not f.is_open(): return   # (players freed after the log closed, as the game quits)
	f.store_line(JSON.stringify(d))
	print("[s340] ", name, " ", extra.get("arg", ""), " t=%.2f" % d.t)

func _menus() -> Node:
	if M != null and not is_instance_valid(M): M = null
	if M == null and Game.main and is_instance_valid(Game.main): M = Game.main.get_node_or_null("Menus")
	return M

func _refresh_covers() -> void:
	covers.clear()
	for n in get_tree().root.find_children("*", "", true, false):
		if n is ColorRect or n is TextureRect: covers.append(n)

func _alpha(c: CanvasItem) -> float:
	var a := c.self_modulate.a
	var n: Node = c
	while n:
		if n is CanvasItem: a *= (n as CanvasItem).modulate.a
		if n is CanvasLayer and not (n as CanvasLayer).visible: return 0.0
		n = n.get_parent()
	return a

var pace := DisplayServer.get_name() == "headless"
var _rate := 1.0
var _w0 := 0
var _a0 := 0.0
var _next := 0
var _waited := 0
func _process(_dt: float) -> void:
	frame += 1
	# under --fixed-fps the game clock must not run ahead of the audio clock (lines and stingers would look cut short).
	# Headless ignores Engine.max_fps and the dummy audio driver mixes in chunks between frames, at ~0.95x real time,
	# so the logger paces the frame loop itself: one frame per 1/60 s of sound, using the measured sound-per-wall-second
	# rate (re-measured every 2 s). A frame that runs late is not caught up in a burst.
	if pace and frame > 1:
		var now := Time.get_ticks_usec()
		var at := (asamp + cap.get_frames_available()) / AudioServer.get_mix_rate()
		if _w0 == 0: _w0 = now; _a0 = at; _next = now
		elif now - _w0 > 2000000:
			_rate = clampf((at - _a0) / ((now - _w0) / 1e6), 0.5, 1.5); _w0 = now; _a0 = at
		_next += int(16667.0 / _rate)
		if _next > now: OS.delay_usec(_next - now); _waited += (_next - now) / 1000
		elif now - _next > 200000: _next = now
		if frame % 3600 == 0: print("[s340] pace fr %d game %.1f audio %.1f rate %.3f waited %d ms" % [frame, (frame - 1) / 60.0, at, _rate, _waited])
	_scan_players()
	var na := cap.get_frames_available()
	if na > 0:
		raw.store_buffer(cap.get_buffer(na).to_byte_array()); asamp += na
	if frame % 300 == 1: _refresh_covers()
	var vs := get_viewport().get_visible_rect().size
	var cov := []
	for c in covers:
		if not is_instance_valid(c): continue
		var cc := c as Control
		if not cc.is_visible_in_tree(): continue
		if cc.material != null: continue        # (a shader rect, e.g. the cutscene vignette: its colour isn't what it draws)
		var r := cc.get_global_rect()
		if r.size.x * r.size.y < vs.x * vs.y * 0.8: continue
		var a := _alpha(cc)
		var shade := -1.0
		if cc is ColorRect:
			a *= (cc as ColorRect).color.a
			var k := (cc as ColorRect).color
			shade = 0.2126 * k.r + 0.7152 * k.g + 0.0722 * k.b
		if a < 0.02: continue
		cov.append([str(cc.get_path()).get_slice("/", 3) + "/" + str(cc.name), snappedf(a, 0.01), snappedf(shade, 0.01)])
	var cam := get_viewport().get_camera_3d()
	var hud = Game.hud
	var panels := []
	var hud_a := -1.0
	if hud and is_instance_valid(hud) and "root" in hud:
		hud_a = 0.0 if not hud.visible else snappedf(_alpha(hud.root), 0.01)
		for ch in hud.root.get_children():
			if ch is CanvasItem and (ch as CanvasItem).visible and (ch as CanvasItem).modulate.a > 0.05: panels.append(str(ch.name))
	var mus := []
	for i in Snd.music_players.size():
		var p: AudioStreamPlayer = Snd.music_players[i]
		if is_instance_valid(p) and p.playing and p.stream:
			mus.append(["%d:%d" % [i, p.stream.get_instance_id() % 100000], snappedf(p.get_playback_position(), 0.01), snappedf(p.volume_db, 0.1), p.stream_paused, snappedf(p.stream.get_length(), 0.01)])
	var vo := []
	if Snd.voice_player and Snd.voice_player.playing and Snd.voice_player.stream:
		vo = [Snd.voice_player.stream.resource_path.get_file(), snappedf(Snd.voice_player.get_playback_position(), 0.01), Snd.voice_player.stream_paused]
	var m := _menus()
	var cs = Game.main.get_node_or_null("Cutscenes") if Game.main and is_instance_valid(Game.main) else null
	var th := -1
	if thumbs:
		var img := get_viewport().get_texture().get_image()
		if img:
			img.convert(Image.FORMAT_RGB8); img.resize(96, 54, Image.INTERPOLATE_BILINEAR)
			th = thumbs.get_position() / (96 * 54 * 3); thumbs.store_buffer(img.get_data())
	var row := {t = snappedf(_t(), 0.0001), fr = frame, aS = asamp, th = th, cov = cov,
		cam = [cam.get_instance_id() if cam else 0, str(cam.name) if cam else "", (cam.global_position if cam else Vector3.ZERO).snapped(Vector3.ONE * 0.01)],
		hud = [hud_a, panels], mouse = Input.mouse_mode, paused = get_tree().paused,
		menu = str(m.state) if m else "", shop = _shop_open(), mus = mus, vo = vo,
		cut = str(cs.playing) if cs and "playing" in cs else "", track = Snd.track}
	f.store_line(JSON.stringify(row))
	if str(row.menu) != str(last.get("menu", "")): _ev("menu", {arg = row.menu})
	if row.shop != last.get("shop", false): _ev("shop_open" if row.shop else "shop_close")
	if row.track != last.get("track", ""): _ev("music", {arg = row.track})
	if row.paused != last.get("paused", false): _ev("pause_on" if row.paused else "pause_off")
	last = row

var _shop: Node = null
func _shop_open() -> bool:
	if _shop != null and not is_instance_valid(_shop): _shop = null
	if _shop == null:
		for n in get_tree().root.find_children("*", "Node", true, false):
			var s: Script = n.get_script()
			if s and s.resource_path.ends_with("systems/gizmart.gd"): _shop = n; break
	return _shop != null and int(_shop.open_i) >= 0

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

## the menus drive: every menu-side transition a player meets, with time to settle between
func _drive() -> void:
	for i in 900:
		var m := _menus()
		if m and str(m.state) == "title": break
		await _wait(0.1)
	await _wait(3.0)
	var m := _menus()
	_ev("drive_new_game"); m._start(false)
	await _wait(10.0)
	_ev("drive_pause"); m.open_pause(); await _wait(2.0)
	_ev("drive_resume"); m.close_pause(); await _wait(3.0)
	var g := _shop if _shop else null
	_shop_open(); g = _shop
	if g:
		_ev("drive_shop"); g._open(0); await _wait(2.5)
		_ev("drive_shop_leave"); g._close(); await _wait(3.0)
	_ev("drive_quit_title"); m._quit_to_title(); await _wait(6.0)
	m = _menus()
	_ev("drive_continue"); m._start(true); await _wait(10.0)
	_ev("drive_knockout"); Game.player_downed.emit(); await _wait(6.0)
	_ev("drive_pause2"); m.open_pause(); await _wait(1.5)
	_ev("drive_resume2"); m.close_pause(); await _wait(3.0)
	_finish()

func _finish() -> void:
	_ev("rec_end")
	raw.flush(); f.flush(); f.close()
	if thumbs: thumbs.flush()
	print("[s340] done ", out)
	get_tree().quit()

func _exit_tree() -> void:
	if f and f.is_open():
		_ev("rec_end"); raw.flush(); f.flush()
		if thumbs: thumbs.flush()
