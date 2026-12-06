extends RefCounted
## fix72 (beta pass 10: two respawn spots still dropped Vesk off an edge). `--no-fix72` turns this off.
##  - Sorting Works checkpoint (-22, 0.1, 102) is 4 m from the east lip (x -18). The fence has an 8 m gap (z 98..106) for
##    a 4 m plank bridge (z 100..104), so Vesk slid off beside the bridge mouth. The checkpoint moves 2.5 m west and the
##    respawn faces east along the route, and low rails close the lip either side of the bridge (the bridge stays open).
##  - (The Terrace tier 3 checkpoint move lives in zz_fix69.gd.)
const X := -18.18

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-fix72"): return
	for c in L.checkpoints:
		if Vector2(c.pos.x + 22.0, c.pos.z - 102.0).length() < 1.0 and absf(c.pos.y - 0.1) < 0.5:
			c.pos = Vector3(-24.5, 0.1, 102.0); c["yaw"] = PI / 2
			break
	for z in [[98.1, 100.0], [104.0, 105.9]]:
		L.railing(X, z[0], X, z[1], 0.0)
		var sb: Node = L.get_child(L.get_child_count() - 1)
		if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
