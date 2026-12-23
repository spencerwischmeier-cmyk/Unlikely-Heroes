extends Node
## o737 logger (`--o737-log[=secs]`, `--o737-wait=<s>` (default 20), `--o737-quit`): how loud each playing voice really is
## at the listener. audio308's logger calls a voice audible when it is inside its range; this one estimates its level at the
## Master bus four times a second: the file's own peak and RMS (mix233/rms.json), volume_db, the engine's roll-off
## (AudioStreamPlayer3D's own formula, with the max_distance fade) and the bus chain. Prints the voices by level band and, per
## sound, how much of its playing time was spent under FLOOR (its loudest peak below -60 dBFS).
const FLOOR := -60.0
const BANDS := [-1000.0, -80.0, -70.0, -60.0, -50.0, -40.0]
var wait := 20.0
var secs := 30.0
var quit := false
var t := 0.0
var _next := 0.0
var done := false
var namer: Node = preload("res://scripts/level/mix233/mix233_log.gd").new()   # (its names, file levels and bus sums; never in the tree)
var players := {}        # instance id -> player
var n_samples := 0
var most := 0
var bands := PackedInt32Array([0, 0, 0, 0, 0, 0])
var acc := {}            # "name [2D/3D] bus" -> [playing, under the floor, loudest peak]
var starts := {}         # name -> one-shot starts [all, under the floor]
var last := {}           # instance id -> [stream id, position]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 20000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o737-log="): secs = float(a.substr(11))
		if a.begins_with("--o737-wait="): wait = float(a.substr(12))
		if a == "--o737-quit": quit = true
	namer.rms = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/level/mix233/rms.json"))
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): players[p.get_instance_id()] = p
	get_tree().node_added.connect(func(n): if n is AudioStreamPlayer or n is AudioStreamPlayer3D: players[n.get_instance_id()] = n)

## the engine's own gain for a 3D player at distance d (AudioStreamPlayer3D::_get_attenuation_db and the max_distance fade)
static func gain_db(p: AudioStreamPlayer3D, d: float) -> float:
	var v := 0.0
	var k := d / p.unit_size
	match p.attenuation_model:
		AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE: v = linear_to_db(1.0 / (k + 0.00001))
		AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE: v = linear_to_db(1.0 / (k * k + 0.00001))
		AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC: v = -20.0 * log(k + 0.00001)
	v = minf(v + p.volume_db, p.max_db)
	if p.max_distance > 0.0: v += linear_to_db(maxf(0.0, 1.0 - d / p.max_distance))
	return maxf(v, -200.0)

func _process(dt: float) -> void:
	t += dt; namer.t = t
	if t < wait or done: return
	if t >= _next: _next = t + 0.25; _sample()
	if t >= wait + secs:
		done = true; _report()
		if quit: get_tree().quit()

func _sample() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	n_samples += 1
	var now := 0
	var bus_db := {}
	for id in players.keys():
		var p = players[id]
		if not is_instance_valid(p): players.erase(id); continue
		if not p.is_inside_tree() or not p.playing or p.stream_paused or p.stream == null: continue
		now += 1
		var nm: String = namer._name(p, p.stream)
		if not bus_db.has(p.bus): bus_db[p.bus] = namer._bus_db(p.bus)
		var r: Array = namer.rms.get(nm, [-22.0, -3.0, 1.0])
		var db: float = float(r[1]) + bus_db[p.bus] + (gain_db(p, cam.global_position.distance_to(p.global_position)) if p is AudioStreamPlayer3D else p.volume_db)
		var b := BANDS.size() - 1
		while db < BANDS[b] and b > 0: b -= 1
		bands[b] += 1
		var under: bool = db < FLOOR
		var key := "%s [%s] %s%s" % [nm, "3D" if p is AudioStreamPlayer3D else "2D", p.bus, "" if namer.rms.has(nm) else " (level guessed)"]
		var e: Array = acc.get_or_add(key, [0, 0, -999.0])
		e[0] += 1; e[2] = maxf(e[2], db)
		if under: e[1] += 1
		if not preload("res://scripts/level/audio308/audio308.gd").loops(p.stream):
			var at: float = p.get_playback_position()
			var l: Array = last.get(id, [0, 0.0])
			if l[0] != p.stream.get_instance_id() or at + 0.01 < l[1]:
				var s: Array = starts.get_or_add(nm, [0, 0]); s[0] += 1
				if under: s[1] += 1
			last[id] = [p.stream.get_instance_id(), at]
	most = maxi(most, now)

func _report() -> void:
	var n := maxf(1.0, n_samples)
	var all := 0
	for b in bands: all += b
	print("[o737] SUMMARY %d samples: playing %.1f (most at once %d); by estimated peak at Master: under -80 dB %.2f, -80..-70 %.2f, -70..-60 %.2f, -60..-50 %.2f, -50..-40 %.2f, louder %.2f" % [n_samples, all / n, most, bands[0] / n, bands[1] / n, bands[2] / n, bands[3] / n, bands[4] / n, bands[5] / n])
	var ks := acc.keys()
	ks.sort_custom(func(a, b): return acc[a][1] > acc[b][1] if acc[a][1] != acc[b][1] else acc[a][0] > acc[b][0])
	for k in ks.slice(0, 45): print("[o737]   under the floor %5.2f of %5.2f playing, loudest %6.1f dB  %s" % [acc[k][1] / n, acc[k][0] / n, acc[k][2], k])
	var sa := 0; var su := 0
	for k in starts: sa += starts[k][0]; su += starts[k][1]
	print("[o737] one-shots seen starting %d, under the floor %d" % [sa, su])
	ks = starts.keys(); ks.sort_custom(func(a, b): return starts[a][0] > starts[b][0])
	for k in ks.slice(0, 25): print("[o737]   started %3d, under %3d  %s" % [starts[k][0], starts[k][1], k])

func _exit_tree() -> void:
	if not done and n_samples > 0: done = true; _report()
	if is_instance_valid(namer): namer.free()
