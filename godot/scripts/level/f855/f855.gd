extends RefCounted
## f855 (`--no-f855`, PC only): Dodger off the line to the Crane Bot before its attack starts, not once it has.
## dodge464 counts the crane as a threat only while a wind-up runs, and dodger497's quick sidestep knows only the "bots" group, which
## the crane isn't in. So he flew his spot in front of it, and spent the first moments of the wind-up getting out of the way
## (f855_log: up to a third of the crane hidden for a few frames). Now it counts all through the fight, as hornets already do.
## His spot only: the crane, its timing and his voice, ratings and eye are untouched.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-f855")
static var PC := not Device.phone()

## [world point, radius] of the crane's cab, its tracks and the magnet it slams with (not the thin jib); empty when there is no live crane
static func parts(tree: SceneTree) -> Array:
	if not ON or not PC: return []
	var b := tree.get_first_node_in_group("boss") as Node3D
	if b == null or b.get("dead") == true or String(b.get("state")) in ["off", "intro"]: return []
	var out: Array = [[b.call("center"), 1.6], [b.global_position + Vector3(0, 0.9, 0), 1.5]]
	var m := b.get("magnet") as Node3D
	if m != null: out.append([m.global_position, 1.2])
	return out
