extends RefCounted
## pad500 (2026-12-22): the newest layers on a PS5 pad. `--no-pad500` = off, PC only. Probe: `--pad500-probe` (pad500_probe.gd).
##   - RUMBLE   City Runs and side jobs were silent in the hands: a light tick on 3-2-1 and at each ring, a kick on GO, a firm
##              one at the finish (firmer for a best time or gold), one dull knock when a run fails or is called off.
##   - WORDS    a Ping card names the button the way the other cards do. It used the keycap's letter: with PING moved to Cross
##              a PlayStation player read "A: Dodger Ping shows the way", and on the d-pad "DPAD_UP". The free-roam card is
##              worded again after a swap or rebind (pad498), and the GLIDE card fits JUMP on TOGGLE (a11y495) in the level too.
##   - TOGGLE   FIRE or AIM latched by a press counts as held (pad499): a bumped mouse doesn't take the prompts and aim
##              help from a pad that is firing.
const Device := preload("res://scripts/device.gd")
const Pad := preload("res://scripts/pad.gd")
const Hold := preload("res://scripts/level/a11y495/a11y495_hold.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad500") and Device.tier() == "pc"

## [weak motor, strong motor, seconds]. Under 0.4 counts as small to rumble424: spaced out, and dropped under anything bigger.
const FEEL := { beep = [0.2, 0.0, 0.05], go = [0.45, 0.25, 0.14], ring = [0.32, 0.0, 0.07], done = [0.45, 0.35, 0.22],
	best = [0.55, 0.6, 0.34], fail = [0.1, 0.45, 0.18] }

static func feel(kind: String) -> void:
	if not ON: return
	var f: Array = FEEL[kind]
	Pad.rumble(f[0], f[1], f[2])

## dodger_ping.gd: the PING button in a sentence (`key` = the keycap's own label)
static func ping_word(key: String, on_pad: bool) -> String:
	return Pad.text("dodger_ping") if ON and on_pad else key

## hints215.gd: the GLIDE card
static func glide(btn: String, old: String) -> String:
	return Hold.glide_words(btn) if ON else old

## pad499.held(): FIRE or AIM is latched on TOGGLE (the wheel and a jump end by themselves)
static func latched() -> bool:
	if not ON: return false
	for a in ["fire", "aim"]:
		if Hold.mode.get(a, false) and Input.is_action_pressed(a): return true
	return false
