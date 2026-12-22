extends Node
## perf504's gain, measured inside one run (dev only): `--perf504-ab` with --no-perf504. After 34 s the loopers that are out of view
## (their box against the camera, worked out once) or past their draw distance are stopped and started in turns of 17 frames;
## prints the whole-frame time both ways. Headless, so the upload to the graphics card that is saved too is not in it.
const P := preload("res://scripts/level/perf504/perf504.gd")
var t := 0.0
var last := 0
var f := 0
var off_view: Array = []
var ms := [[], []]

func _process(dt: float) -> void:
	t += dt
	if t < 34.0: return
	var now := Time.get_ticks_usec()
	var side := (f / 17) % 2
	if f == 0: _collect()
	elif f % 17 >= 2: ms[side].append((now - last) / 1000.0)
	f += 1
	if f % 17 == 0:
		for n in off_view: if is_instance_valid(n): n.set_process_internal((f / 17) % 2 == 0)
	last = Time.get_ticks_usec()
	if f < 17 * 120: return
	var out: Array = []
	for a: Array in ms:
		a.sort()
		var s := 0.0
		for x in a.slice(a.size() / 10, a.size() * 9 / 10): s += x
		out.append(s / (a.size() * 9 / 10 - a.size() / 10))
	print("[perf504-ab] %d emitters rested; frame %.2f ms stepped, %.2f ms rested, saved %.2f ms (%d frames each)" % [off_view.size(), out[0], out[1], out[0] - out[1], ms[0].size()])
	get_tree().quit()

func _collect() -> void:
	var cam := get_viewport().get_camera_3d()
	var pl := cam.get_frustum()
	for n: CPUParticles3D in Game.level.find_children("*", "CPUParticles3D", true, false):
		if n.one_shot or not n.emitting or not n.is_visible_in_tree(): continue
		var r := P.reach(n)
		var end := n.visibility_range_end
		var out := end > 0.0 and cam.global_position.distance_to(n.global_position) > end + n.visibility_range_end_margin + P.SLACK
		for p: Plane in pl: out = out or p.distance_to(n.global_position) > r
		if out: off_view.append(n)
