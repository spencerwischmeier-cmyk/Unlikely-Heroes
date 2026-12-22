extends RefCounted
## pad499 (2026-12-22): aim assist and the pad camera after pad498's "what is in hand" rule. `--no-pad499` = off, PC only.
## Strengths, cones and ranges are untouched; this is only about when they are on.
##   - aim(): aim assist is on with the pad in hand AND the mouse at rest, no button held. After a pad was nudged the prompts may keep
##     showing it for up to 0.4 s; a player aiming with the mouse in that time got the stick's pull.
##   - A small, slow mouse aim counts as mouse use: it is the travel over a moment that counts, not one big move.
##   - What is held keeps the hand: a nudged mouse doesn't take it from a pad whose stick, trigger or button is held,
##     and a nudged stick doesn't take it from a held key or mouse button. A press still takes over at once.
##   - A stick pushed just after the mouse moved and then held still takes over once the mouse rests (it was lost).
const Device := preload("res://scripts/device.gd")
const Pad := preload("res://scripts/pad.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad499") and Device.tier() == "pc"

const REST := 250       # ms without mouse travel before the pad's aim help is on
const TRAVEL := 6.0     # counts of mouse travel within REST that count (a wobble of the desk is 1 or 2)
const HELD := 0.5       # a stick / trigger past this is held (well past a worn stick's rest)
static var _mouse_t := -100000
static var _trav := 0.0
static var _trav_t := -100000
static var _keys := {}          # physical key (int) -> true while down

## a mouse move that counts as using the mouse
static func mouse(e: InputEvent) -> bool:
	if not (e is InputEventMouseMotion): return false
	var t := Time.get_ticks_msec()
	if t - _trav_t >= REST: _trav = 0.0; _trav_t = t
	var m := (e as InputEventMouseMotion).screen_relative        # (mouse counts: `relative` shrinks as the window grows)
	_trav += m.length() if m != Vector2.ZERO else (e as InputEventMouseMotion).relative.length()
	if _trav <= TRAVEL and t - _mouse_t >= REST: return false
	_mouse_t = t
	return true

static func key(e: InputEventKey) -> void:
	if e.pressed: _keys[int(e.physical_keycode)] = true
	else: _keys.erase(int(e.physical_keycode))

## is something held down on it (0 keyboard and mouse, 1 pad)?
static func held(d: int) -> bool:
	if preload("res://scripts/level/pad500/pad500.gd").latched() and Pad.using == (d == 1): return true     # pad500: FIRE / AIM on TOGGLE
	if d == 0:
		if Input.get_mouse_button_mask() & 7: return true
		for k in _keys.keys():
			if Input.is_physical_key_pressed(k): return true
			_keys.erase(k)
		return false
	if stick(): return true
	for b in JOY_BUTTON_MISC1: if Input.is_joy_button_pressed(maxi(Pad.last_device, 0), b): return true
	return false

static func stick() -> bool:
	for a in 6: if absf(Input.get_joy_axis(maxi(Pad.last_device, 0), a)) > HELD: return true
	return false

## the pad's aim help is on (camera_rig.gd)
static func aim(p) -> bool:
	return p.using_pad and not (ON and (Time.get_ticks_msec() - _mouse_t < REST or Input.get_mouse_button_mask() & 7))
