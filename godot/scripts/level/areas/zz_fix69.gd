extends RefCounted
## fix69 (beta pass 9: "quick re-falls", Vesk fell again within 4 s of a respawn). `--no-fix69` turns it all off.
## Final world coordinates, level 1 only. Follows fix65 (moved checkpoints + respawn yaw) and rail66 (edge rails with
## the `rails66_zone` meta, so rails31 gives them an always-on guard collider).
##  - Cableway station checkpoint (-27, 6.7, -40) sat 4 m from the open west mouth (where the gardens hooks arrive):
##    it moves 1.5 m east and the respawn faces east, along the route to the cable. Mouths stay open.
##  - Terrace tier 3 checkpoint (-85, 4.9, 3) was 6 m from the open lip at z -3 (a way in from tier 2, so no rail); the first move (to z -0.5) went the wrong way,
##    it now sits at z 4.0 (7 m from the lip, solid deck, floor-mapped) and still faces the glide (fix72).
##  - Roof Gardens promenade (x -56..-50, z -40..-14): rails along both long edges, from the south entrance up to
##    z -36.6; the north end (corridor, hooks) stays open. The east lip there was where Vesk walked off.
## `--fix69-log` prints what was done; `--fix69-map=x,z` prints a floor map (debug).
const GR := 0.18

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fix69")

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--fix69-map="):
			var n := Node.new(); n.set_script(preload("res://scripts/level/areas/fix69_map.gd")); n.set_meta("c", a.substr(12)); L.add_child(n)
	if not on(): return
	var dbg := args.has("--fix69-log")
	for c in L.checkpoints:
		if Vector2(c.pos.x + 27.0, c.pos.z + 40.0).length() < 1.0 and absf(c.pos.y - 6.7) < 0.7:
			c.pos = Vector3(-25.5, 6.7, -40.0); c["yaw"] = PI / 2
			if dbg: print("[fix69] cableway checkpoint moved")
			break
	for c in L.checkpoints:      # tier 3 checkpoint: 6 m from the open south edge (the way in from tier 2); move it north, facing the glide
		if Vector2(c.pos.x + 85.0, c.pos.z - 3.0).length() < 1.0 and absf(c.pos.y - 4.9) < 0.7:
			c.pos = Vector3(-85.0, c.pos.y, 4.0); c["yaw"] = 0.0
			if dbg: print("[fix69] tier3 checkpoint moved")
			break
	if L.islands.has("promenade"):
		var r: Rect2 = L.islands["promenade"]
		var y: float = L.heights.get("promenade", 8.8)
		_rail(L, r.end.x - GR, -36.6, r.end.x - GR, r.end.y - 0.5, y)
		_rail(L, r.position.x + GR, -36.6, r.position.x + GR, r.end.y - 0.5, y)

static func _rail(L, x1: float, z1: float, x2: float, z2: float, y: float) -> void:
	L.railing(x1, z1, x2, z2, y)
	var sb: Node = L.get_child(L.get_child_count() - 1)
	if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
	if OS.get_cmdline_user_args().has("--fix69-log"): print("[fix69] rail (%.1f,%.1f)-(%.1f,%.1f) y %.1f" % [x1, z1, x2, z2, y])
