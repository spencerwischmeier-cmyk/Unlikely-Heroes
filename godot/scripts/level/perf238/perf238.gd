extends RefCounted
## perf238: CPU cost of the 2026-12-10/11 living-world layers (perf193's per-node profiler at Dock Plaza, Market Terrace, Gardens,
## the Mast and the Crane Yard, calm and in a fight). Everything new costs under 0.1 ms a frame except the camera director
## (cam187 with cam220's later-fight units and canopy227): 0.4-2.6 ms, about 330 triangle-mesh ray tests a frame in the mast fight.
## The cut, with exactly the same answers (no visible change):
##  - BOX   before a ray is tested against a unit's triangles it is tested against the unit's box (grown 2 cm); a ray that misses
##          the box cannot hit anything inside it.
##  - NEAR  perf193 re-lists the units near the lens 4 times a second, working out every unit's box (~1,000 units at the yard,
##          0.15-0.35 ms a frame). A coarse list (cached boxes within COARSE m of the lens) is kept, re-made twice a second, and only
##          that goes to the re-list. A unit would have to move 20+ m in half a second to be missed; nothing in the level does.
## Result (10 runs, ms a frame): cam187 0.44-2.32 -> 0.15-0.96; mast fight 2.32 -> 0.96, yard calm 0.90 -> 0.59. `--no-perf238` turns it off.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf238")

## cam187: can the segment lens -> lens + d * reach touch the unit's box at all?
static func seg(bx: AABB, lens: Vector3, d: Vector3, reach: float) -> bool:
	return bx.grow(0.02).intersects_segment(lens, lens + d * reach) != null

const COARSE := 24.0
const COARSE_EVERY := 500
static var _co: Array = []
static var _co_t := -100000
static var _co_at := Vector3.INF
static var _co_src: Array = []
static var _co_n := -1

## cam187: the units that can possibly be near the lens (the same Array object every call, so perf193's own cache keeps working)
static func coarse(units: Array, lens: Vector3) -> Array:
	var now := Time.get_ticks_msec()
	if now - _co_t > COARSE_EVERY or lens.distance_to(_co_at) > 6.0 or not is_same(_co_src, units) or units.size() != _co_n:
		_co_t = now; _co_at = lens; _co_src = units; _co_n = units.size()
		_co.clear()
		for u in units:
			var bx = u.get("_p193bx", u.get("box"))
			if not (bx is AABB) or (bx as AABB).size == Vector3.ZERO or (bx as AABB).grow(COARSE).has_point(lens): _co.append(u)
	return _co
