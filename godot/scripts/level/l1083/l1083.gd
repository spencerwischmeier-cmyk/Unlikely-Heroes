extends RefCounted
## l1083 (2026-12-23, `--no-l1083` = off, PC only): people on benches really sit on them.
##   HELD    crowd256 keeps walkers' feet on the floor by setting their model's height every frame. It did that to people on a bench
##           too, after sitlean373 had put them on the seat: in Vesk's view they sat 10-53 cm too low, through the boards.
##   EDGE    sitlean373 took the bench's front edge 11 cm too far back, so shins ran through the front board; and where legs are
##           short (frog, mole) or thin (bird) the lowest part of the lap or the feet lay on the board and the seat of the pants
##           hung up to 19 cm over it. Now each person sits as far forward as it takes to get their weight on the seat and their shins
##           over its edge, no further.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1083") and not Device.phone()
const FRONT := 0.25          # the kit bench's front edge (model space)
## each body in each seated clip, measured from its own skinned mesh over the whole clip (manager/l1083/tools/tab.gd), at scale 1:
## x = the seat of the pants over the body's origin, y = how far in front of the origin the shins begin
const FIT := {
	goat = {sit = Vector2(0.36, 0.19), sit_arms = Vector2(0.376, 0.17)},
	bird = {sit = Vector2(0.384, 0.13), sit_arms = Vector2(0.424, 0.13)},
	frog = {sit = Vector2(0.137, 0.08), sit_arms = Vector2(0.14, 0.07)},
	mole = {sit = Vector2(0.047, 0.11), sit_arms = Vector2(0.052, 0.10)} }

## crowd256: is their height somebody else's just now? (sitting down, seated or getting up)
static func held(p: Dictionary) -> bool:
	return ON and p.has("sl") and p.sl.mode == "sit" and p.sl.ph != "turn"

## sitlean373.arrive, instead of solve_seat: x = the body's origin over the stand spot's floor, y = back toward the bench from there.
## `was` = solve_seat's own answer, kept for the backrest and for anybody without a line above; `bk` = the bench's scale
static func seat(was: Vector2, species: String, clip: String, k: float, sl: Dictionary, back_z: float, bk: float) -> Vector2:
	var f: Vector2 = (FIT.get(species.trim_prefix("cit_"), {}) as Dictionary).get(clip.trim_prefix("sl/"), Vector2.ZERO)
	if not ON or f == Vector2.ZERO: return was
	var zb := maxf((FRONT - back_z) * bk - k * f.y, float(sl.back_d) - was.y)      # the shins just over the edge, and never into the backrest
	return Vector2(float(sl.seat_h) - k * f.x, float(sl.back_d) - zb)
