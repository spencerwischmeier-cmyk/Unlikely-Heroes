extends Node
## farlife360 dev probe (`--farlife360-why=<file>`): which stage of the frame moves standing crowd people (react / cower in a
## stepless clip). Marker nodes at several process priorities read each person's shown position (node) and p.pos; the
## distance moved between markers is summed per stage, over frames where the person moved faster than 0.6 m/s.
const MARKS := [-1000, 1, 95, 105, 115, 122, 140, 160, 1000]
const STEPLESS := ["idle", "look", "wave", "shout", "cower"]
var out := ""
var crowd: Node
var snaps := {}            # stage index -> {person id -> Vector3}
var sums := {}             # stage name -> metres
var frames := 0
var t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--farlife360-why="): out = a.substr(17)
	for i in MARKS.size():
		var m := Node.new(); m.name = "Why%d" % i; m.process_priority = MARKS[i]
		add_child(m)
	set_process(true)
	process_priority = 1001

var why := {}
var lines: Array = []
func _mark(i: int) -> void:
	if crowd == null: return
	if i == 1: _why()
	var d := {}
	for p in crowd.people:
		if p.state != "react" and p.state != "cower": continue
		if not p.near or not (p.node as Node3D).visible or not (String(p.anim) in STEPLESS): continue
		d[p.node.get_instance_id()] = [(p.node as Node3D).position, p.pos]
	snaps[i] = d

func _process(dt: float) -> void:
	t += dt
	if crowd == null:
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv != null else null
		if crowd: for i in MARKS.size(): _hook(i)
		return
	# everything between this frame's markers
	var first: Dictionary = snaps.get(0, {})
	var last: Dictionary = snaps.get(MARKS.size() - 1, {})
	for id in first:
		if not last.has(id): continue
		var a: Vector3 = first[id][0]; var b: Vector3 = last[id][0]
		var tot := Vector2(b.x - a.x, b.z - a.z).length()
		if tot / maxf(dt, 0.001) < 0.6: continue
		frames += 1
		for i in range(1, MARKS.size()):
			var s0: Dictionary = snaps.get(i - 1, {}); var s1: Dictionary = snaps.get(i, {})
			if not s0.has(id) or not s1.has(id): continue
			var k := "node %d..%d" % [MARKS[i - 1], MARKS[i]]
			var dn: Vector3 = s1[id][0] - s0[id][0]
			sums[k] = float(sums.get(k, 0.0)) + Vector2(dn.x, dn.z).length()
			var kp := "pos  %d..%d" % [MARKS[i - 1], MARKS[i]]
			var dp: Vector3 = s1[id][1] - s0[id][1]
			sums[kp] = float(sums.get(kp, 0.0)) + Vector2(dp.x, dp.z).length()
	# between last frame's end and this frame's start (physics, other)
	if int(t * 2.0) != int((t - dt) * 2.0) and out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_line("frames moving %d  t %.0f" % [frames, t])
		var ks := sums.keys(); ks.sort()
		for k in ks: f.store_line("%s\t%.2f m" % [k, sums[k]])
		f.store_line("-- p.pos moved inside the crowd's step, by what was round them:")
		for k in why: f.store_line("%s\t%.2f m" % [k, why[k]])
		for l in lines: f.store_line(l)
		f.close()

## after the crowd's step: for each stander whose p.pos moved fast in it, what was round them
func _why() -> void:
	var s0: Dictionary = snaps.get(0, {})
	var pp: Vector3 = crowd._pp
	var dt := get_process_delta_time()
	for p in crowd.people:
		var id: int = p.node.get_instance_id()
		if not s0.has(id): continue
		var dp: Vector3 = p.pos - (s0[id][1] as Vector3)
		var m := Vector2(dp.x, dp.z).length()
		if m / maxf(dt, 0.001) < 0.6: continue
		var nd := 99.0; var ns := ""
		for q in crowd.people:
			if is_same(q, p) or q.state == "gone" or q.layer != p.layer: continue
			var d := Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length()
			if d < nd: nd = d; ns = q.state
		var vd := Vector2(pp.x - p.pos.x, pp.z - p.pos.z).length()
		var k := "vesk<1.1" if vd < 1.1 else ("by " + ns if nd < 0.76 else ("d105" if not crowd.d105.is_empty() else "none (nearest %s)" % ns))
		why[k] = float(why.get(k, 0.0)) + m
		if lines.size() < 80: lines.append("t %.2f %s st=%s anim=%s moved %.3f in %.3f s  nearest %.2f (%s)  vesk %.1f  dir (%.2f %.2f) face (%.2f %.2f) flee %s" % [t, p.species, p.state, p.anim, m, dt, nd, ns, vd, dp.x / maxf(m, 1e-4), dp.z / maxf(m, 1e-4), sin(p.yaw), cos(p.yaw), p.flee_from != Vector3.ZERO])

func _hook(i: int) -> void:
	var m: Node = get_child(i)
	var cb := func(): _mark(i)
	m.set_script(preload("res://scripts/level/farlife360/farlife360_mark.gd"))
	m.process_priority = MARKS[i]
	m.set("cb", cb)
	m.set_process(true)
