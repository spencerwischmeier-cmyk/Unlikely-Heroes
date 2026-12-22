extends Node
## menus206: menu and controls fixes found by the scripted menu walk (menus206_walk.gd). `--no-menus206` = off.
##  - Gizmart pauses the game, so the hero's own "pad or keys?" tracking (player.gd _input) stopped while the shop
##    was open: pick up the pad in the shop and the hints still read W/S, SPACE, E. Tracked here while paused.
##  - Gizmart: pad Circle (ui_cancel) always leaves, like every other menu. It only left through DASH, so moving
##    DASH off Circle in Settings > Controls left the shop with no pad way out but Options, under a "B LEAVE" hint.
##  - Focus safety net: if a menu is open and nothing visible in it has focus (a stray click, a page swap), the
##    next arrow / d-pad / stick / accept press puts focus back on the menu's first control instead of doing nothing.
## Shared-file lines: systems/menus.gd _draw_bind (rebinding crash), systems/gizmart.gd _shop_input (stick
## double step) and _draw_panel (LEAVE key follows the USE binding).

var M: Node
var G: Node
var leave_req := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10     # before Gizmart's own _process (so a Circle that is also JUMP can't buy on the way out)

## leave in _process, not _input: the tree is still paused for this frame's physics, so a Circle that is also DASH
## or JUMP doesn't make the hero dash or jump as the shop closes
func _process(_dt: float) -> void:
	if not leave_req: return
	leave_req = false
	if G and is_instance_valid(G) and int(G.open_i) >= 0: G._close()

func _menus() -> void:
	if M == null or not is_instance_valid(M): M = get_tree().root.find_child("Menus", true, false)
	if G == null or not is_instance_valid(G): G = get_tree().root.find_child("Gizmart", true, false)

func _input(e: InputEvent) -> void:
	_menus()
	var shop: bool = G != null and int(G.open_i) >= 0
	# device in hand while the tree is paused (player.gd's rule)
	if preload("res://scripts/level/pad498/pad498.gd").ON: preload("res://scripts/level/pad498/pad498.gd").feed(e)   # pad498
	elif get_tree().paused and Game.player and "using_pad" in Game.player:
		if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.3): Game.player.using_pad = true
		elif e is InputEventKey or (e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION): Game.player.using_pad = false
	if e.is_echo() or not e.is_pressed(): return
	if shop and not (G.bench and G.bench.visible):
		if e is InputEventJoypadButton and e.is_action_pressed("ui_cancel"):
			# (DASH / USE / pause on Circle already close the shop in gizmart.gd)
			if not (e.is_action("dash") or e.is_action("interact") or e.is_action("pause")): leave_req = true
			get_viewport().set_input_as_handled(); return
	if M and not M.listening.is_empty(): return
	if not (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_left") \
			or e.is_action_pressed("ui_right") or e.is_action_pressed("ui_accept")): return
	var root: Control = null
	var first: Control = null
	if shop:
		root = G.panel
		if not G.rows.is_empty(): first = G.rows[0].button
	elif M:
		match str(M.state):
			"title":
				root = M.title_root
				for b in M.title_buttons.get_children(): if first == null and b.is_visible_in_tree() and not b.disabled: first = b
			"pause": root = M.pause_root; first = M.pause_buttons.get_child(0)
			"settings":
				root = M.settings_root
				first = M.tab_first.get(M.tab_cur) if not M.tab_ids.is_empty() else M.setting_rows.difficulty.ctl
			"moves":
				root = M.moves_root
				for b in M.moves_tabs: if b.get_meta("tab") == M.moves_tab: first = b
			"progress":
				root = M.progress_root
				if M.progress_head: first = M.progress_head.get_parent().get_child(1)
	if root == null or first == null or not root.is_visible_in_tree(): return
	var f := get_viewport().gui_get_focus_owner()
	if f and f.is_visible_in_tree() and root.is_ancestor_of(f): return
	first.grab_focus()
	get_viewport().set_input_as_handled()
