extends RefCounted
## f969: three loot crates that stood in things and could not simply step aside (g907 left them). The one at the end of
##       the gardens' west lane was half inside the hedge: it stands against the hedge now, one step east, out of the way
##       of the drop to the secret ledge. The two on the stalled tram's roof had its vents and its pantograph in them:
##       each stands square in a clear bay of the same roof, clear of where a jump from the mail sacks lands.
##       Same number, order, size and pay; crates.gd calls place() on every crate as it is put down.
## Off: --no-f969.

static var ON := not ("--no-f969" in OS.get_cmdline_user_args())
const NEAR := 0.3
## [where the level puts it (world), where it stands, yaw]
const MOVE := [
	[Vector3(-68.0, 8.8, 3.0), Vector3(-66.9, 8.82, 2.5), 0.0],
	[Vector3(8.7, 3.0, 100.2), Vector3(8.7, 3.13, 100.95), 0.0],
	[Vector3(9.3, 3.0, 103.4), Vector3(9.1, 3.13, 103.07), 0.0],
]

static func place(c: Node3D) -> void:
	if not ON or c == null: return
	for m in MOVE:
		if c.global_position.distance_to(m[0]) < NEAR:
			c.global_position = m[1]; c.rotation.y = m[2]
			return
