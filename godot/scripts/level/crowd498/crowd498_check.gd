extends Node
## `--crowd498-check[=secs]`: every frame, after the camera has moved, is anyone the camera sees still on the off-screen
## rate? Also: do the on-screen people's bones move every frame. Prints a line at the end and quits when secs is given.
var secs := 0.0
var t := 0.0
var seen := 0
var late := 0
var off_n := 0
var act_n := 0
var worst := 0.0

func _ready() -> void:
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowd498-check="): secs = float(a.get_slice("=", 1))

func _process(dt: float) -> void:
	var c := get_parent().get_node_or_null("Panic/Crowd")
	var cam := get_viewport().get_camera_3d()
	if c == null or cam == null or c.get("ready_") != true: return
	t += dt
	for p in c.people:
		if p.state == "gone" or not p.active or not p.node.visible: continue
		act_n += 1
		if p.off: off_n += 1
		if not cam.is_position_in_frustum(p.pos + Vector3(0, 0.9, 0)): continue
		seen += 1
		if p.off: late += 1; worst = maxf(worst, p.adt)
	if secs > 0.0 and t > secs:
		print("[crowd498] %.0f s: %d person-frames in range, %d%% on the off-screen rate; %d seen by the camera, %d of them late (%.3f%%), oldest pose %.3f s" % [t, act_n, 100 * off_n / maxi(act_n, 1), seen, late, 100.0 * late / maxi(seen, 1), worst])
		get_tree().quit()
