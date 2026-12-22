extends RefCounted
## i676 (2026-12-22): the swing, curb and pause changes of 12-22 on a pad. `--no-i676` = off, PC only. Probe: `--i676-probe` (i676_probe.gd).
##   - TRIGGERS  JUMP or HOOK moved to L2 / R2: a trigger sends an event for every bit of travel, and input292's latch read each one
##               past half way as a new press. One pull was a jump AND the double jump; a held trigger pressed HOOK again and again.
##               Now only the event that puts the action down counts (pressed()). jump333's hold clock follows the same rule.
##   - WORDS     the NO HOOK IN REACH card used the keycap's letter: with HOOK on Square a PS5 player read "press X", on the d-pad
##               "DPAD_UP". Now the button's name, as on every other card (hud draws its picture).
##   - TOO HIGH  s661 stopped offering a hook more than 12.5 m up. A press under one said "face a glowing hook ring above you", which
##               he was doing. Now the card says it is too high.
const Pad := preload("res://scripts/pad.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i676") and preload("res://scripts/device.gd").tier() == "pc"

## input292._input: does this event press `a`? (the engine has already taken the event in, so "just pressed" is this very frame)
static func pressed(e: InputEvent, a: String) -> bool:
	return Input.is_action_just_pressed(a) if ON and e is InputEventJoypadMotion else e.is_pressed()

## jump333._input: 1 = pressed, -1 = let go, 0 = the trigger only moved
static func edge(e: InputEvent, a: String) -> int:
	if not (ON and e is InputEventJoypadMotion): return 1 if e.is_pressed() else -1
	return 1 if Input.is_action_just_pressed(a) else (0 if Input.is_action_pressed(a) else -1)

## prompt291.miss_key on a pad
static func hook_word() -> String:
	return Pad.text("hook") if ON else Pad.btn("hook")

const HIGH_FLAT := 9.0    # m beside him: nearer than this the ring is "above" him
## trav153_hook.miss: [title, text with %s for the button] when the ring over him is one s661 calls too high, else []
static func too_high(p: Node3D, level, reach: float) -> Array:
	if not ON or level == null: return []
	for h in level.hooks:
		if not is_instance_valid(h): continue
		var d: Vector3 = (h as Node3D).global_position - p.global_position
		if d.length() <= reach and Vector2(d.x, d.z).length() < HIGH_FLAT and preload("res://scripts/level/s661/s661.gd").too_low(d.y):
			return ["HOOK TOO HIGH", "This hook ring is too far above you. Climb closer to it, then press %s."]
	return []
