extends RefCounted
## o1054 (`--no-o1054` = off): l882 looks once for townsfolk's lookout spots inside a loose prop, every spot against every prop,
## in one go: about 100 ms on the cloud box, 24 to 27 s after nearly every start of a level, often in a fight or just after a
## knockout. Here each prop is first put down in the squares of floor it reaches, and a spot only asks the props in its own square.
## Same spots, same answers, in the same frame. `--o1054-check` runs the old search beside it and prints both.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1054") and not OS.has_feature("mobile") and not OS.has_feature("web")
static var CHECK: bool = OS.get_cmdline_user_args().has("--o1054-check")
const CELL := 4.0
const REACH := 0.5             # l882's own margin round a prop

static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))

## the props l882 asks about, by the squares they reach
static func table(things: Array) -> Dictionary:
	var g := {}
	for e: Dictionary in things:
		if e.has("line") or not e.w[1] in ["props", "sacks", "light"]: continue
		var r: float = float(e.rad) + REACH; var at: Vector3 = e.at
		var a := _key(at.x - r, at.z - r); var b := _key(at.x + r, at.z + r)
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1): (g.get_or_add(Vector2i(x, z), []) as Array).append(e)
	return g

static func near(g: Dictionary, p: Vector3) -> Array:
	return g.get(_key(p.x, p.z), [])
