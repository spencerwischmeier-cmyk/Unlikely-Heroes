extends Node
## spike294 logger (`--spike294-log[=ms]`, default 25): frame spikes. Every frame: wall time since the last frame, the
## engine's process / physics time, and what happened in it: Game signals (kills, hits, zone, checkpoint/save, combat
## events, boss), nodes created by kind (bot, effect, decal, light, sound player, UI), nodes removed, a cast voice line
## starting. Frames over the threshold print one row:
##   [spike294] SPIKE t frame_ms proc_ms phys_ms | added N (kinds) removed N | events
## At exit (the zone test quits when the fight is cleared): frames, spikes over the threshold, the 1% low (99th
## percentile frame time) and the worst 8 frames.
## Best with `--fixed-fps 60` (every frame the same 2 physics steps). Headless has no renderer, so shader and pipeline
## compiles are not in it; everything on the CPU side is.

var thr := 25.0
var last := 0
var frames: PackedFloat32Array = []
var spikes := 0
var worst: Array = []          # [ms, row]
var ev: Array = []
var kinds := {}
var added := 0
var removed := 0
var started := false
var t := 0.0
var vstream: AudioStream
var wait := 6.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -2100000000     # first: the time since the last frame's first node is one whole frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spike294-log="): thr = float(a.substr(15))
		if a.begins_with("--spike294-wait="): wait = float(a.substr(16))
	for s in Game.get_signal_list():
		var nm: String = s.name
		if nm.begins_with("script_") or nm == "ready" or nm.begins_with("tree_") or nm.begins_with("child_") or nm == "renamed" or nm.begins_with("editor_") or nm == "property_list_changed": continue
		Game.connect(nm, func(a = null, b = null, c = null, d = null): ev.append(nm + (" " + str(a) if a is String or a is int else "")))
	get_tree().node_added.connect(_added)
	get_tree().node_removed.connect(func(_n): removed += 1)

func _added(n: Node) -> void:
	added += 1
	var k := ""
	if n is GPUParticles3D or n is CPUParticles3D: k = "fx"
	elif n is Decal: k = "decal"
	elif n is Light3D: k = "light"
	elif n is AudioStreamPlayer or n is AudioStreamPlayer3D: k = "sound"
	elif n is Control: k = "ui"
	elif n is CharacterBody3D or n is RigidBody3D: k = "body"
	elif n is MeshInstance3D: k = "mesh"
	if k != "": kinds[k] = int(kinds.get(k, 0)) + 1
	if n.get_script() and n is Node3D and String(n.get_script().resource_path).get_file().begins_with("enemy"): ev.append("spawn " + String(n.get_script().resource_path).get_file().get_basename())

func _process(dt: float) -> void:
	t += dt
	var now := Time.get_ticks_usec()
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp != null and vp.playing and vp.stream != vstream and not (vp.stream is AudioStreamWAV):
		vstream = vp.stream; ev.append("voice " + vp.stream.resource_path.get_file().get_basename())
	if last > 0 and t > wait:
		started = true
		var ms := (now - last) / 1000.0
		frames.append(ms)
		if ms > thr or worst.size() < 8 or ms > worst.back()[0]:
			var ks: Array = []
			for k in kinds: ks.append("%s %d" % [k, kinds[k]])
			var row := "rt=%.2f t=%.1f %.1f ms (proc %.1f phys %.1f) | added %d (%s) removed %d | %s" % [Time.get_ticks_msec() / 1000.0, t, ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, added, ", ".join(ks), removed, ", ".join(ev.slice(0, 12))]
			if ms > thr: spikes += 1; print("[spike294] SPIKE ", row)
			worst.append([ms, row]); worst.sort_custom(func(x, y): return x[0] > y[0]); if worst.size() > 8: worst.pop_back()
	last = now
	ev.clear(); kinds.clear(); added = 0; removed = 0

func _exit_tree() -> void:
	if frames.is_empty(): return
	var s := frames.duplicate(); s.sort()
	var p99: float = s[int(s.size() * 0.99)]
	var avg := 0.0
	for x in s: avg += x
	print("[spike294] SUMMARY frames %d, over %.0f ms %d (%.2f%%), 1%% low %.1f ms, median %.1f ms, mean %.1f ms, worst %.1f ms" % [s.size(), thr, spikes, 100.0 * spikes / s.size(), p99, s[s.size() / 2], avg / s.size(), s[-1]])
	for w in worst: print("[spike294] WORST ", w[1])
	var S := preload("res://scripts/level/spike294/spike294.gd")
	if S.CHECK: print("[spike294] check: %d chaos list checks, %d differences" % [S.checks, S.misses])
