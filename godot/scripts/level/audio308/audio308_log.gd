extends Node
## audio308 logger (`--audio308-log[=secs]`, `--audio308-wait=<s>` (default 20), `--audio308-quit`). Over the window:
##   - the audio mixing thread's CPU (from /proc: the busiest thread that is not the main one; Linux only), % of a core
##   - every AudioStreamPlayer / 2D / 3D, sampled each second: playing, audible (3D: inside max_distance of the camera
##     and not below -60 dB; plain players: volume above -60 dB), out of range, by the script line that made it
##     (Engine.capture_script_backtraces at node_added, from the start of the run)
##   - streams playing (distinct stream resources), duplicate loops (same stream playing twice within 2 m)
##   - buses: effects, and how often something was playing on them
var wait := 20.0
var secs := 30.0
var quit := false
var t := 0.0
var done := false
var born := {}            # instance id -> creator key
var samples := 0
var acc := {}             # key -> [playing, audible, out_of_range] summed over samples
var tot := {playing = 0, audible = 0, out = 0, silent = 0, players = 0, streams = 0, dups = 0}
var bus_busy := {}        # bus name -> samples with a playing player on it
var _cpu0 := {}
var _wall0 := 0
var _next := 0.0
var bus_pk := {}          # bus index -> [sum of linear peak, max linear peak, frames]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--audio308-log="): secs = float(a.substr(15))
		if a.begins_with("--audio308-wait="): wait = float(a.substr(16))
		if a == "--audio308-quit": quit = true
	get_tree().node_added.connect(_added)

static func creator(n: Node) -> String:
	for bt in Engine.capture_script_backtraces():
		for i in bt.get_frame_count():
			var f: String = bt.get_frame_file(i)
			if f.contains("audio308"): continue
			return "%s:%d" % [f.get_file(), bt.get_frame_line(i)]
	return "(scene)"

static func owner_key(n: Node) -> String:
	var p := n.get_parent()
	while p and p.get_script() == null: p = p.get_parent()
	var f: String = (p.get_script() as Script).resource_path.get_file() if p else "?"
	var nm := String(n.name)
	var i := nm.length()
	while i > 0 and (nm[i - 1] as String).is_valid_int(): i -= 1
	return "owner %s / %s" % [f, nm.substr(0, i).rstrip("_@")]

func _added(n: Node) -> void:
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D:
		born[n.get_instance_id()] = creator(n)

static func proc_line(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)       # /proc files report size 0, so get_file_as_string reads nothing
	return f.get_line() if f else ""

static func threads() -> Dictionary:
	var out := {}
	var pid := OS.get_process_id()
	var d := DirAccess.open("/proc/%d/task" % pid)
	if d == null: return out
	for tid in d.get_directories():
		var st := proc_line("/proc/%d/task/%s/stat" % [pid, tid])
		var parts := st.substr(st.rfind(")") + 2).split(" ")
		if parts.size() > 13: out[tid] = int(parts[11]) + int(parts[12])     # utime + stime (ticks)
	return out

func _process(dt: float) -> void:
	t += dt
	if t < wait or done: return
	if _cpu0.is_empty(): _cpu0 = threads(); _wall0 = Time.get_ticks_usec(); _next = t
	for b in AudioServer.bus_count:
		var l := db_to_linear(maxf(AudioServer.get_bus_peak_volume_left_db(b, 0), AudioServer.get_bus_peak_volume_right_db(b, 0)))
		var e: Array = bus_pk.get(b, [0.0, 0.0, 0])
		e[0] += l * l; e[1] = maxf(e[1], l); e[2] += 1; bus_pk[b] = e
	if t >= _next:
		_next = t + 1.0
		_sample()
	if t >= wait + secs:
		done = true; _report()
		if quit: get_tree().quit()

func _sample() -> void:
	samples += 1
	var cam := get_viewport().get_camera_3d()
	var seen := {}
	var by_stream := {}
	for n in get_tree().root.find_children("*", "Node", true, false):
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D): continue
		tot.players += 1
		var playing: bool = n.playing
		if n is AudioStreamPlayer3D and n.stream_paused: tot.parked = int(tot.get("parked", 0)) + 1
		if not playing: continue
		var k: String = born.get(n.get_instance_id(), "") 
		if k == "": k = owner_key(n)
		var e: Array = acc.get(k, [0, 0, 0])
		e[0] += 1; tot.playing += 1
		var aud := true
		var out := false
		if float(n.volume_db) < -60.0: aud = false; tot.silent += 1
		if n is AudioStreamPlayer3D and cam:
			var a := n as AudioStreamPlayer3D
			if a.max_distance > 0.0 and a.global_position.distance_to(cam.global_position) > a.max_distance: aud = false; out = true; tot.out += 1; e[2] += 1
		if aud: e[1] += 1; tot.audible += 1
		acc[k] = e
		var bn := String(n.bus)
		bus_busy[bn] = int(bus_busy.get(bn, 0)) + 1
		if n.stream:
			var sid: int = n.stream.get_instance_id()
			var sp: String = n.stream.resource_path if n.stream.resource_path != "" else str(sid)
			seen[sp] = true
			if n is AudioStreamPlayer3D:
				var lst: Array = by_stream.get(sp, [])
				for q in lst:
					if (q as Vector3).distance_to(n.global_position) < 2.0: tot.dups += 1
				lst.append(n.global_position); by_stream[sp] = lst
	tot.streams += seen.size()

func _report() -> void:
	var c1 := threads()
	var wall := (Time.get_ticks_usec() - _wall0) / 1e6
	var hz := 100.0
	var pid := str(OS.get_process_id())
	var rows: Array = []
	for tid in c1:
		if not _cpu0.has(tid): continue
		rows.append([(c1[tid] - _cpu0[tid]) / hz / wall * 100.0, tid, proc_line("/proc/%s/task/%s/comm" % [pid, tid]).strip_edges()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var main_pct := 0.0; var audio_pct := 0.0
	for r in rows:
		if r[1] == pid: main_pct = r[0]
		elif r[2] == "godot" and audio_pct == 0.0: audio_pct = r[0]
	var n := maxf(1, samples)
	print("[audio308] SUMMARY window %.0f s: main thread %.1f%% of a core, audio thread %.1f%%; players %.1f, playing %.1f, audible %.1f, out of range %.1f, silent %.1f, streams %.1f, duplicate loops %.1f" % [
		wall, main_pct, audio_pct, tot.players / n, tot.playing / n, tot.audible / n, tot.out / n, tot.silent / n, tot.streams / n, tot.dups / n])
	for r in rows.slice(0, 6): print("[audio308]   thread %s %s %.1f%%" % [r[1], r[2], r[0]])
	var ks := acc.keys(); ks.sort_custom(func(a, b): return acc[a][0] > acc[b][0])
	for k in ks.slice(0, 30): print("[audio308]   play %5.1f audible %5.1f out %5.1f  %s" % [acc[k][0] / n, acc[k][1] / n, acc[k][2] / n, k])
	var park: Node = get_tree().root.get_node_or_null("Audio308")
	if park and park.CHECK: print("[audio308] CHECK wind-up lists: %d frames, %d enemy entries, %d differences" % [park.w_checks, park.w_seen, park.w_misses])
	if park and park.CHECK: print("[audio308] CHECK parked sounds' own bus peak: max %.1f dB over %d frames with something parked (-200 = silent)" % [park.probe_max, park.probe_frames])
	if park: print("[audio308]   parked now %.1f (avg), parks %d, resumes %d, handed back to owners %d" % [tot.get("parked", 0) / n, park.parks, park.resumes, park.handed])
	if park and park.quiet.ON: print("[o737]   faint loops parked in range %d times, out-of-range one-shots stopped %d%s" % [park.quiet.faint_parks, park.quiet.stopped, " (CHECK: closest any would have come before its end: %.1f m past its range, heard on %d frames)" % [park.quiet.late_min, park.quiet.late_in] if park.CHECK else ""])
	if not park: print("[audio308]   parked now %.1f (avg), park off" % [tot.get("parked", 0) / n])
	for b in AudioServer.bus_count:
		var nm := AudioServer.get_bus_name(b)
		var pk: Array = bus_pk.get(b, [0.0, 0.0, 1])
		print("[audio308]   bus %s level: peak-meter rms %.1f dB, max %.1f dB over %d frames" % [nm, linear_to_db(sqrt(pk[0] / maxf(1, pk[2]))), linear_to_db(pk[1]), pk[2]])
		var fx: Array = []
		for i in AudioServer.get_bus_effect_count(b):
			fx.append("%s%s" % [AudioServer.get_bus_effect(b, i).get_class().replace("AudioEffect", ""), "" if AudioServer.is_bus_effect_enabled(b, i) else "(off)"])
		print("[audio308]   bus %s -> %s, playing on it %.1f, effects %s" % [nm, AudioServer.get_bus_send(b), bus_busy.get(nm, 0) / n, fx])

func _exit_tree() -> void:
	if not done and samples > 0: done = true; _report()
