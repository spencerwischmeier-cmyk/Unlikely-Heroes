extends Node
## phys303 logger (`--phys303-log[=secs]`, `--phys303-wait=<s>` (default 12), `--phys303-quit` quits after the window).
## Per physics tick, from two marker nodes that run first and last in the physics callbacks:
##   step   the engine's own part (sync, contact callbacks, Jolt step) = gap from the last script callback of one tick
##          to the first of the next, counted only when both ticks ran in the same frame (run with --fixed-fps 60 for
##          two ticks a frame at 120 Hz);
##   script all _physics_process callbacks (perf193_prof splits them by node).
## Plus Jolt monitors (active bodies, collision pairs, islands), a census of collision objects / ray nodes by owner,
## and, in an instrumented copy (tools/phys303_instrument.py), every space query by the line that made it.
var wait := 12.0
var secs := 30.0
var quit := false
var t := 0.0
var ticks := 0
var steps: PackedFloat32Array = []
var scripts: PackedFloat32Array = []
var act := 0.0; var pairs := 0.0; var isl := 0.0
var _first_us := 0; var _last_us := 0; var _last_frame := -1
var done := false
var _cleared := false
const Q := preload("res://scripts/level/phys303/phys303_q.gd")

class Mark extends Node:
	var L
	var first := true
	func _physics_process(_d: float) -> void:
		if first: L._first()
		else: L._last()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phys303-log="): secs = float(a.substr(14))
		if a.begins_with("--phys303-wait="): wait = float(a.substr(15))
		if a == "--phys303-quit": quit = true
		if a == "--phys303-stepprobe": probe = true
		if a.begins_with("--phys303-gaps="): gap_ms = float(a.substr(15))
	if gap_ms > 0.0:
		get_tree().physics_frame.connect(func(): _pf_us = Time.get_ticks_usec())
		get_tree().node_added.connect(_gap_node.bind(true))
		get_tree().node_removed.connect(_gap_node.bind(false))
	for f in [true, false]:
		var m := Mark.new(); m.L = self; m.first = f; m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.process_physics_priority = -1000000 if f else 1000000
		add_child(m)

## The gap splits in two: the deferred calls queued during the tick (flushed right after the callbacks; `_mark_q` is
## queued last, from the last callback) and the rest (queue_free deletions, the Jolt step, contact reports).
## `--phys303-stepprobe`: one tick in 60 the physics server is paused, so `rest` there is everything but the step.
var flushes: PackedFloat32Array = []
var rests: PackedFloat32Array = []
var rests_off: PackedFloat32Array = []
var _q_us := 0
var probe := false
var _off := false
func _mark_q() -> void:
	_q_us = Time.get_ticks_usec()
	_in_gap = true; _gap_add.clear(); _gap_rem.clear()

## `--phys303-gaps=<ms>`: for each gap longer than that, print what entered and left the tree inside it, by owner
var gap_ms := -1.0
var _in_gap := false
var _gap_add := {}
var _gap_rem := {}
var gap_rows := 0
var _pf_us := 0
func _gap_node(n: Node, added: bool) -> void:
	if not _in_gap: return
	var k: String = owner_of(n.get_parent()) + ">" + (n.get_script().resource_path.get_file() if n.get_script() else n.get_class()) if n.get_parent() else n.get_class()
	var d := _gap_add if added else _gap_rem
	d[k] = int(d.get(k, 0)) + 1

func _first() -> void:
	var now := Time.get_ticks_usec()
	var fr := Engine.get_process_frames()
	if t >= wait and not done and _last_us > 0 and fr == _last_frame:
		steps.append((now - _last_us) / 1000.0)
		if _q_us >= _last_us:
			flushes.append((_q_us - _last_us) / 1000.0)
			if _off: rests_off.append((now - _q_us) / 1000.0)
			else: rests.append((now - _q_us) / 1000.0)
	if _off: PhysicsServer3D.set_active(true); _off = false
	if _in_gap and fr == _last_frame and gap_ms > 0.0 and t >= wait and not done and (now - _q_us) / 1000.0 > gap_ms and gap_rows < 5000:
		gap_rows += 1
		var c231: Node = Game.level.get_node_or_null("Clip231") if is_instance_valid(Game.level) else null
		var cs := ("clip231 space %s bodies %d" % [c231.get("_space").is_valid(), (c231.get("_bodies") as Array).size()]) if c231 and c231.get("_space") != null else "clip231 -"
		print("[phys303] GAP %.1f ms (to physics_frame %.1f, after it %.1f) at %.2f s: added %s removed %s; %s" % [(now - _q_us) / 1000.0, (_pf_us - _q_us) / 1000.0, (now - _pf_us) / 1000.0, t, _top(_gap_add), _top(_gap_rem), cs])
	_in_gap = false
	_first_us = now

func _last() -> void:
	_last_us = Time.get_ticks_usec(); _last_frame = Engine.get_process_frames()
	_mark_q.call_deferred()
	if t < wait or done: return
	ticks += 1
	if probe and ticks % 30 == 7:
		PhysicsServer3D.set_active(false); _off = true
	if ticks % 120 == 1: _sample_moves(true)
	elif ticks % 120 == 2: _sample_moves(false)
	scripts.append((_last_us - _first_us) / 1000.0)
	act += Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)
	pairs += Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)
	isl += Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)

func _process(dt: float) -> void:
	t += dt
	if t >= wait and not _cleared: Q.stats.clear(); _cleared = true
	if not done and t >= wait + secs:
		done = true; _report()
		if quit: get_tree().quit()

static func _pct(a: PackedFloat32Array, p: float) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort()
	return b[clampi(int(p * b.size()), 0, b.size() - 1)]

static func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a: s += x
	return s / maxf(1.0, a.size())

static func owner_of(n: Node) -> String:
	var p := n
	while p != null:
		var s: Script = p.get_script()
		if s and s.resource_path != "": return s.resource_path.get_file()
		p = p.get_parent()
	return "-"

func census() -> Dictionary:
	var out := {}
	for n in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		var o: CollisionObject3D = n
		var k := "%s %s" % [o.get_class(), owner_of(o)]
		if o is Area3D:
			var a := o as Area3D
			var heard := false
			for sg in ["body_entered", "body_exited", "area_entered", "area_exited", "body_shape_entered", "area_shape_entered"]:
				if a.get_signal_connection_list(sg).size() > 0: heard = true
			k += " monitoring=%s heard=%s mask=%d" % [a.monitoring, heard, a.collision_mask]
		elif o is RigidBody3D:
			k += " sleeping=%s" % (o as RigidBody3D).sleeping
		if o.process_mode == Node.PROCESS_MODE_DISABLED or not o.can_process(): k += " (disabled)"
		out[k] = int(out.get(k, 0)) + 1
	for n in get_tree().root.find_children("*", "RayCast3D", true, false):
		var k := "RayCast3D %s enabled=%s" % [owner_of(n), (n as RayCast3D).enabled]
		out[k] = int(out.get(k, 0)) + 1
	for n in get_tree().root.find_children("*", "ShapeCast3D", true, false):
		var k := "ShapeCast3D %s enabled=%s" % [owner_of(n), (n as ShapeCast3D).enabled]
		out[k] = int(out.get(k, 0)) + 1
	var cam := get_viewport().get_camera_3d()
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		var a := n as AudioStreamPlayer3D
		if not a.is_inside_tree(): continue
		var far := cam != null and a.max_distance > 0.0 and a.global_position.distance_to(cam.global_position) > a.max_distance
		var k := "AudioStreamPlayer3D %s playing=%s%s" % [owner_of(a), a.playing, " out-of-range" if far and a.playing else ""]
		out[k] = int(out.get(k, 0)) + 1
	return out

## bodies whose transform changed between two ticks (sampled each second): moving a StaticBody3D re-inserts it
## in the broadphase every tick (an AnimatableBody3D is meant for that)
var _snap := {}
var moved := {}
var _samples := 0
func _sample_moves(first_half: bool) -> void:
	if first_half:
		_snap.clear()
		for n in get_tree().root.find_children("*", "CollisionObject3D", true, false):
			_snap[n.get_instance_id()] = (n as Node3D).global_transform
		return
	_samples += 1
	for id in _snap:
		var n := instance_from_id(id) as Node3D
		if n == null or not n.is_inside_tree(): continue
		if not n.global_transform.is_equal_approx(_snap[id]):
			var k := "%s %s" % [n.get_class(), owner_of(n)]
			moved[k] = int(moved.get(k, 0)) + 1

func _report() -> void:
	var n := maxi(1, ticks)
	print("[phys303] SUMMARY window %.0f s, ticks %d, step ms mean %.3f p50 %.3f p95 %.3f max %.2f (n %d), script ms mean %.3f p50 %.3f p95 %.3f, active %.1f pairs %.1f islands %.1f" % [
		secs, ticks, _mean(steps), _pct(steps, 0.5), _pct(steps, 0.95), _pct(steps, 1.0), steps.size(), _mean(scripts), _pct(scripts, 0.5), _pct(scripts, 0.95), act / n, pairs / n, isl / n])
	print("[phys303] gap split: deferred flush ms mean %.3f p95 %.3f, rest mean %.3f p50 %.3f p95 %.3f%s" % [_mean(flushes), _pct(flushes, 0.95), _mean(rests), _pct(rests, 0.5), _pct(rests, 0.95),
		(", rest with the physics server paused p50 %.3f (n %d) -> step p50 ~%.3f" % [_pct(rests_off, 0.5), rests_off.size(), _pct(rests, 0.5) - _pct(rests_off, 0.5)]) if not rests_off.is_empty() else ""])
	if not Q.stats.is_empty():
		var rows: Array = []
		var tc := 0; var tu := 0
		for k in Q.stats:
			rows.append([Q.stats[k][1], Q.stats[k][0], k]); tc += Q.stats[k][0]; tu += Q.stats[k][1]
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("[phys303] QUERIES per tick %.2f, ms per tick %.3f" % [float(tc) / n, tu / 1000.0 / n])
		for r in rows.slice(0, 30): print("[phys303]   q %7.2f/tick %7.4f ms/tick  %s" % [float(r[1]) / n, r[0] / 1000.0 / n, r[2]])
	var P := preload("res://scripts/level/phys303/phys303.gd")
	if P.CHECK: print("[phys303] CHECK checks %d misses %d" % [P.checks, P.misses])
	var mk := moved.keys(); mk.sort_custom(func(a, b): return moved[a] > moved[b])
	for k in mk.slice(0, 20): print("[phys303]   moving %6.1f a tick  %s" % [float(moved[k]) / maxf(1, _samples), k])
	var c := census()
	var keys := c.keys(); keys.sort_custom(func(a, b): return c[a] > c[b])
	for k in keys.slice(0, 40): print("[phys303]   obj %5d %s" % [c[k], k])

func _exit_tree() -> void:
	if not done and ticks > 0:
		done = true; secs = t - wait; _report()

static func _top(d: Dictionary) -> String:
	var ks := d.keys(); ks.sort_custom(func(a, b): return d[a] > d[b])
	var o: Array = []
	var tot := 0
	for k in d: tot += d[k]
	for k in ks.slice(0, 4): o.append("%d %s" % [d[k], k])
	return "%d (%s)" % [tot, ", ".join(o)]
