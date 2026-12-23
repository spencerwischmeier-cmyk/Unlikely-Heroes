extends RefCounted
## f853: a jump pressed at any moment of a ledge pull, right up to his landing on top, is kept for that landing. `--no-f853`
## = off (s709 as it was), PC only.
## On the level's real ledges s709 still dropped presses: its 0.30 s after the pull is too short where the pull goes over a
## kerb, every press in the last 0.12 s before the landing came to nothing (his jumps are spent), and one just after the
## pull, still beside the face he climbs, was a wall kick off a ledge he already had. Nothing is added to the climb: he
## only jumps once he stands on top. A press before the catch kicks as ever, and so does one once he has dropped back
## under the lip.
## f940 (2026-12-23, `--no-f940` = off): the lip of a lift moves with it. Pulled onto one on its way down he comes down after it for up to
## 0.9 s, and all that time he was under the height it had been caught at: every press was lost.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f853") and preload("res://scripts/device.gd").tier() == "pc"
const LONGEST := 0.65        # s from the catch to standing on top (0.40-0.56 measured)

static var MOVES: bool = not OS.get_cmdline_user_args().has("--no-f940")
const LONGEST_DOWN := 1.0    # s, the same after a deck that sinks away under him (0.68 measured at 4.2 m/s)

static var _at := -9999      # physics tick of the last catch
static var _lip := 0.0       # and the height of its lip
static var _deck := 0        # f940: the body it is part of, if that moves,
static var _deck_y := 0.0    # and that one's height then
static var _kept := -9       # last physics tick that kept a press

## player.gd _ledge_assist: he has caught a lip at height y
static func caught(y: float, on: Object) -> void:
	_at = Engine.get_physics_frames(); _lip = y
	_deck = on.get_instance_id() if MOVES and on is AnimatableBody3D else 0
	if _deck != 0: _deck_y = (on as Node3D).global_position.y

## f940: how far the deck has come up since the catch (0 on a still ledge)
static func _moved() -> float:
	var b := instance_from_id(_deck) as Node3D if _deck != 0 else null
	return b.global_position.y - _deck_y if b and b.is_inside_tree() else 0.0

## is he still on his way up over the lip he caught?
static func climbing(p: CharacterBody3D) -> bool:
	if not p.ledge_used: return false
	var up := _moved()
	if (Engine.get_physics_frames() - _at) > (LONGEST_DOWN if up < -0.1 else LONGEST) * Engine.physics_ticks_per_second: return false
	return p.velocity.y > 0.0 or p.global_position.y > _lip + up - 0.05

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
