extends RefCounted
## g907 (`--no-g907` = as before; PC only): loot crates with something inside them. Of the 76 crates, these stood in a dock robot, a
## bale, a cable spool, barrels, jars, a post or a wall, which showed when the crate was smashed or stuck out of its sides.
## Each stands beside it now: the nearest place (0.3 to 1.6 m) where nothing drawn enters it. Same crates, sizes, turns and pay.
## Left: the crate in the gardens' hedge at (-68, 8.8, 3); beside it, it stood in the way to the ledge below.
## `--g907-log` checks the new places: floor under all four corners and nothing solid in the crate.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g907") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g907-log")

const MOVE := [      # [where it stood (final world place), the step aside]
	[Vector3(6.0, 0.0, -99.0), Vector3(0.26, 0, -0.97)],        # the dock robot at the Yard Gate
	[Vector3(12.0, 0.0, 118.0), Vector3(-0.61, 0, 0.35)],       # a bale
	[Vector3(-60.0, 0.0, 27.0), Vector3(-0.18, 0, -0.68)],      # market goods
	[Vector3(-33.0, 0.0, -128.0), Vector3(-0.64, 0, 0.64)],     # a cable spool
	[Vector3(57.0, 3.0, -38.8), Vector3(-0.43, 0, 0.25)],       # the barge's jars
	[Vector3(92.0, 6.0, -44.0), Vector3(-0.23, 0, 0.87)],       # Pier C's barrels
	[Vector3(-54.5, 8.8, -31.0), Vector3(0.49, 0, -0.49)],      # a bench in the gardens
	[Vector3(-58.2, 10.0, -66.0), Vector3(-0.35, 0, 0.2)],      # a planter's side
	[Vector3(147.0, 0.0, 39.0), Vector3(0.87, 0, 0.23)],        # a steel post
	[Vector3(-5.0, 0.0, 118.0), Vector3(0.3, 0, 0)],            # a cable spool
	[Vector3(-52.0, 0.0, -103.5), Vector3(0.3, 0, 0)],          # barrels
	[Vector3(-88.0, 4.8, 5.0), Vector3(0.3, 0, 0)],             # a duffel bag
	[Vector3(42.0, 0.0, -104.5), Vector3(-0.25, 0, -0.43)],     # a steel frame
	[Vector3(-18.0, 0.0, 18.0), Vector3(-0.15, 0, -0.26)],      # a grind rail's end
	[Vector3(15.5, 0.0, -98.5), Vector3(0.41, 0, -1.55)],       # a container
	[Vector3(44.8, 13.0, -69.6), Vector3(-0.47, 0, 1.74)],      # a generator
]

## crates.gd: the places of all crates, before they are built
static func tidy(spots: Array) -> void:
	if not ON: return
	var n := 0
	for m in MOVE:
		var was := n
		for i in spots.size():
			if (spots[i] as Vector3).distance_to(m[0]) < 0.3: spots[i] += m[1]; n += 1; break
		if LOG and n == was: print("[g907] no crate at ", m[0], "")
	if LOG: print("[g907] %d of %d crates step aside" % [n, MOVE.size()])

static func check(crates: Array) -> void:
	if not LOG or not ON: return
	await Game.get_tree().create_timer(14.0).timeout
	for m in MOVE:
		for c in crates:
			if not is_instance_valid(c) or c.global_position.distance_to(m[0] + m[1]) > 0.1: continue
			var ss: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
			var y := []; var h: float = c.size * 0.5
			for o in [Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(h, 0, -h), Vector3(-h, 0, -h)]:
				var p: Vector3 = c.global_transform * o
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0); q.exclude = [c.get_rid()]
				var r := ss.intersect_ray(q); y.append(snappedf(r.position.y - c.global_position.y, 0.01) if r else -99.0)
			var sh := BoxShape3D.new(); sh.size = Vector3(c.size, c.size - 0.2, c.size)
			var s := PhysicsShapeQueryParameters3D.new(); s.shape = sh; s.exclude = [c.get_rid()]
			s.transform = Transform3D(c.global_basis, c.global_position + Vector3.UP * (h + 0.05))
			var into := ss.intersect_shape(s, 4).map(func(x: Dictionary) -> String: return str(x.collider.get_parent().name) + "/" + str(x.collider.name))
			print("[g907] %s big=%s at %s floor %s solid %s" % [c.name, c.big, c.global_position.snappedf(0.1), y, into])
