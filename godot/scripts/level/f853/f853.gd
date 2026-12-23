extends RefCounted
## f853: a jump pressed at any moment of a ledge pull, right up to his landing on top, is kept for that landing. `--no-f853`
## = off (s709 as it was), PC only.
## On the level's real ledges s709 still dropped presses: its 0.30 s after the pull is too short where the pull goes over a
## kerb, every press in the last 0.12 s before the landing came to nothing (his jumps are spent), and one just after the
## pull, still beside the face he climbs, was a wall kick off a ledge he already had. Nothing is added to the climb: he
## only jumps once he stands on top. A press before the catch kicks as ever, and so does one once he has dropped back
## under the lip.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f853") and preload("res://scripts/device.gd").tier() == "pc"
const LONGEST := 0.65        # s from the catch to standing on top (0.40-0.56 measured)

static var _at := -9999      # physics tick of the last catch
static var _lip := 0.0       # and the height of its lip
static var _kept := -9       # last physics tick that kept a press

## player.gd _ledge_assist: he has caught a lip at height y
static func caught(y: float) -> void:
	_at = Engine.get_physics_frames(); _lip = y

## is he still on his way up over the lip he caught?
static func climbing(p: CharacterBody3D) -> bool:
	if not p.ledge_used or (Engine.get_physics_frames() - _at) > LONGEST * Engine.physics_ticks_per_second: return false
	return p.velocity.y > 0.0 or p.global_position.y > _lip - 0.05

## s709.keep, out of jumps with a press waiting: true = keep it for the landing
static func keep(p: CharacterBody3D) -> bool:
	if not climbing(p): return false
	_kept = Engine.get_physics_frames()
	p.jump_buf = maxf(p.jump_buf, 2.5 / Engine.physics_ticks_per_second)
	return true

## player.gd, the glide: with a press kept for the top close below, holding the button doesn't open the glide, which would
## only put the landing off
static func no_glide(p: CharacterBody3D) -> bool:
	return Engine.get_physics_frames() - _kept <= 1 and p._air_height() < 1.2
