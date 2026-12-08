extends RefCounted
## rail66 (beta pass 8: the Market Terrace tile deck around the checkpoint at (-76, 4.1, -21) still caused about
## 7 falls per tour): railings along the open edges of tier 4 (final coordinates: x -84..-70, z -26..-14),
## with gaps only at the route mouths. `--no-rail66` leaves them out; `--rail66-map` prints a floor map round
## the deck once the level is up (a debug aid for finding mouths).
## The rails are the level's own railing() (white bar, cyan glow line), so rails31 reads them as edge railings
## and gives them its guard collider (a rail top cannot be stood on). rails31 raises guards only in fights unless
## the body carries the `rails66_zone` meta (set here): those guards are always up, as tier 4 is a plain
## walking deck where a jump over the rail only drops into the clouds.

## Mouths left open (final coordinates, from the --rail66-map floor map):
##   +z edge (z -14): x -84..-77, where the glide from tier 3 (x -92..-78, z -3) arrives
##   east edge (x -70): z -20..-15, the jump across to the chimney pillars (their tops 2 m above the deck)
##   -z edge (z -26): x -77..-73, the water-tower steps stand there (they are a wall of their own)
const INSET := 0.18
const Y := 4.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-rail66")

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--rail66-map"):
		var n := Node.new(); n.set_script(preload("res://scripts/level/areas/rail66_map.gd")); L.add_child(n)
	for a in OS.get_cmdline_user_args():      # stills: --rail66-at=x,z,yaw puts Vesk on the deck there
		if a.begins_with("--rail66-at="):
			var v := a.substr(12).split_floats(","); L.start_pos = Vector3(v[0], 4.1, v[1]); L.start_yaw = v[2]
	if not on() or not L.islands.has("tier4"): return
	var r: Rect2 = L.islands["tier4"]
	var x0 := r.position.x + INSET; var x1 := r.end.x - INSET
	var z0 := r.position.y + INSET; var z1 := r.end.y - INSET
	var segs := [
		[x0, z0, x0, z1],                  # west edge, whole length
		[x0, z0, -77.0, z0], [-73.0, z0, x1, z0],     # -z edge round the tower steps
		[x1, z0, x1, -20.0],               # east edge, north of the pillar jump
		[-77.0, z1, x1, z1],               # +z edge, east of the glide mouth
	]
	for sg in segs:
		L.railing(sg[0], sg[1], sg[2], sg[3], Y)
		var sb: Node = L.get_child(L.get_child_count() - 1)
		if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
