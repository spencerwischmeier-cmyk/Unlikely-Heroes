extends RefCounted
## soak496: the soak driver's checkpoint tour (`--soak496-cps[=<s at each>]`, default 25 s; with --soak258=<min>): Vesk
## stands on every checkpoint in turn (its fight starts if it has one), then quit to title + Continue; the save must put
## him back there. After each quit, once the new title is up: tweens of the old session that still run, and engine-wide
## state that did not come back (time scale, pause, bus levels, bus effects).

var on := false
var every := 25.0
var at := -1               # checkpoint under test
var want := Vector3.ZERO
var laps := 0
var missed := 0
var checked := 0
var left := 0              # quits after which something of the old session still ran
var _tw: Array = []        # the running tweens at the quit
var _bytes := {}           # sound name -> bytes, measured once
var _title := {}           # engine-wide state at the first title

func _init(args: PackedStringArray) -> void:
	for a in args:
		if a.begins_with("--soak496-cps"):
			on = true
			if a.contains("="): every = float(a.get_slice("=", 1))

## stands Vesk on the next checkpoint
func next() -> void:
	var cps: Array = Game.level.checkpoints
	at += 1
	if at >= cps.size(): at = 0; laps += 1
	want = cps[at].pos
	Game.player.global_position = want + Vector3(0, 0.1, 0); Game.player.velocity = Vector3.ZERO
	print("[soak496] checkpoint %d of %d, lap %d, %s" % [at + 1, cps.size(), laps + 1, want.snapped(Vector3(0.1, 0.1, 0.1))])

## what each piece with a `stats` table has found in this level: a later load should read like the first
func pieces(tag: String) -> void:
	var out: Array = []
	for n in Game.level.get_children():
		if n.get_script() != null and n.get("stats") is Dictionary and String(n.name).ends_with("495"): out.append("%s %s" % [n.name, n.stats])
	print("[soak496] pieces %s: %s" % [tag, "; ".join(out)])

## did Continue put him back on it? (a fight can have moved the last checkpoint on: the save's own spot counts)
func check() -> void:
	if at < 0: return
	var sv = Game.data.get("checkpoint_pos")
	var spot := Vector3(sv[0], sv[1], sv[2]) if sv is Array and sv.size() == 3 else want
	var d: float = Game.player.global_position.distance_to(spot)
	checked += 1
	if d > 3.0: missed += 1; print("[soak496] MISSED: %.1f m from the saved checkpoint %s after Continue (stood on %s)" % [d, spot, want])

func quitting(tree: SceneTree) -> void:
	_tw = tree.get_processed_tweens()

func state(tree: SceneTree) -> Dictionary:
	var s := { time_scale = Engine.time_scale, paused = tree.paused, buses = AudioServer.bus_count, ticks = Engine.physics_ticks_per_second }
	for i in AudioServer.bus_count:
		var fx := ""
		for e in AudioServer.get_bus_effect_count(i): fx += "%s%d " % [AudioServer.get_bus_effect(i, e).get_class().trim_prefix("AudioEffect"), int(AudioServer.is_bus_effect_enabled(i, e))]
		s["bus " + AudioServer.get_bus_name(i)] = "%.1f dB mute %s fx %s" % [AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i), fx]
	return s

## once the new title is up
func after_quit(tree: SceneTree, n: int) -> void:
	var run := _tw.filter(func(t): return t.is_valid() and t.is_running())
	if not run.is_empty():
		left += 1
		print("[soak496] LEFT RUNNING after quit %d: %d of %d tweens, for %s s so far" % [n, run.size(), _tw.size(), ", ".join(run.map(func(t): return "%.1f (loops left %d)" % [t.get_total_elapsed_time(), t.get_loops_left()]).slice(0, 12))])
	_tw.clear()
	_memory(n)
	var s := state(tree)
	if _title.is_empty(): _title = s; return
	for k in s: if str(s[k]) != str(_title.get(k)): print("[soak496] STATE after quit %d: %s is %s, was %s after the first quit" % [n, k, s[k], _title.get(k)])

## soak498: memory at the same moment of every quit (the new title is up, the level's late builders have not started), so
## quits compare; and how much of it is sound files, which Snd loads at first use and keeps
func _memory(n: int) -> void:
	var c := 0; var b := 0
	for k in Snd.streams:
		var v = Snd.streams[k]
		if not (v is AudioStream): continue
		c += 1
		if not _bytes.has(k): _bytes[k] = _size(v)
		b += int(_bytes[k])
	print("[soak498] title %d: static %.2f MB, objects %d, resources %d, sounds loaded %d of %d (%.2f MB)" % [n, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), c, Snd.streams.size(), b / 1048576.0])

static func _size(v: AudioStream) -> int:
	if v is AudioStreamWAV: return (v as AudioStreamWAV).data.size()
	if v is AudioStreamMP3: return (v as AudioStreamMP3).data.size()
	if v is AudioStreamOggVorbis and (v as AudioStreamOggVorbis).packet_sequence:
		var s := 0
		for page in (v as AudioStreamOggVorbis).packet_sequence.packet_data: for p in page: s += (p as PackedByteArray).size()
		return s
	return 0

func done() -> void:
	print("[soak496] tour: %d laps, %d checks, %d missed the checkpoint; quits with old tweens still running %d" % [laps, checked, missed, left])
