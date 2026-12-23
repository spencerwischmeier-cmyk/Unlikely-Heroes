extends RefCounted
## o737: more sounds nobody can hear, in the busy scenes (`--no-o737` = off; PC only; part of audio308's pass over the players).
## audio308 pauses loops out of range. Two kinds were still being decoded and mixed all the time:
##  1. loops inside their range but too faint to hear: at the very end of their reach, or held near silence by their owner.
##     Parked like audio308's when the engine's own gain for them is under FAINT even with the camera REACH m closer, and
##     looked at every frame while parked, so one that gets louder is back on the next frame.
##  2. one-shots started out of range (the yard's welding, the mast's gusts and cranks, far sky-car horns): fire-and-forget
##     players from the pools in POOLS that can't come into range before they end are stopped. Only those: other owners
##     may be waiting for their sound to finish.
static var ON := not OS.get_cmdline_user_args().has("--no-o737") and not preload("res://scripts/device.gd").lite()
static var DEBUG := OS.get_cmdline_user_args().has("--o737-debug")
const FAINT := -54.0        # dB of gain, before the file's own level (the loudest loop file reaches -5 dB) and the bus chain:
const WAKE := -52.0         # at most about -60 dB at the output, under a mix at -11 to -20
const REACH := 0.5          # m the camera and the sound may close in between two frames
const SPEED := 25.0         # m/s the camera and the sound may close in at while a one-shot plays
const MARK := &"o737_pool"
## script -> the array holding its fire-and-forget players
const POOLS := {"yard_life.gd": "sfx_players", "mast_fx.gd": "players", "junk_life.gd": "_one_shots", "snd.gd": "pool3"}

var near := {}              # instance id -> true: parked in range (or just past it)
var shot_seen := {}         # instance id -> frame a one-shot was first seen out of range
var stopped := 0
var faint_parks := 0
var _late: Array = []       # (--audio308-check) stopped one-shots until they would have ended: [position, reach, end time]
var late_min := INF
var late_in := 0

## the engine's gain for a player at distance d (AudioStreamPlayer3D::_get_attenuation_db and the max_distance fade)
static func gain_db(p: AudioStreamPlayer3D, d: float) -> float:
	var k := maxf(d, 0.01) / p.unit_size
	var v := 0.0
	match p.attenuation_model:
		AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE: v = linear_to_db(1.0 / k)
		AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE: v = linear_to_db(1.0 / (k * k))
		AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC: v = -20.0 * log(k)
	v = minf(v + p.volume_db, p.max_db)
	if p.max_distance > 0.0: v += linear_to_db(maxf(1.0 - d / p.max_distance, 0.0000001))
	return v

## far = distance past max_distance (audio308's measure)
func faint(a: AudioStreamPlayer3D, far: float) -> bool:
	return ON and gain_db(a, maxf(far + a.max_distance - REACH, 0.0)) < FAINT

func stays(a: AudioStreamPlayer3D, far: float) -> bool:
	return ON and gain_db(a, maxf(far + a.max_distance - REACH, 0.0)) < WAKE

## for owners that ask every frame whether their loop still runs: one parked here does (it isn't theirs to start again)
static func on(p: AudioStreamPlayer3D) -> bool:
	return p.playing or (ON and p.stream_paused)

func parked_near(a: AudioStreamPlayer3D) -> void:
	near[a.get_instance_id()] = true; faint_parks += 1
	if DEBUG: print("[o737] parked %s vol %.1f max %.0f" % [a.get_path(), a.volume_db, a.max_distance])

## the faint loops that are loud enough again
func wake(parked: Dictionary, ear: Vector3) -> Array:
	var out: Array = []
	for id in near.keys():
		var a = parked.get(id)
		if a == null or not is_instance_valid(a) or not a.is_inside_tree(): near.erase(id); continue
		if a.get_tree().paused: continue        # (audio308 and pause457 look after the pause)
		if not stays(a, a.global_position.distance_to(ear) - a.max_distance):
			near.erase(id); out.append(id)
	return out

static func pooled(a: AudioStreamPlayer3D) -> bool:
	if a.has_meta(MARK): return a.get_meta(MARK)
	var o := a.get_parent()
	var ok := false
	if o != null and o.get_script() != null:
		var pool = POOLS.get((o.get_script() as Script).resource_path.get_file())
		if pool != null: ok = (o.get(pool) as Array).has(a)
	a.set_meta(MARK, ok)
	return ok

func one_shot(a: AudioStreamPlayer3D, far: float) -> void:
	if not pooled(a): return
	var id := a.get_instance_id()
	var fr := Engine.get_process_frames()
	# on the second look (4 frames on): the mix's own passes have seen it start by then, as before
	if fr - int(shot_seen.get(id, -1000)) > 8: shot_seen[id] = fr; return
	var left := (a.stream.get_length() - a.get_playback_position()) / maxf(a.pitch_scale, 0.1)
	if far < 6.0 + SPEED * left: return
	shot_seen.erase(id)
	if preload("res://scripts/level/audio308/audio308.gd").CHECK: _late.append([a.global_position, a.max_distance, Time.get_ticks_msec() / 1000.0 + left])
	if DEBUG: print("[o737] stopped %s far %.0f left %.1f s" % [a.get_path(), far, left])
	a.stop(); stopped += 1

func check(ear: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_late = _late.filter(func(e): return now < e[2])
	for e in _late:
		var far: float = ear.distance_to(e[0]) - e[1]
		late_min = minf(late_min, far)
		if far < 0.0: late_in += 1
