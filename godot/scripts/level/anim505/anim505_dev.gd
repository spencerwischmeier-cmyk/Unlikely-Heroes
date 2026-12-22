extends Node
## anim505's checks (never in play):
##   --anim505-dump=N  gives every stopped person a copy that keeps running, shows the people at drawn frame N and compares
##                     clip place and pose with the copies, then quits.
##   --anim505-ab      from frame 1500 stops and wakes the hidden people in turn, 17 frames each (an odd block, see perf500),
##                     and times a frame's process pass both ways.
const A := preload("res://scripts/level/anim505/anim505.gd")
var main505: Node
var _at := 0
var _f := 0
var _ms := [[], []]
var _d := []

func _ready() -> void:
	process_priority = 5000000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anim505-dump="): _at = int(a.get_slice("=", 1))

func _bodies() -> Array:
	var out := []
	for g in A.GROUPS:
		var root := get_parent().get_node_or_null(g)
		if root: for ap in root.find_children("*", "AnimationPlayer", true, false): out.append([ap, ap.get_parent()])
	return out

func _process(_dt: float) -> void:
	_f += 1
	if _at > 0 and _f == 400: _twin()
	if _at > 0 and _f == _at: _dump()
	if _at > 0 or main505 == null or _f < 1500: return
	if _f == 1500: _d = _bodies().filter(func(e): return not e[1].is_visible_in_tree())
	var k := _f - 1500
	var on := (k / 17) % 2 == 0
	if k % 17 == 0:
		for e in _d:
			if on: main505._changed(e[0], e[1])
			else:
				main505._asleep.erase(e[0].get_instance_id()); e[0].active = true
	elif k % 17 > 1:      # from the first node's process to the last one's: every AnimationPlayer and Skeleton3D runs between
		_ms[int(on)].append((Time.get_ticks_usec() - int(main505.t0)) / 1000.0)
	if k == 17 * 80:
		_ms[0].sort(); _ms[1].sort()
		var r := _ms.map(func(a): return [a[a.size() / 4], a[a.size() / 2]])
		print("[anim505-ab] %d hidden people: process ms a frame, lower quarter / median: running %.3f / %.3f, stopped %.3f / %.3f, saved %.3f / %.3f (%d + %d frames)" % [_d.size(),
			r[0][0], r[0][1], r[1][0], r[1][1], r[0][0] - r[1][0], r[0][1] - r[1][1], _ms[0].size(), _ms[1].size()])
		get_tree().quit()

## a running copy of each stopped person, hidden from nobody and put far below the level
var _twins := []
func _twin() -> void:
	for e in _bodies():
		var ap: AnimationPlayer = e[0]
		if not main505._asleep.has(ap.get_instance_id()): continue
		var t: Node3D = e[1].duplicate()
		get_parent().add_child(t); t.position = Vector3(0, -300, 0); t.visible = true
		var ta: AnimationPlayer = t.find_children("*", "AnimationPlayer", true, false)[0]
		ta.active = true; ta.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		ta.speed_scale = ap.speed_scale; ta.play(ap.current_animation); ta.seek(ap.current_animation_position, true)
		ta.advance(main505.clock - float(main505._asleep[ap.get_instance_id()]))
		_twins.append([e, t, ta, ap.current_animation])

func _pose(b: Node) -> Array:
	var sk: Skeleton3D = b.find_children("*", "Skeleton3D", true, false)[0]
	return range(sk.get_bone_count()).map(func(j): return sk.get_bone_pose_rotation(j))

func _dump() -> void:
	var worst := 0.0; var worst_t := 0.0; var same := 0; var other := 0
	for w in _twins:
		var ap: AnimationPlayer = w[0][0]; var ta: AnimationPlayer = w[2]
		var n: Node = w[0][1]
		while n != get_parent():
			if n is Node3D: n.visible = true
			n = n.get_parent()
		if ap.current_animation != w[3]: other += 1; continue       # its scene gave it another clip meanwhile
		var ln := ap.current_animation_length
		var d := absf(ap.current_animation_position - ta.current_animation_position); d = minf(d, ln - d)
		var a := _pose(w[0][1]); var b := _pose(w[1]); var ang := 0.0
		for j in a.size(): ang = maxf(ang, rad_to_deg((a[j] as Quaternion).angle_to(b[j])))
		if d < 0.02: same += 1
		else: print("[anim505-dump] %s %s %.3f s apart" % [w[0][1].name, w[3], d])
		worst = maxf(worst, ang); worst_t = maxf(worst_t, d)
	print("[anim505-dump] %d people stopped for %.1f s: %d at the same place in the clip as a copy that never stopped, %d playing another clip by then; worst %.4f s, %.2f degrees" % [_twins.size(), main505.clock, same, other, worst_t, worst])
	get_tree().quit()
