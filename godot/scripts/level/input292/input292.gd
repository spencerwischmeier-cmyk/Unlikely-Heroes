extends Node
## input292: jump / dash / swing presses are kept, not dropped (`--no-input292` = everything as before).
##
## Found with input292_probe.gd (`--input292-probe`, scripted presses at awkward moments at 60 / 144 / 240 fps):
##   LATCH    player.gd read Input.is_action_just_pressed() once per physics tick. A press that came and went between two
##            ticks (a tap during a hit-stop freeze, which runs about one tick in fifteen; or a quick tap on a stalled
##            frame) was never seen. Now this node latches every press event the moment it arrives (_input, any frame
##            rate) and the physics tick takes it up to WINDOW of real time later, once.
##   LANDING  a jump pressed in the last ~0.12 s of a fall burnt the double jump a hand above the floor (a small, wasted
##            boost) instead of being kept for the landing. Now it waits for the floor and the ground jump fires on touchdown.
##   DASH     a dash pressed while swinging, vaulting or grinding was dropped (it was only read further down the tick);
##            now it is read first and kept for the usual 0.15 s.
##   RESPAWN  after a KO the first jump was a mid-air boost (grounded was still false from the fall); now it is a ground jump.
## Jump height, coyote time (0.15 s) and buffer (0.14 s) are unchanged: they already ran on physics time (frame-rate free).
static var off: bool = OS.get_cmdline_user_args().has("--no-input292")
const WINDOW := 250000          # us of real time a press waits for a physics tick
const ACTS := ["jump", "dash", "hook", "melee"]
static var _stamp := {}         # action -> usec of the latest unused press event

func _input(e: InputEvent) -> void:
	if off or (not e.is_pressed() and not e is InputEventJoypadMotion) or e.is_echo() or e.device == preload("res://scripts/level/a11y495/a11y495_hold.gd").DEV: return   # a11y495: its latch is not a press
	for a in ACTS:
		if e.is_action(a) and preload("res://scripts/level/i676/i676.gd").pressed(e, a): _stamp[a] = Time.get_ticks_usec()

## true once per press: the engine's just-pressed, or a press latched since the last tick
static func pressed(a: String) -> bool:
	var j := Input.is_action_just_pressed(a)
	if off: return j
	var s: int = _stamp.get(a, 0)
	_stamp[a] = 0
	return j or (s != 0 and Time.get_ticks_usec() - s <= WINDOW)

## in the last stretch of a fall: a jump now is kept for the landing instead of spending the double jump
static func land_soon(p: CharacterBody3D) -> bool:
	if off or p.velocity.y > -1.0: return false
	return p._air_height() < -p.velocity.y * 0.13 + 0.1
