extends Node
## audio308: audio cost and voice count (`--no-audio308` turns it off).
## Godot has no virtual voices: a looping AudioStreamPlayer3D beyond its max_distance is silent (the engine skips it
## when panning) but its stream keeps decoding and running through the mixer for ever. On level 1 about 60 of the
## ~80 playing players sit out of range at any time (turbines, lifts, sparkles, garden/terrace/yard/junk beds).
## Park: each frame, a looping 3D player more than MARGIN past its max_distance from the camera is paused
## (stream_paused) and resumed from the same spot once it is back within max_distance + MARGIN, so it is still
## outside its audible range when it starts again: nothing heard changes. While parked its internal physics tick
## (panning for every listener, ~5 us a tick each) is off as well.
## An owner that restarts its sound itself (play() clears stream_paused) gets it back; after the third time it is
## left alone for good. Leaving a pause un-pauses every player (engine), and they are parked again after SETTLE.
static var ON := not OS.get_cmdline_user_args().has("--no-audio308")
static var MARGIN := 6.0       # `--audio308-margin=<m>` (dev: a negative one makes the check route audible sounds too)
## `--audio308-check`: instead of pausing, route each sound that would be parked to a bus of its own ("A308Probe",
## sent nowhere) and record that bus's peak while they sit there: -200 dB all along means they were silent.
static var CHECK := OS.get_cmdline_user_args().has("--audio308-check")
var old_bus := {}
var probe_max := -200.0
var probe_frames := 0
var loud_logged := 0
static var DEBUG := OS.get_cmdline_user_args().has("--audio308-debug")
var players: Array = []          # AudioStreamPlayer3D
var parked := {}                 # instance id -> player
const STRIDE := 4
const JUMP := 1.4
var last_cam := Vector3.INF
var seen := {}                   # instance id -> frame it was first seen playing out of range
const SETTLE := 30
var backs := {}                  # instance id -> times it was un-paused by someone else
var last_pause := -1000
var own := {}                    # instance id -> true: its owner restarts it, leave alone
var parks := 0
var resumes := 0
var handed := 0

const O737 := preload("res://scripts/level/o737/o737.gd")      # o737: loops too faint to hear, one-shots nobody can hear
var quiet: O737 = O737.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--audio308-margin="): MARGIN = float(a.substr(18))
	process_priority = 1000      # after every owner moved or restarted its sounds this frame
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): players.append(n)
	get_tree().node_added.connect(_added)

func _added(n: Node) -> void:
	if n is AudioStreamPlayer3D: players.append(n)

static func loops(s: AudioStream) -> bool:
	if s == null: return false
	if s is AudioStreamWAV: return (s as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	if "loop" in s: return bool(s.get("loop"))
	return false

func _process(_dt: float) -> void:
	if CHECK:
		var pb := AudioServer.get_bus_index("A308Probe")
		if pb < 0:
			AudioServer.add_bus(); pb = AudioServer.bus_count - 1; AudioServer.set_bus_name(pb, "A308Probe"); AudioServer.set_bus_send(pb, "")
		elif not parked.is_empty():
			probe_frames += 1
			var pk := maxf(AudioServer.get_bus_peak_volume_left_db(pb, 0), AudioServer.get_bus_peak_volume_right_db(pb, 0))
			probe_max = maxf(probe_max, pk)
			if pk > -120.0 and loud_logged < 40:
				loud_logged += 1
				var cam0 := get_viewport().get_camera_3d()
				for id in parked:
					var q: AudioStreamPlayer3D = parked[id]
					if is_instance_valid(q) and cam0 and q.global_position.distance_to(cam0.global_position) < q.max_distance: print("[audio308] CHECK heard %.1f dB f=%d: %s far=%.1f playing=%s stream=%s" % [pk, Engine.get_process_frames(), q.get_path(), q.global_position.distance_to(cam0.global_position) - q.max_distance, q.playing, q.stream.resource_path.get_file() if q.stream else "-"])
	if CHECK: _check_windups()
	if get_tree().paused: last_pause = Engine.get_process_frames()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	var dead := false
	# a quarter of the players each frame (MARGIN covers 4 frames of camera travel up to JUMP a frame); a camera that
	# moved further than that in one frame (a cut, a teleport, a respawn) gets every player looked at at once
	var full := c.distance_to(last_cam) > JUMP
	last_cam = c
	var k := 0 if full else Engine.get_process_frames() % STRIDE
	for i in range(k, players.size(), 1 if full else STRIDE):
		var p = players[i]
		if not is_instance_valid(p) or not p.is_inside_tree(): dead = true; continue
		var a := p as AudioStreamPlayer3D
		var id := a.get_instance_id()
		if own.has(id) or a.max_distance <= 0.0: continue
		var far := a.global_position.distance_to(c) - a.max_distance
		if parked.has(id):
			if CHECK:
				if (far < MARGIN and not quiet.stays(a, far)) or not a.playing: a.bus = old_bus.get(id, a.bus); old_bus.erase(id); parked.erase(id); resumes += 1
			elif not a.stream_paused:
				# the owner called play() itself, or the tree came out of a pause (the engine un-pauses every player
				# then): let it go; one that keeps being restarted (an owner that polls `playing`) is left alone
				parked.erase(id); handed += 1; a.set_physics_process_internal(true)
				if Engine.get_process_frames() - last_pause > STRIDE * 2 and (a.playing or not O737.ON):     # (o737: stopped by its owner is no restart)
					backs[id] = int(backs.get(id, 0)) + 1
					if backs[id] >= 3: own[id] = true
				if DEBUG: print("[audio308] handed back %s playing=%s paused_tree=%s far=%.1f t=%d" % [a.get_path(), a.playing, get_tree().paused, far, Engine.get_process_frames()])
			elif far < MARGIN and not quiet.stays(a, far) and not (get_tree().paused and not a.can_process() and preload("res://scripts/level/pause457/pause457.gd").ON):   # pause457: not under the pause menu (the resume un-pauses it)
				a.stream_paused = false; a.set_physics_process_internal(true); parked.erase(id); resumes += 1
		elif a.playing and (far > MARGIN or quiet.faint(a, far)) and loops(a.stream):
			# a player only just started (play() this frame or last) gets its playback set up by the engine a frame
			# later, which clears stream_paused again: wait until it has played SETTLE frames out of range
			var f0: int = seen.get(id, -1)
			if f0 < 0: seen[id] = Engine.get_process_frames()
			elif Engine.get_process_frames() - f0 >= SETTLE:      # (SETTLE counts frames, not visits)
				seen.erase(id); parked[id] = a; parks += 1
				if CHECK: old_bus[id] = a.bus; a.bus = &"A308Probe"
				else: a.stream_paused = true; a.set_physics_process_internal(false)   # its per-tick panning too
				if far <= MARGIN: quiet.parked_near(a)
		elif O737.ON and far > MARGIN and a.playing: quiet.one_shot(a, far)
		else:
			seen.erase(id)
	for id in quiet.wake(parked, c):     # o737: a faint loop parked in range is looked at every frame, so a rising volume is heard at once
		if CHECK: parked[id].bus = old_bus.get(id, parked[id].bus); old_bus.erase(id)
		else: parked[id].stream_paused = false; parked[id].set_physics_process_internal(true)
		parked.erase(id); resumes += 1
	if CHECK: quiet.check(c)
	if dead:
		players = players.filter(func(p): return is_instance_valid(p) and p.is_inside_tree())
		for id in parked.keys(): if not is_instance_valid(parked[id]): parked.erase(id)
		for id in seen.keys(): if not is_instance_id_valid(id): seen.erase(id)
		if preload("res://scripts/level/reload410/reload410.gd").ON: for id in backs.keys() + own.keys(): if not is_instance_id_valid(id): backs.erase(id); own.erase(id)   # reload410: (lives on the root) the old levels' players go too

## audio_space's wind-up check (crew roller rivets, hornet aim, Crane Bot moves) looked at every "targets" node each
## frame (crates, switches, hazards, relays too: the group is mostly props), reading each one's script path: ~0.3 ms a
## frame in calm areas. Only enemies (group "bots", enemy.gd) and the Crane Bot (group "boss") ever telegraph, and
## both join "targets" with them, so this walks those two groups instead (still only the ones in "targets").
static func windup_nodes(tree: SceneTree) -> Array:
	var out: Array = []
	for g in [&"bots", &"boss"]:
		for b in tree.get_nodes_in_group(g):
			if b.is_in_group(&"targets") and not out.has(b): out.append(b)
	return out

const TELL := ["enemy_crew_roller.gd", "enemy_hornet.gd", "cranebot.gd"]
var w_checks := 0
var w_misses := 0
var w_seen := 0
func _check_windups() -> void:
	var tells := func(b): return b is Node3D and b.get_script() != null and TELL.has((b.get_script() as Script).resource_path.get_file())
	var old: Array = get_tree().get_nodes_in_group("targets").filter(tells)
	var now: Array = windup_nodes(get_tree()).filter(tells)
	w_checks += 1; w_seen += old.size()
	if old.size() != now.size() or old.any(func(b): return not now.has(b)):
		w_misses += 1
		if w_misses <= 5: print("[audio308] CHECK wind-up list differs: targets %d, bots+boss %d" % [old.size(), now.size()])
