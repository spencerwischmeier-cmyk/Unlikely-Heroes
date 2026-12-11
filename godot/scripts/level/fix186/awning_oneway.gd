extends Node
## fix186 (`--no-fix186` leaves it out): the market stall awnings (terrace/tkit.gd stall(), the roof slab plaza178 made solid) become
## one-way platforms for the player. Landing on the awning from above works as before; but the slab no longer bumps Vesk's head when he
## presses against the counter, and no longer leaves a dead spot on the counter top (the slab sat 0.1 m over his head there, so he could not
## jump at all). While Vesk's feet are below the slab's top face the slab's collision layer is switched off; the moment his feet are on or
## above the top it is back on. Only slabs within 10 m of Vesk are looked at (a handful of box maths per physics frame).
## Slabs are found by the group "awning_slab178", which tkit.gd puts them in.
const GROUP := "awning_slab178"
const HALF := Vector3(1.5, 0.05, 1.25)     # the slab's half extents (3.0 x 0.1 x 2.5)
const REACH := 10.0
const SLACK := 0.04                        # how far the feet may sink below the top face and still count as "on it"
const PAD := 0.5                           # the capsule is 0.38 wide: look a little past the slab's footprint
var _slabs: Array = []
var _f := 0
var log_on := OS.get_cmdline_user_args().has("--fix186-log")

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f == 90 or _f == 600 or _f == 2400: _slabs = get_tree().get_nodes_in_group(GROUP)
	var pl = Game.player
	if _slabs.is_empty() or pl == null or not is_instance_valid(pl): return
	var feet: Vector3 = pl.global_position
	for b in _slabs:
		if not is_instance_valid(b): continue
		var sb := b as StaticBody3D
		var gp: Vector3 = sb.global_position
		var d := Vector2(gp.x - feet.x, gp.z - feet.z)
		if absf(gp.y - feet.y) > 6.0 or d.length() > REACH:
			if sb.collision_layer == 0: sb.collision_layer = 1
			continue
		var l: Vector3 = sb.global_transform.affine_inverse() * feet
		var under: bool = absf(l.x) < HALF.x + PAD and absf(l.z) < HALF.z + PAD and l.y < HALF.y - SLACK
		var want := 0 if under else 1
		if sb.collision_layer != want:
			sb.collision_layer = want
			if log_on: print("[fix186] awning slab ", sb.get_path(), " collision ", "OFF (Vesk below it)" if under else "ON")
