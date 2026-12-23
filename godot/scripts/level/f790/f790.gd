extends RefCounted
## f790: difficulty changed mid-fight. `--no-f790` = off.
## combat.apply_difficulty() gives Vesk the extra cells of a bigger hull and trims only what no longer fits a smaller one.
## So going to SPICY and back gave a hurt Vesk two cells each time, and a few rounds in the settings menu filled his hull.
## Now each way back undoes the way there: a smaller hull first takes the cells the bigger one gave, and a bigger one doesn't
## pay for cells that cost nothing when the hull shrank. RELAXED still adds its extra cells once. A full repair, a hull plate
## or a respawn starts the count anew (settled()).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f790")

## the hull `c` has once its size goes from `old` to `want` (hull above 0)
static func hull(c: Node, old: int, want: int) -> int:
	var h: int = c.hull
	if want > old:
		var free := mini(c.hull_owed, want - old)       # cells the last shrink didn't cost him
		c.hull_owed -= free
		c.hull_given += want - old - free
		h += want - old - free
		if h >= want: settled(c)
		return mini(h, want)
	var n := clampi(h - mini(c.hull_given, old - want), 1, want)
	c.hull_given = maxi(0, c.hull_given - (old - want))
	c.hull_owed += maxi(0, (old - want) - (h - n))
	return n

static func settled(c: Node) -> void:
	c.hull_given = 0; c.hull_owed = 0
