extends RefCounted
## g960 (2026-12-23, PC only, `--no-g960` = off): look64's wall fittings on the docks and the plaza (vents, fuse boxes, lamps, shutters,
## window boxes, drain pipes) hang on a wall. look64 tests a wall at one point, upward; the sides were never asked for, so a fitting
## could stick out past a corner or hang in the air over a stack of trunks. Each now has the wall behind its own corners: if not, it
## slides along the wall by up to REACH, else it is left out. Same random draws, so every other piece stays where it was.
const L272 := preload("res://scripts/level/look272/look272.gd")
const REACH := 0.6
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g960")
static var LOG: bool = OS.get_cmdline_user_args().has("--g960-log")
static var at := {}            # kind -> [where it really hangs], for g935's notice boards

## `T`: the wall spot look64 found (z = out of the wall); `pts`: places on the wall that must be behind the fitting (x along, y up).
## Gives the spot moved along the wall. Nothing there: look272's `drop` is set, so that the fitting's pieces are not added.
static func hold(kind: String, T: Transform3D, pts: Array, space: PhysicsDirectSpaceState3D) -> Transform3D:
	if not ON or L272.drop: return T
	for i in int(REACH / 0.1) * 2 + 1:
		var d := (i + 1) / 2 * 0.1 * (1.0 if i % 2 else -1.0)
		if not pts.all(func(p: Vector2) -> bool: return _wall(T, p.x + d, p.y, space)): continue
		if LOG: print("[g960] ", kind, " ", T.origin.snappedf(0.01), " n ", T.basis.z.snappedf(0.1), " held" if i == 0 else " moved %.1f" % d)
		var t := T.translated_local(Vector3(d, 0, 0))
		if not at.has(kind): at[kind] = []
		at[kind].append(t.origin)
		return t
	L272.drop = true
	if LOG: print("[g960] ", kind, " ", T.origin.snappedf(0.01), " n ", T.basis.z.snappedf(0.1), " out, held at ", pts.map(func(p: Vector2) -> int: return int(_wall(T, p.x, p.y, space))))
	return T

## the height `y` for a fitting that would stand up over its wall (a container is 2.4 m): the highest from `y` down to `low` whose
## points `pts` (y -> places, as for hold) have the wall behind them, else `y`
static func lower(T: Transform3D, y: float, low: float, pts: Callable, space: PhysicsDirectSpaceState3D) -> float:
	if not ON or L272.drop: return y
	var q := y
	while q >= low - 0.001:
		if (pts.call(q) as Array).all(func(p: Vector2) -> bool: return _wall(T, p.x, p.y, space)): return q
		q -= 0.1
	return y

## `col` is a block round something one sees through (g960_open), no wall to hang things on
static func open(col: Object) -> bool:
	return ON and col is Node and ((col as Node).has_meta("g960_open") or (col as Node).get_parent() != null and (col as Node).get_parent().has_meta("g960_open"))

## something stands in front of the wall there: as good as wall
static func _wall(T: Transform3D, x: float, y: float, space: PhysicsDirectSpaceState3D) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(T * Vector3(x, y, 0.3), T * Vector3(x, y, -0.12), 1)).is_empty()
