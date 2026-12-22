extends RefCounted
## lens573 (`--no-lens573` = off; PC / web, like the systems it hangs on): no loose ends when the camera takes a prop away.
## cam146 and cam92 hide the dressing on a block with it, picked piece by piece by where each piece's box lies (look272, cam497).
## A thing built from several pieces beside the block went half: the docks planter lost its trough and leaves and kept two flowers
## in the air. So whatever small stands on a piece that goes, goes too, and what stands on that (3 steps are enough: trough, leaves, flower).
const TOUCH := 0.03       # m
const SMALL := 0.9        # m, longest side of what is taken along: never a wall, a roof or a long pipe
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lens573")

static func key(it: Array) -> String: return "%d:%d" % [(it[0] as Object).get_instance_id(), it[1]]

## items: cam497 / look272 entries [multimesh node, i, xf, box] about to be hidden; idx: every such entry by cell. Adds to items.
static func whole(items: Array, idx: Dictionary, cell: float) -> Array:
	if not ON or items.is_empty(): return items
	var have := {}
	for it in items: have[key(it)] = true
	var from := 0
	for step in 3:
		var to := items.size()
		for n in range(from, to):
			var a: AABB = items[n][3]
			if a.get_longest_axis_size() > 3.0 or minf(a.size.x, a.size.z) < 0.02: continue      # (a flat stain on a wall carries nothing)
			var g := a.grow(TOUCH)
			for x in range(floori((g.position.x - SMALL) / cell), floori((g.end.x + SMALL) / cell) + 1):
				for z in range(floori((g.position.z - SMALL) / cell), floori((g.end.z + SMALL) / cell) + 1):
					for it in idx.get(Vector2i(x, z), []):
						var b: AABB = it[3]
						if b.get_longest_axis_size() > SMALL or b.position.y < a.position.y + 0.05 or not g.intersects(b): continue
						if not g.has_point(Vector3(b.get_center().x, g.get_center().y, b.get_center().z)): continue      # beside it, not on it
						var k := key(it)
						if have.has(k) or not is_instance_valid(it[0]): continue
						have[k] = true; items.append(it)
		from = to
		if items.size() == to: break
	return items
