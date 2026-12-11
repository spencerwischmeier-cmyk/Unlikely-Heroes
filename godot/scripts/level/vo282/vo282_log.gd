extends Node
## vo282 logger (`--vo282-log`; with `--no-title --story-auto --no-cutscenes [--flow-pace]` or any play). Every 0.1 s it
## looks at every playing AudioStreamPlayer / 3D whose stream is a voice file (audio/voice, audio/voice_pilot) and, when
## a line starts, prints one tab-separated row:
##   [vo282] LINE  id  path  owner  class  bus  volume_db  chain_db  dist_db  bed_db  fight
##   volume_db  the player's own volume (Snd: voice176 / vo282 line gain; crowd, PA: their player's level)
##   chain_db   its bus chain: bus volumes plus enabled Amplify effects up to Master (voice176's ducks live there)
##   dist_db    3D roll-off at the camera when it started (inverse distance x the linear max_distance fade), 0 for 2D
##   bed_db     the estimated level of everything else at that moment (mix233's way: volume + chain + file RMS from
##              mix233/rms.json + roll-off, power-summed over Music, Amb, World and SFX)
## The file's own loudness (integrated LUFS, true peak) comes from vo282_lufs.json (tools: ffmpeg ebur128), so a line's
## level as played = LUFS + volume_db + chain_db (+ dist_db for what reaches the camera).

const V176 := preload("res://scripts/level/voice176/voice176.gd")
var rms := {}
var _seen := {}
var _pos := {}
var _acc := 0.0
var lines := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("res://scripts/level/mix233/rms.json", FileAccess.READ)
	if f: rms = JSON.parse_string(f.get_as_text())
	if OS.get_cmdline_user_args().has("--vo282-dump"): _dump.call_deferred()

## every voice file with the speaker Snd / voice176 gives it and the path Snd would play, then quit
func _dump() -> void:
	await get_tree().create_timer(8.0).timeout
	Snd._load_script()
	for dir in ["res://audio/voice/", "res://audio/voice_pilot/"]:
		for fn in DirAccess.get_files_at(dir):
			if not (fn.ends_with(".ogg") or fn.ends_with(".mp3")): continue
			var id := fn.get_basename()
			print("[vo282] FILE\t%s\t%s\t%s\t%s\t%s" % [id, dir.get_slice("/", 3) + "/" + fn, V176.speaker_of(id), Snd.vpath(id).replace("res://", ""), "script" if Snd.script_lines.has(id) else "-"])
	get_tree().quit()

static func chain_db(bus: StringName) -> float:
	var db := 0.0
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i >= 0 and guard < 8:
		db += AudioServer.get_bus_volume_db(i)
		if AudioServer.is_bus_mute(i): return -200.0
		for k in AudioServer.get_bus_effect_count(i):
			var e := AudioServer.get_bus_effect(i, k)
			if e is AudioEffectAmplify and AudioServer.is_bus_effect_enabled(i, k): db += (e as AudioEffectAmplify).volume_db
		if i == 0: break
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return db

static func dist_db(p: Node, ear: Vector3) -> float:
	if not (p is AudioStreamPlayer3D): return 0.0
	var q := p as AudioStreamPlayer3D
	if q.attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED: return 0.0
	var d: float = maxf(ear.distance_to(q.global_position), 0.1)
	var g := q.unit_size / d
	if q.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / q.max_distance)
	return minf(linear_to_db(g), 0.0) if g > 0.0 else -120.0

func _physics_process(dt: float) -> void:
	_acc += dt
	if _acc < 0.1: return
	_acc = 0.0
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam else (Game.player.global_position if Game.player else Vector3.ZERO)
	var players: Array = get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)
	var starts: Array = []
	var bed := 0.0
	for p in players:
		if not p.playing or p.stream == null: continue
		var s: AudioStream = p.stream
		var path := s.resource_path
		var key: int = p.get_instance_id()
		var pos: float = p.get_playback_position()
		var fresh: bool = _seen.get(key) != s or pos + 0.01 < float(_pos.get(key, 0.0))
		_pos[key] = pos; _seen[key] = s
		if path.contains("/audio/voice"):
			if fresh: starts.append(p)
			continue
		if s is AudioStreamWAV: continue
		var nm := path.get_file().get_basename()
		var r: Array = rms.get(nm, [-22.0, -10.0, 1.0])
		var db: float = p.volume_db + chain_db(p.bus) + float(r[0]) + dist_db(p, ear)
		if db > -90.0: bed += pow(10.0, db / 10.0)
	var bed_db := 10.0 * log(maxf(bed, 1e-12)) / log(10.0)
	for p in starts:
		var path: String = p.stream.resource_path
		var own: String = p.get_parent().get_script().resource_path.get_file().get_basename() if p.get_parent() and p.get_parent().get_script() else String(p.get_parent().name if p.get_parent() else "")
		print("[vo282] LINE\t%s\t%s\t%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%s" % [path.get_file().get_basename(), path.replace("res://", ""), own, p.get_class(), p.bus, p.volume_db, chain_db(p.bus), dist_db(p, ear), bed_db, "fight" if V176.fight_on() else "calm"])
		lines += 1

func _exit_tree() -> void:
	print("[vo282] logged %d line starts" % lines)
