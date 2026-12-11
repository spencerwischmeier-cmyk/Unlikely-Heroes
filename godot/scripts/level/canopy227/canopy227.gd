extends RefCounted
## canopy227 (beta pass 41, item 4): the camera under the plaza's cloth canopies. Off with `--no-canopy227`.
## Late in the Dock Plaza fight Vesk backs under the Rusty Kettle's teal-and-cream awning (or a stall roof) while aiming up at flyers:
## the café wall right behind him crushes the boom, the lens drops to cam220's 0.9 m floor, and the picture is the cloth's underside
## (one frame washed white by the sunlit slats) or his jet pack from a hand away.
## cam187 already has a rule for overhead cloth (a canopy unit hit by 3 of the upper-picture rays goes), but its rays only reach as far
## as Vesk (dv - 0.3 m): with the boom crushed to 0.3-1 m that is half a metre, and cloth 0.9 m overhead is never "nearer than Vesk".
## Two small changes, both only while the lens is UNDER a cloth unit (its box over the lens in plan, its underside 0-2.4 m above it):
##  - REACH  cam187 casts that unit's rays to its full REACH (4.6 m), so the canopy rule fires and the cloth is hidden for the moment
##           (same lens_hide layers, same 10-unit cap and 0.6 s hold).
##  - NEAR   fix142 hides Vesk once the lens is within NEAR_HIDE (1.2 m, was 0.85) of his body line, back past NEAR_SHOW (1.4 m):
##           backed against a wall under cloth there is no room to pull out, so the pack goes rather than filling the screen.
## Cost: one AABB test per nearby cloth unit per frame, and one cached lookup for fix142. No nodes, lights or materials.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-canopy227")
const UNDER_UP := 2.4            # m, how far above the lens the cloth's underside may be
const UNDER_PAD := 0.6           # m, plan margin round the unit's box
const NEAR_HIDE := 1.2
const NEAR_SHOW := 1.4

static var _under_t := -1
static var _under := false

## a cloth canopy unit of cam187 (not a block, not a thin post, not a multimesh post) over the lens
static func over(u: Dictionary, lens: Vector3) -> bool:
	if u.has("blk") or u.has("thin") or u.has("mm"): return false
	var bx: AABB = u.box
	if bx.size == Vector3.ZERO: return false
	var up := bx.position.y - lens.y
	if up < -0.3 or up > UNDER_UP: return false
	return lens.x > bx.position.x - UNDER_PAD and lens.x < bx.end.x + UNDER_PAD and lens.z > bx.position.z - UNDER_PAD and lens.z < bx.end.z + UNDER_PAD

## cam187: how far this unit's rays reach
static func reach(u: Dictionary, lens: Vector3, base: float, full: float) -> float:
	if over(u, lens):
		_under = true; _under_t = Engine.get_process_frames()
		return full
	return base

## fix142: is the lens under cloth just now (a cam187 unit over it in the last few frames)?
static func under() -> bool:
	return _under and Engine.get_process_frames() - _under_t < 4

static func hide_r(base: float) -> float:
	return NEAR_HIDE if ON and under() else base

static func show_r(base: float) -> float:
	return NEAR_SHOW if ON and under() else base
