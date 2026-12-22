extends RefCounted
## pad497: the same care for keyboard and mouse as pad496 gave the pad. `--no-pad497` = off. PC tier only. Works through
## pad496's hooks (so `--no-pad496` turns the shop, bench and picture parts off too). Probe: `--pad497-probe`. What it does:
##  - SHOP / BENCH  Space and Enter always buy and Esc always leaves, whatever JUMP, DASH and USE are bound to (with JUMP moved
##           onto E or Shift, Space closed the shop). Enter buys on the bench too. On the bench a click on another part
##           only looks at it (it was picked and bought by the same click), and one click on BUY is one press (it was two, so
##           the new part was switched straight off again). RE-TOOL shows and uses the key it is really on.
##  - BINDING  taking a key for an empty slot says the other action has no key left (it said "the two swapped"), and so does
##           clearing the last key. A settings file that has one key on two actions is put right when it loads.
##  - WHEEL  the mouse wheel over a slider scrolls the page. It changed the setting as well.
##  - PICTURES  a key named in a card, objective, banner or menu hint shows as a keycap with the key it is bound to now, as
##           the pad's buttons do. The weapon strip's numbers, "press 3" and the MOVES page follow a rebind.
const Device := preload("res://scripts/device.gd")
const PCS := preload("res://scripts/pc_settings.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad497") and Device.tier() == "pc"

# ---------------------------------------------------------------- shop and bench keys (from pad496.gd, no pad in hand)
static func _hit(a: String) -> bool:
	return Input.is_action_just_pressed(a)

static func back(old: bool) -> bool:
	return old and (not ON or _hit("pause") or not _hit("ui_accept"))

## a mouse click is the page's own business (bench_screen.gd _gui_input), FIRE on a key still buys
static func buy(old: bool) -> bool:
	if not ON: return old
	var mouse := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	return _hit("ui_accept") or (_hit("jump") and tool_row() != "jump") or (_hit("fire") and not mouse and tool_row() != "fire")

const ACCEPT := ["k:32", "k:4194309", "k:4194310"]      # Space, Enter, keypad Enter
## what the shop's BUY hint names: JUMP's key as bound, or Space while JUMP's key re-tools
static func buy_key() -> String:
	return "SPACE" if tool_row() == "jump" else preload("res://scripts/level/a11y495/a11y495.gd").keys(["jump"], "SPACE")

## the row whose key re-tools: MELEE, or JUMP's while MELEE sits on a buy key
static func tool_row() -> String:
	return "jump" if ON and PCS.slots("melee").any(func(c): return c in ACCEPT) else "melee"

static func tool(old: bool) -> bool:
	return _hit(tool_row()) and not _hit("ui_accept") if ON else old

## bench wording: the key for an action, "" = as before
static func bench_key(action: String) -> String:
	if not ON: return ""
	return { "melee": PCS.label(tool_row(), "F"), "fire": "SPACE" }.get(action, "")

## the shop's CHOOSE and LEAVE keys
static func choose_key(old: String) -> String:
	if not ON or not (PCS.keys.has("move_forward") or PCS.keys.has("move_back")): return old
	return "%s/%s" % [PCS.label("move_forward", "W"), PCS.label("move_back", "S")]
static func leave_key(old: String) -> String:
	return "ESC" if ON and old in ["SPACE", "ENTER", "KP ENTER", "-"] else old

# ---------------------------------------------------------------- binding
static func has_key(row: String) -> bool:
	return PCS.slots(row).any(func(c): return c != "")

## the line under the binding page once `code` went on `row` (`from` = the label of the row it was taken off, `old` = the wording before)
static func note(row: String, code: String, from: String, old: String) -> String:
	if not ON: return old
	var out := old
	if code == "":
		return old if has_key(row) else "%s has no key now." % PCS._row(row)[1]
	for b in PCS.BINDS:
		if b[1] == from and b[0] != row and not has_key(b[0]): out = "%s was on %s, which has no key now." % [PCS.name_of(code), from]
	return out

## before the player's keys go on (settings.cfg loaded, or a later part of the game added an action): a key on two rows goes to the row the player set, the other takes a free key of that row's own
static func untangle() -> void:
	if not ON: return
	for r in PCS.keys.keys():
		for i in 2:
			var c: String = PCS.slots(r)[i]
			if c == "": continue
			for b in PCS.BINDS:
				var o: Array = PCS.slots(b[0]).duplicate()
				for j in 2:
					if o[j] != c or (b[0] == r and j == i): continue
					o[j] = "" if b[0] == r else _spare(r)
					PCS.keys[b[0]] = o

static func _spare(row: String) -> String:
	for c in PCS._defaults.get(PCS._row(row)[2][0], []):
		if not PCS.BINDS.any(func(b): return PCS.slots(b[0]).has(c)): return c
	return ""

# ---------------------------------------------------------------- words
## what truth302's table doesn't cover
static func kb(s: String) -> String:
	if ON and s == "press 3" and PCS.keys.has("weapon_3"): return "press %s" % PCS.label("weapon_3", "3")
	return s

## the key that picks weapon i (HUD strip)
static func gun_key(i: int) -> String:
	return PCS.label("weapon_%d" % (i + 1), str(i + 1)) if ON else str(i + 1)

## MOVES page keycaps that stand for more than one key
static func moves_key(id: String, old: String) -> String:
	if not ON: return old
	if id == "stick" and (PCS.keys.has("move_left") or PCS.keys.has("move_right")): return "%s / %s" % [PCS.label("move_left", "A"), PCS.label("move_right", "D")]
	if id == "swap" and ["weapon_1", "weapon_2", "weapon_3", "weapon_4"].any(func(r): return PCS.keys.has(r)): return PCS.label("weapon_wheel", "Q")
	return old

static var _re: RegEx = null
static var _sig := -1
## once a frame: true when the bindings changed (the drawn pictures are stale)
static func changed() -> bool:
	var h := hash(PCS.keys)
	if h == _sig: return false
	_sig = h; _re = null
	return true

## where a text names a key: [[start, end, key], ...] (only in the forms the game's hints use, so "I" or "A" in a sentence is left alone)
static func spans(s: String) -> Array:
	if not ON: return []
	if _re == null: _build()
	var out := []
	for m in _re.search_all(s):
		for i in range(1, m.get_group_count() + 1):
			if m.get_start(i) >= 0 and m.get_end(i) > m.get_start(i): out.append([m.get_start(i), m.get_end(i), m.get_string(i).to_upper()])
	return out

static func _build() -> void:
	var names := { "Space": 1, "Shift": 1, "SPACE": 1, "ENTER": 1, "ESC": 1, "WASD": 1 }
	for b in PCS.BINDS:
		for c in PCS.slots(b[0]): if c != "": names[PCS.name_of(c)] = 1
	var mv := ["move_forward", "move_left", "move_back", "move_right"].map(func(a): return PCS.label(a, "-"))
	names["".join(mv)] = 1; names["/".join(mv)] = 1
	var esc := RegEx.create_from_string("([\\\\\\[\\]().*+?^${}|/])")
	var ks: Array = names.keys()
	ks.sort_custom(func(a, b): return String(a).length() > String(b).length())
	var k := "(" + "|".join(ks.map(func(n): return esc.sub(n, "\\$1", true))) + ")"
	_re = RegEx.create_from_string("(?:\\b[Pp]ress |\\b[Hh]old |\\bholding )" + k + "(?: or " + k + ")?(?=[ .,:;)]|$)"      # Press X, Hold X or Y
		+ "|\\(" + k + "(?: to run, " + k + ")?(?=\\)| to )"                                                                   # (X), (X to swing), (WASD to run, X to jump)
		+ "|^" + k + "(?=: | · )"                                                                                              # X: ..., X · buy
		+ "|\\b(Esc|Enter)(?= to |: )|\\b(Q) / (E)(?= to )")                                                                   # the menus' own keys
