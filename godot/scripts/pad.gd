extends RefCounted
## Gamepad layer (2026-12-08, "Add full PS5 controller support"): the controller layout, its rebinding, and the
## button names and glyphs that prompts show. Static helpers only (kept out of scripts/systems/, which main.gd
## auto-instances); systems/pad_watch.gd is the node that tracks the pad in hand, rumbles and applies the layout.
##
## Default layout, the usual third-person action-platformer shooter convention (button roles only):
##   Cross   jump (hold: jet / glide)           Square  wrench (in the air: slam)
##   Circle  dash (hold while running: slide)   Triangle  tap: last weapon, hold: weapon wheel
##   R2      fire                               L2      aim (strafe, over-the-shoulder camera, aim assist)
##   L1      grapple / use (Gizmart, levers)    R1      Dodger Ping
##   D-pad   weapons 1-4 (up, right, down, left) R3     camera behind the hero
##   Options / touchpad  pause                  left stick move, right stick camera
## Every row but move / pause can be rebound in Settings > Controls (PAD column). Glyphs: PlayStation shapes when a
## Sony pad is in hand (or forced in settings), Xbox letters otherwise. Face buttons travel as the positional
## tokens "A" "B" "X" "Y" (SDL: Cross = A, Circle = B, Square = X, Triangle = Y); HD.keycap draws them as shapes.
## `--old-pad` keeps the earlier layout (Triangle grapple, L1 wheel, D-pad cycling); `--pad-style=ps|xbox` forces glyphs.

const DEFAULT := {
	jump = "b:0", dash = "b:1", melee = "b:2", weapon_wheel = "b:3",
	hook = "b:9", dodger_ping = "b:10", fire = "a:5", aim = "a:4",
	weapon_1 = "b:11", weapon_2 = "b:14", weapon_3 = "b:12", weapon_4 = "b:13",
	weapon_next = "", weapon_prev = "", cam_center = "b:8",
}
const OLD := {
	jump = "b:0", dash = "b:1", melee = "b:2", weapon_wheel = "b:9",
	hook = "b:3", dodger_ping = "b:10", fire = "a:5", aim = "a:4",
	weapon_1 = "", weapon_2 = "", weapon_3 = "", weapon_4 = "",
	weapon_next = "b:14", weapon_prev = "b:13", cam_center = "b:8",
}
## actions each row drives (rows not in pc_settings.BINDS)
const EXTRA_ROWS := { aim = ["aim"], cam_center = ["cam_center"] }
## buttons that always pause and can't be bound to anything else
const RESERVED := [JOY_BUTTON_START, JOY_BUTTON_TOUCHPAD, JOY_BUTTON_GUIDE]

static var pads := {}            # row -> code, only rows the player changed
static var style := 0            # settings "pad_icons": 0 auto, 1 PlayStation, 2 Xbox
static var vibration := true
static var last_device := -1     # the pad that sent the last input
static var using := false        # the last input came from a pad

static func old() -> bool:
	return OS.get_cmdline_user_args().has("--old-pad")

static func defaults() -> Dictionary:
	return OLD if old() else DEFAULT

static func actions_of(row: String) -> Array:
	if EXTRA_ROWS.has(row): return EXTRA_ROWS[row]
	for b in preload("res://scripts/pc_settings.gd").BINDS: if b[0] == row: return b[2]
	return [row]

static func rows() -> Array:
	return defaults().keys()

## the code a row uses now ("b:<button>", "a:<trigger axis>", "" = none)
static func code(row: String) -> String:
	return str(pads.get(row, defaults().get(row, "")))

# ---------------------------------------------------------------- events
static func enc(e: InputEvent) -> String:
	if e is InputEventJoypadButton: return "b:%d" % (e as InputEventJoypadButton).button_index
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		if m.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and m.axis_value > 0.5: return "a:%d" % m.axis
	return ""

static func dec(c: String) -> InputEvent:
	if c.begins_with("b:"):
		var j := InputEventJoypadButton.new(); j.button_index = c.substr(2).to_int() as JoyButton; j.device = -1; return j
	if c.begins_with("a:"):
		var m := InputEventJoypadMotion.new(); m.axis = c.substr(2).to_int() as JoyAxis; m.axis_value = 1.0; m.device = -1; return m
	return null

## a pad event this layer owns (buttons and triggers; stick axes stay as project.godot set them)
static func _ours(e: InputEvent) -> bool:
	if e is InputEventJoypadButton: return true
	return e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]

static func ensure_actions() -> void:
	for a in ["aim", "cam_center"]:
		if not InputMap.has_action(a): InputMap.add_action(a, 0.5)
	# the touchpad pauses too (Options already does, from project.godot)
	if InputMap.has_action("pause") and not InputMap.action_get_events("pause").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_TOUCHPAD):
		InputMap.action_add_event("pause", dec("b:%d" % JOY_BUTTON_TOUCHPAD))

## write one row's pad button onto its actions (keyboard and mouse events stay)
static func push(row: String) -> void:
	for a in actions_of(row):
		if not InputMap.has_action(a): continue
		for e in InputMap.action_get_events(a): if _ours(e): InputMap.action_erase_event(a, e)
		var e := dec(code(row))
		if e: InputMap.action_add_event(a, e)

static func apply() -> void:
	ensure_actions()
	for r in rows(): push(r)

## put `c` on `row`; a row already using it takes this row's old button (a swap). Returns that row's id or "".
static func bind(row: String, c: String) -> String:
	var old_c := code(row)
	var from := ""
	if c != "":
		for r in rows():
			if r != row and code(r) == c:
				pads[r] = old_c; push(r); from = r
	pads[row] = c
	push(row)
	return from

static func reset() -> void:
	pads.clear()
	apply()

static func load_cfg(cf: ConfigFile) -> void:
	pads.clear()
	if not cf.has_section("pad"): return
	for r in cf.get_section_keys("pad"):
		if defaults().has(r): pads[r] = str(cf.get_value("pad", r, ""))

static func save_cfg(cf: ConfigFile) -> void:
	for r in pads: cf.set_value("pad", r, pads[r])

# ---------------------------------------------------------------- names and glyphs
static func pad_name() -> String:
	var d := last_device
	if d < 0 or not Input.get_connected_joypads().has(d):
		var all := Input.get_connected_joypads()
		d = all[0] if all.size() > 0 else -1
	return Input.get_joy_name(d) if d >= 0 else ""

## PlayStation glyphs?
static func ps() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad-style="): return a.substr(12) == "ps"
	if style == 1: return true
	if style == 2: return false
	var n := pad_name().to_lower()
	for w in ["ps5", "ps4", "ps3", "dualsense", "dualshock", "sony", "playstation", "wireless controller"]:
		if n.contains(w): return true
	return false

## The token a keycap shows for a code: "A" "B" "X" "Y" for face buttons (HD.keycap draws the shape),
## "DPAD_UP" ... for the D-pad (drawn as a little cross), words for the rest.
static func token(c: String, as_ps := -1) -> String:
	var p := ps() if as_ps < 0 else as_ps == 1
	if c == "": return "-"
	if c.begins_with("a:"):
		var ax := c.substr(2).to_int()
		if ax == JOY_AXIS_TRIGGER_LEFT: return "L2" if p else "LT"
		if ax == JOY_AXIS_TRIGGER_RIGHT: return "R2" if p else "RT"
		return "AXIS %d" % ax
	var b := c.substr(2).to_int()
	match b:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if p else "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if p else "RB"
		JOY_BUTTON_LEFT_STICK: return "L3" if p else "LS"
		JOY_BUTTON_RIGHT_STICK: return "R3" if p else "RS"
		JOY_BUTTON_DPAD_UP: return "DPAD_UP"
		JOY_BUTTON_DPAD_DOWN: return "DPAD_DOWN"
		JOY_BUTTON_DPAD_LEFT: return "DPAD_LEFT"
		JOY_BUTTON_DPAD_RIGHT: return "DPAD_RIGHT"
		JOY_BUTTON_BACK: return "CREATE" if p else "VIEW"
		JOY_BUTTON_START: return "OPTIONS" if p else "MENU"
		JOY_BUTTON_GUIDE: return "PS" if p else "HOME"
		JOY_BUTTON_TOUCHPAD: return "TOUCHPAD"
	return "BUTTON %d" % b

## the same as plain words for labels and signs ("CROSS", "SQUARE", "L1", "D-PAD UP")
static func word(c: String) -> String:
	var t := token(c)
	if ps():
		t = { "A": "CROSS", "B": "CIRCLE", "X": "SQUARE", "Y": "TRIANGLE" }.get(t, t)
	return t.replace("DPAD_", "D-PAD ")

## the row an action belongs to (first match)
static func row_of(action: String) -> String:
	if defaults().has(action): return action
	if action == "interact": return "hook"
	for r in rows(): if action in actions_of(r): return r
	return action

## keycap token for an action ("A", "L1", "R2" ...)
static func btn(action: String) -> String:
	if action == "pause": return token("b:%d" % JOY_BUTTON_START)
	if action == "ui_accept": return "A"
	if action == "ui_cancel": return "B"
	return token(code(row_of(action)))

## plain-word name for an action ("CROSS", "L1" ...)
static func text(action: String) -> String:
	if action == "pause": return word("b:%d" % JOY_BUTTON_START)
	if action == "ui_accept": return word("b:0")
	if action == "ui_cancel": return word("b:1")
	return word(code(row_of(action)))

## "{jump}: JUMP" -> "CROSS: JUMP" (pad wording for hint text)
static func fill(s: String) -> String:
	if not s.contains("{"): return s
	for r in rows() + ["interact", "pause", "ui_accept", "ui_cancel"]:
		var k := "{%s}" % r
		if s.contains(k): s = s.replace(k, text(r))
	return s.replace("{lb}", "L1" if ps() else "LB").replace("{rb}", "R1" if ps() else "RB")

## turn a keycap token from older call sites (Xbox names) into the current style's
static func restyle(key: String) -> String:
	if not ps(): return key
	return { "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "LS": "L3", "RS": "R3", "MENU": "OPTIONS", "VIEW": "CREATE" }.get(key, key)

# ---------------------------------------------------------------- rumble
## weak / strong motors 0..1 for `dur` seconds, on the pad in hand (off in settings or while on keyboard)
static func rumble(weak: float, strong: float, dur: float) -> void:
	preload("res://scripts/level/impact267/impact267.gd").rumble(weak, strong, dur)   # impact267 (logs what a pad would feel)
	if preload("res://scripts/level/rumble424/rumble424.gd").take(weak, strong, dur): return   # rumble424: the rumble director plays it
	if not vibration or not using or last_device < 0: return
	Input.start_joy_vibration(last_device, clampf(weak, 0, 1), clampf(strong, 0, 1), dur)
