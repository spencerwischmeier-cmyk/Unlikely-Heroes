extends "res://scripts/level/mix233/mix233_log.gd"
## mix496 dev logger (`--mix496-log=<out.tsv>`): the raw events behind a whole-level mix check, read by tools/mix496_sum.py.
## Rows (tab separated, t = seconds since the level started):
##   S  t zone fight talk name bus dB dist x z    a one-shot started (dB = mix233's estimate of its level at the ear)
##   L+ t zone id name bus dB dist x z / L- t id  a loop started / stopped (also when it is out of reach)
##   LA t id dB                                   a loop's level, every 2 s while it can be heard
##   R  t rec                                      seconds into the recording at t, every 2 s
##   P  t zone fight talk Master pre-limiter peak dBFS, then peak of Music SFX Amb World Voice (post fader), every 0.5 s
## `--mix496-rec=<out.f32>` also writes what the player hears (Master, after the limiter) as raw 32-bit float stereo at the mix
## rate: `ffmpeg -f f32le -ar 44100 -ac 2 -i out.f32`. (An AudioEffectRecord loses its take when a bus gets a new effect.)
## The Master figure is a real tap in front of the hard limiter (which adds 2.5 dB and holds -0.8): pre peak + 3.3 dB over 0
## is how much it has to pull down. The others are the mixer's own peak meters.
var _f: FileAccess
var _cap_fx: AudioEffectCapture
var _pre := 0.0
var _bpk := {}
var _pt := 0.0
var _lt := 0.0
var _st := 0.0
var _all496: Array = []
var _seen4 := {}       # player id -> [stream, position]
var _loops := {}       # player id -> player
var _pend: Array = []  # [t, player, stream, row]
var _rec: AudioEffectCapture
var _rec_f: FileAccess
var _rec_n := 0

func _ready() -> void:
	super._ready()
	process_priority = 10001   # after mix233 has dropped, trimmed or dipped this frame's starts
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mix496-log="): path = a.substr(13)
		if a.begins_with("--mix496-rec="): _rec_f = FileAccess.open(a.substr(13), FileAccess.WRITE)
	if _rec_f:
		_rec = AudioEffectCapture.new(); _rec.buffer_length = 4.0; AudioServer.add_bus_effect(0, _rec)
	_f = FileAccess.open(path, FileAccess.WRITE)
	_cap_fx = AudioEffectCapture.new(); _cap_fx.buffer_length = 1.0
	AudioServer.add_bus_effect(0, _cap_fx, 0)
	get_tree().node_added.connect(func(n): if n is AudioStreamPlayer or n is AudioStreamPlayer3D: _all496.append(n))
	var r := get_tree().root
	_all496 = r.find_children("*", "AudioStreamPlayer", true, false) + r.find_children("*", "AudioStreamPlayer3D", true, false)

func _physics_process(_dt: float) -> void: pass    # (mix233's own report comes from its own logger)

func _exit_tree() -> void:
	if _f: _f.flush()
	if _rec_f: _rec_f.close()

func _process(dt: float) -> void:
	if Game.player == null or Game.story == null: return
	t += dt; _st += dt; _pt += dt; _lt += dt
	var n := _cap_fx.get_frames_available()
	if n > 0:
		for v in _cap_fx.get_buffer(n): _pre = maxf(_pre, maxf(absf(v.x), absf(v.y)))
	if _rec:
		var k := _rec.get_frames_available()
		if k > 0: _rec_f.store_buffer(_rec.get_buffer(k).to_byte_array()); _rec_n += k
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		if i < 0: continue
		_bpk[b] = maxf(float(_bpk.get(b, -200.0)), maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)))
	if _st < 0.04: return
	_st = 0.0
	var st = Game.story
	var z: String = st.current_id() if st.has_method("current_id") else ""
	if z == "": z = "-"
	var ctx := "%s\t%d\t%d" % [z, int(st.active and (st.alive as Array).size() > 0), int(Snd.talking())]
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam else Game.player.global_position
	_scan(ctx, z, ear)
	if _pt >= 0.5:
		_pt = 0.0
		_f.store_line("P\t%.2f\t%s\t%.1f\t%s" % [t, ctx, linear_to_db(maxf(_pre, 1e-6)), "\t".join(BUSES.map(func(b): return "%.1f" % float(_bpk.get(b, -200.0))))])
		_pre = 0.0; _bpk.clear()
	if _lt >= 2.0:
		_lt = 0.0
		if _rec: _f.store_line("R\t%.2f\t%.2f" % [t, _rec_n / AudioServer.get_mix_rate()])
		var keep: Array = []
		for p in _all496: if is_instance_valid(p): keep.append(p)
		_all496 = keep
		for id in _loops:
			var p = _loops[id]
			if is_instance_valid(p):
				var q := _heard(p, _name(p, p.stream), ear)
				if q[0] > -60.0: _f.store_line("LA\t%.2f\t%d\t%.1f" % [t, id, q[0]])

func _heard(p: Node, nm: String, ear: Vector3) -> Array:
	var db: float = p.volume_db + _bus_db(p.bus) + float(rms.get(nm, [-22.0])[0])
	if not p is AudioStreamPlayer3D: return [db, 0.0]
	var d: float = maxf(ear.distance_to(p.global_position), 0.1)
	var g: float = p.unit_size / d
	if p.max_distance > 0.0 and d >= p.max_distance: return [-200.0, d]
	if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED: db += minf(linear_to_db(g), 0.0)
	if p.max_distance > 0.0: db += linear_to_db(maxf(1.0 - d / p.max_distance, 1e-5))
	return [db, d]

func _scan(ctx: String, z: String, ear: Vector3) -> void:
	# a start counts once it is still playing 50 ms on: mix233 drops the ones that come too soon (a 30 ms fade)
	while not _pend.is_empty() and t - float(_pend[0][0]) >= 0.05:
		var w: Array = _pend.pop_front()
		if is_instance_valid(w[1]) and w[1].playing and w[1].stream == w[2]: _f.store_line(w[3])
	for id in _loops.keys():
		var p = _loops[id]
		if not is_instance_valid(p) or not p.is_inside_tree() or not p.playing or p.stream_paused:
			_f.store_line("L-\t%.2f\t%d" % [t, id]); _loops.erase(id)
	for p in _all496:
		if not is_instance_valid(p) or not p.is_inside_tree() or not p.playing or p.stream == null: continue
		var s: AudioStream = p.stream
		var id: int = p.get_instance_id()
		var pos: float = p.get_playback_position()
		var o: Array = _seen4.get(id, [null, 0.0])
		var fresh: bool = o[0] != s or pos + 0.01 < float(o[1])
		_seen4[id] = [s, pos]
		var looped: bool = s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)
		if looped:
			if _loops.has(id) or p.stream_paused: continue
			_loops[id] = p
		elif not fresh: continue
		var nm := _name(p, s)
		var q := _heard(p, nm, ear)
		var at: Vector3 = p.global_position if p is Node3D else Vector3.ZERO
		if looped: _f.store_line("L+\t%.2f\t%s\t%d\t%s\t%s\t%.1f\t%.1f\t%.0f\t%.0f" % [t, z, id, nm, p.bus, q[0], q[1], at.x, at.z])
		else: _pend.append([t, p, s, "S\t%.2f\t%s\t%s\t%s\t%.1f\t%.1f\t%.0f\t%.0f" % [t, ctx, nm, p.bus, q[0], q[1], at.x, at.z]])
