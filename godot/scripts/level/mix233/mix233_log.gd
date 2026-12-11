extends Node
## mix233 dev logger (`--mix233-log[=out.tsv]`; run with --no-title --story-auto --no-cutscenes --flow-pace): every 0.25 s
## it estimates what is heard at the camera from every playing player: its volume_db, its bus chain (bus volume plus
## the bus Amplify effects, which carry voice176's duck), its 3D roll-off (inverse distance x the linear max_distance
## fade, as amb196_walk) and the file's own loudness (active RMS, rms.json, made by ../art/mix233_rms.py). Per story zone and
## per bus it keeps the mean level in calm and in fight moments, and at exit prints:
##   - a zone table (Music / SFX / Amb / World / Voice dB, calm and fight),
##   - voice masking: share of voiced time where everything else is within MASK_DB of the line, and the top maskers,
##   - repeats: one-shots that played the same sample twice in a row within REPEAT_S, and the most frequent samples,
##   - jumps: calm bed level (Music + Amb + World) between neighbouring zones, and 1 s jumps > 6 dB in calm.
## Headless has no real mixer, so this is an estimate; it is good for comparing before / after.

const MASK_DB := 6.0
const REPEAT_S := 4.0
const BUSES := ["Music", "SFX", "Amb", "World", "Voice"]
const HERO := ["jet_loop", "grind_loop", "glide_wind", "thrust", "air_rush"]
var out := ""
var rms := {}
var zone_order: Array = []
var acc := {}          # zone -> { "calm"/"fight" -> { bus -> [pow sum, n] }, bed -> [..], ... }
var mask := {}         # zone -> [voiced samples, masked samples]
var maskers := {}      # name -> masked samples where it was loudest non-voice
var starts := {}       # name -> count
var repeats := {}      # name -> count of same-sample-in-a-row within REPEAT_S
var _last_name := {}   # bus -> [name, t]
var _seen := {}        # player instance id -> stream it was playing
var _pos := {}         # player instance id -> playback position last sample
var jumps: Array = []
var _bed_hist: Array = []
var t := 0.0
var _acc := 0.0
var _done := false

func _ready() -> void:
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mix233-log="): out = a.substr(13)
	var f := FileAccess.open("res://scripts/level/mix233/rms.json", FileAccess.READ)
	if f: rms = JSON.parse_string(f.get_as_text())

func _bus_db(bus: StringName) -> float:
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

static func top_bus(bus: StringName) -> String:
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i > 0 and guard < 8:
		var nm := String(AudioServer.get_bus_name(i))
		if BUSES.has(nm): return nm
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return "Master"

var _rev := {}
var _rev_t := -99.0
## a name for a duplicated loop stream (no resource path): Snd.loop3's copies, Snd.loop players, the director's beds
func _loop_names() -> void:
	_rev_t = t
	for c in Snd._loop_streams: _rev[Snd._loop_streams[c]] = c
	for n in Snd.loops: if is_instance_valid(Snd.loops[n]): _rev[(Snd.loops[n] as AudioStreamPlayer).stream] = n
	var d = Snd.director
	if d and d.get("beds") is Dictionary:
		for a in d.beds: if is_instance_valid(d.beds[a]): _rev[d.beds[a].stream] = "amb_" + str(a)

func _name(p: Node, s: AudioStream) -> String:
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	if t - _rev_t > 5.0: _loop_names()
	if _rev.has(s): return str(_rev[s])
	if p.get_parent() and p.get_parent().get_script(): return "?%s:%s" % [p.get_parent().get_script().resource_path.get_file().get_basename(), p.get_parent().name]
	if p.has_meta("n"): return str(p.get_meta("n"))
	return "?" + String(p.name)

func _physics_process(dt: float) -> void:
	if _done or Game.player == null or Game.story == null: return
	t += dt; _acc += dt
	if _acc < 0.25: return
	_acc = 0.0
	_sample()

func _sample() -> void:
	var st = Game.story
	var z: String = st.current_id() if st.has_method("current_id") else ""
	if z == "": return
	if not zone_order.has(z): zone_order.append(z)
	var fight: bool = st.active and (st.alive as Array).size() > 0
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam else Game.player.global_position
	var per := {}
	for b in BUSES: per[b] = 0.0
	var loud: Array = []   # [db, name, bus]
	var players: Array = get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)
	for p in players:
		if not p.playing or p.stream == null: continue
		var s: AudioStream = p.stream
		var nm := _name(p, s)
		var hero := false
		for h in HERO: if nm.contains(h): hero = true
		var b := top_bus(p.bus)
		if not per.has(b): continue
		var looped: bool = s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)
		# one-shot starts (a player we have not seen on this stream, or a restart)
		var key: int = p.get_instance_id()
		var pos: float = p.get_playback_position()
		var fresh: bool = _seen.get(key) != s or pos + 0.01 < float(_pos.get(key, 0.0))
		_pos[key] = pos
		if not looped and fresh and not (s is AudioStreamWAV and b == "Voice"):
			starts[nm] = int(starts.get(nm, 0)) + 1
			var grp := b + ":" + nm.rstrip("0123456789_")
			var last: Array = _last_name.get(grp, ["", -99.0])
			if last[0] == nm and t - float(last[1]) < REPEAT_S and b != "Voice": repeats[nm] = int(repeats.get(nm, 0)) + 1
			_last_name[grp] = [nm, t]
		_seen[key] = s
		if hero: continue
		var r: Array = rms.get(nm, [-22.0, -10.0, 1.0])
		var db: float = p.volume_db + _bus_db(p.bus) + float(r[0])
		if s is AudioStreamWAV and b == "Voice": continue   # (a voice hold: silence)
		if p is AudioStreamPlayer3D:
			var d: float = maxf(ear.distance_to(p.global_position), 0.1)
			var g := (p as AudioStreamPlayer3D).unit_size / d
			var md: float = p.max_distance
			if md > 0.0: g *= maxf(0.0, 1.0 - d / md)
			if g <= 0.0: continue
			if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED: db += minf(linear_to_db(g), 0.0)
		if db < -80.0: continue
		per[b] += pow(10.0, db / 10.0)
		loud.append([db, nm, b])
	var mode := "fight" if fight else "calm"
	if not acc.has(z): acc[z] = { calm = {}, fight = {} }
	var A: Dictionary = acc[z][mode]
	var src: Dictionary = A.get("src", {})
	for x in loud: if x[2] != "Voice": src[x[1]] = float(src.get(x[1], 0.0)) + pow(10.0, float(x[0]) / 10.0)
	A["src"] = src
	for b in BUSES:
		var e: Array = A.get(b, [0.0, 0])
		e[0] += per[b]; e[1] += 1; A[b] = e
	var bed: float = per.Music + per.Amb + per.World
	var eb: Array = A.get("bed", [0.0, 0]); eb[0] += bed; eb[1] += 1; A["bed"] = eb
	var tot: float = per.Music + per.SFX + per.Amb + per.World
	var et: Array = A.get("all", [0.0, 0]); et[0] += tot; et[1] += 1; A["all"] = et
	# masking: a cast line playing
	if Snd.talking():
		var m: Array = mask.get(z, [0, 0])
		m[0] += 1
		var vdb := _db(per.Voice)
		if vdb - _db(tot) < MASK_DB:
			m[1] += 1
			loud.sort_custom(func(x, y): return x[0] > y[0])
			for x in loud:
				if x[2] != "Voice": maskers[x[1]] = int(maskers.get(x[1], 0)) + 1; break
		mask[z] = m
	# calm jumps
	_bed_hist.append(_db(bed))
	if _bed_hist.size() > 5: _bed_hist.pop_front()
	if not fight and _bed_hist.size() == 5 and absf(_bed_hist[4] - _bed_hist[0]) > 6.0 and not Game.input_locked:
		jumps.append("%.1f %s %+.1f dB (%.1f -> %.1f)" % [t, z, _bed_hist[4] - _bed_hist[0], _bed_hist[0], _bed_hist[4]])
		_bed_hist.clear()

static func _db(p: float) -> float:
	return 10.0 * log(maxf(p, 1e-12)) / log(10.0)

static func _mean(e) -> String:
	if e == null or int(e[1]) == 0: return "   -  "
	return "%6.1f" % _db(float(e[0]) / float(e[1]))

func _exit_tree() -> void:
	report()

func report() -> void:
	if _done: return
	_done = true
	var lines: Array = []
	lines.append("[mix233] zone            mode  |  Music    SFX    Amb  World  Voice |   bed    all | mask%")
	for z in zone_order:
		for mode in ["calm", "fight"]:
			var A: Dictionary = acc[z][mode]
			if A.is_empty(): continue
			var row := "[mix233] %-15s %-5s | " % [z, mode]
			for b in BUSES: row += _mean(A.get(b)) + " "
			row += "| " + _mean(A.get("bed")) + " " + _mean(A.get("all"))
			if mode == "calm" or true:
				var m: Array = mask.get(z, [0, 0])
				row += " | %3.0f%% of %d" % [100.0 * m[1] / maxf(1, m[0]), m[0]] if mode == "calm" else ""
			lines.append(row)
			var src: Dictionary = A.get("src", {})
			var n: int = int(A.get("all", [0.0, 1])[1])
			var ks := src.keys(); ks.sort_custom(func(a, b): return src[a] > src[b])
			lines.append("[mix233]     top: " + ", ".join(ks.slice(0, 6).map(func(k): return "%s %.0f" % [k, _db(float(src[k]) / maxf(1, n))])))
	var tm := 0; var tv := 0
	for z in mask: tv += mask[z][0]; tm += mask[z][1]
	lines.append("[mix233] voice masked (others within %.0f dB): %d of %d voiced samples (%.0f%%)" % [MASK_DB, tm, tv, 100.0 * tm / maxf(1, tv)])
	var mk := maskers.keys(); mk.sort_custom(func(a, b): return maskers[a] > maskers[b])
	lines.append("[mix233] top maskers: " + ", ".join(mk.slice(0, 10).map(func(k): return "%s %d" % [k, maskers[k]])))
	var rk := repeats.keys(); rk.sort_custom(func(a, b): return repeats[a] > repeats[b])
	var rsum := 0
	for k in repeats: rsum += repeats[k]
	lines.append("[mix233] repeats (same sample again within %.0f s): %d; top: %s" % [REPEAT_S, rsum, ", ".join(rk.slice(0, 12).map(func(k): return "%s %d/%d" % [k, repeats[k], starts.get(k, 0)]))])
	var sk := starts.keys(); sk.sort_custom(func(a, b): return starts[a] > starts[b])
	lines.append("[mix233] most played (per min): " + ", ".join(sk.slice(0, 14).map(func(k): return "%s %.1f" % [k, starts[k] * 60.0 / maxf(t, 1.0)])))
	# neighbour jumps (calm bed)
	var prev := ""; var pv := 0.0
	var nj: Array = []
	for z in zone_order:
		var e = acc[z].calm.get("bed")
		if e == null or int(e[1]) == 0: continue
		var v := _db(float(e[0]) / float(e[1]))
		if prev != "": nj.append("%s->%s %+.1f" % [prev, z, v - pv])
		prev = z; pv = v
	lines.append("[mix233] calm bed between zones: " + ", ".join(nj))
	lines.append("[mix233] calm 1 s jumps > 6 dB: %d %s" % [jumps.size(), "; ".join(jumps.slice(0, 12))])
	for l in lines: print(l)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")
