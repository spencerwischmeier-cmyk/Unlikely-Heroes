extends Node
## padnav348: every menu works with only the pad or only the keyboard (`--no-padnav348` = off). Found with the audit
## (padnav348_audit.gd: real pad-only, then keys-only presses through the title, pause, every settings tab, rebinding,
## moves / bots / jobs, level progress, the LOST? card and move hints, Gizmart (logged for the weapons thread) and
## QUIT TO TITLE -> CONTINUE, checking focus, reach, back, sliders, wrap, glyphs and presses leaking into the game):
##  - WRAP   the title, the pause list and every settings tab stopped dead at both ends (up on the top item, down on
##           the bottom one). They wrap now: focus neighbours set on the end items (settings: the tab's first row <->
##           BACK / RESET TAB, re-set when the tab changes).
##  - WASD   the title hint says "Arrows / W S to choose", but W / S did nothing in any menu (ui_up / ui_down carry
##           only the arrows). The movement keys, as bound, now move menus like the arrows (W / S up and down, A / D
##           left and right: sliders, choices, moves pages), in the title, pause, settings, moves and progress pages.
##  - ROWS   on the CONTROLS tab, left off a key's PRIMARY slot dropped to BACK and right off a movement row's
##           SECONDARY slot (those rows have no controller slot) went to JUMP's controller slot; RESET TAB's right went up
##           into the rows. Left / right now stay in their row.
##  - ARMED  NEW GAME over a save turns into START OVER? for 5 s; back (Esc / Circle) left it armed. Back calls it off.
## No layout or style changes; menus.gd and gizmart.gd are untouched.

var M: Node
var sig := ""
var held := {}      # ui action -> true while a movement key stands in for it

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _menus() -> bool:
	if M == null or not is_instance_valid(M):
		M = get_parent().get_node_or_null("Menus") if get_parent() else null
		if M == null: M = get_tree().root.find_child("Menus", true, false)
	return M != null

func _process(_dt: float) -> void:
	if not _menus(): return
	var s := "%s|%s|%s" % [M.state, M.tab_cur, M.continue_btn.focus_mode if M.continue_btn else -1]
	if s != sig:
		sig = s
		_wrap()

## a list's ends point at each other
static func _ring(list: Array) -> void:
	for c in list:
		(c as Control).focus_neighbor_top = NodePath(); (c as Control).focus_neighbor_bottom = NodePath()
	var on := list.filter(func(c): return (c as Control).focus_mode != Control.FOCUS_NONE and not (c is BaseButton and (c as BaseButton).disabled) and (c as Control).visible)
	if on.size() < 2: return
	var a: Control = on[0]; var b: Control = on[-1]
	a.focus_neighbor_top = a.get_path_to(b)
	b.focus_neighbor_bottom = b.get_path_to(a)

func _wrap() -> void:
	if M.title_buttons: _ring(M.title_buttons.get_children())
	if M.pause_buttons: _ring(M.pause_buttons.get_children())
	if M.tab_ids.is_empty() or not M.tab_first.has(M.tab_cur): return
	var first: Control = M.tab_first[M.tab_cur]
	var back: Control = null
	for c in M.settings_card.get_children():
		if c is Button and (c as Button).text == "BACK": back = c
	if back == null: return
	for t in M.tab_first: (M.tab_first[t] as Control).focus_neighbor_top = NodePath()
	first.focus_neighbor_top = first.get_path_to(back)
	back.focus_neighbor_bottom = back.get_path_to(first)
	if M.reset_btn:
		var r: Control = M.reset_btn
		r.focus_neighbor_bottom = r.get_path_to(first)
		r.focus_neighbor_right = NodePath(".")       # (it jumped up into the rows)
	# key binding rows: left / right stay in the row (left off a PRIMARY slot went down to BACK; right off a
	# SECONDARY slot on the movement rows, which have no controller slot, went down to JUMP's controller slot)
	for k in M.bind_btns:
		var b: Control = M.bind_btns[k]
		var h := b.get_parent()
		var slots := h.get_children().filter(func(c): return c is Button)
		if slots.is_empty(): continue
		(slots[0] as Control).focus_neighbor_left = NodePath(".")
		(slots[-1] as Control).focus_neighbor_right = NodePath(".")

const MOVE_UI := [["move_forward", "ui_up"], ["move_back", "ui_down"], ["move_left", "ui_left"], ["move_right", "ui_right"]]

func _input(e: InputEvent) -> void:
	if not _menus(): return
	var st: String = str(M.state)
	# back calls off an armed NEW GAME
	if st == "title" and float(M.new_armed) > 0.0 and e.is_action_pressed("ui_cancel") and not e.is_echo():
		M._disarm_new(); Snd.play("ui_back", -6); get_viewport().set_input_as_handled(); return
	if not (e is InputEventKey): return
	if not held.is_empty() and not e.is_pressed():     # a movement key let go: let go of its ui action too
		for p in MOVE_UI:
			if held.has(p[1]) and e.is_action(p[0]): _send.call_deferred(p[1], false); held.erase(p[1])
	if not st in ["title", "pause", "settings", "moves", "progress"] or not M.listening.is_empty(): return
	if not e.is_pressed(): return
	for p in MOVE_UI:
		if InputMap.has_action(p[0]) and e.is_action(p[0]) and not e.is_action(p[1]):
			if e.is_echo() and p[1] in ["ui_left", "ui_right"]: get_viewport().set_input_as_handled(); return   # (a held A / D doesn't spin a choice)
			held[p[1]] = true
			_send.call_deferred(p[1], true)
			get_viewport().set_input_as_handled()
			return

func _send(action: String, on: bool) -> void:
	var a := InputEventAction.new(); a.action = action; a.pressed = on; a.strength = 1.0 if on else 0.0
	Input.parse_input_event(a)
