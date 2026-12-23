extends Node
## focus329: alt-tab and losing window focus on PC, on top of focus213, which already does four things on focus loss:
## pauses play, drops held keys, stops rumble, frees the mouse. `--no-focus329` turns this layer off.
## Found with focus329_log.gd (`--focus329-log=<situation>`, every situation, 1 s to 5 min away):
##  - CUT    A cutscene played on with nobody watching. Cutscenes run while the game is paused, and focus213 left them
##           alone, so alt-tabbing for 20 s cost 20 s of story. Now the cutscene holds while the window is away: its
##           clock, its actors and the line being spoken all stop, and pick up where they were on return. Its music
##           plays on, as under the pause menu.
##  - PAD    A PS5 pad still drove the game while another window had focus. Engine default: joypads are read
##           unfocused. Cross on the desk pressed RESUME on the auto-pause menu, unpausing the fight behind your back.
##           Pad events are now dropped while the window is away. project.godot also sets the engine's own
##           input_devices/joypads/ignore_joypad_on_unfocused_application, which works at the driver, on real Windows.
##  - CLICK  The click that takes the mouse back (after a cutscene, or after focus was lost in the knockout's black,
##           where nothing can pause) also fired the blaster. That click now only grabs the mouse.
##  - LATE   Focus lost while nothing can pause (the knockout's black, a locked ride) left the fight running while
##           away: 20 s away cost 2 hull and a wave. Now the pause menu opens the moment it can, if focus is still away.
##  - START  (f849, `--no-f849` = off) A cutscene that began while the window was away (the opening, after its loading screen)
##           played to nobody. It holds on its first frame now. And a mouse button held as the window went, let go outside it,
##           read as down for good, so the scene skipped itself on return: a skip needs a new press after that.
##  - NEXT   (f1038, `--no-f1038` = off) A line still queued as a scene began could start while away (story495's beat_over lets the queue go on
##           after a timer that runs under a pause), so its subtitle came and went unseen. It waits for the return now.
## Fine already: play, fights, the boss, menus, the title and slow-mo all come back as they were. No held keys; no
## catch-up burst after a 3 s frozen window (Godot runs at most 8 physics ticks a frame, and bots move on physics).

static var F849: bool = not OS.get_cmdline_user_args().has("--no-f849")
static var F1038: bool = not OS.get_cmdline_user_args().has("--no-f1038")
static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-focus329") else 1
	return _on == 1

static var holding := false     # f1038: a cutscene is held right now, so no line may start (snd.gd, _voice_now)
var focused := true
var held_cut: Node = null      # the cutscene node held while away
var paused_by_us := false
var mouse_at_out := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	holding = false
	if not on(): set_process_input(false)

func _cs() -> Node:
	return Game.main.get_node_or_null("Cutscenes") if Game.main else null

func _notification(what: int) -> void:
	if not on(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not focused: return
		focused = false; freed = true
		mouse_at_out = Input.mouse_mode
		_hold(_cs())
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if focused: return
		focused = true
		if held_cut and is_instance_valid(held_cut):
			held_cut.process_mode = Node.PROCESS_MODE_ALWAYS
			if Snd.voice_player: Snd.voice_player.stream_paused = false
		held_cut = null
		if holding: holding = false; Snd.voice_go_on()
		if paused_by_us: get_tree().paused = false
		paused_by_us = false

## stop the cutscene that plays, if one can be stopped now
func _hold(cs: Node) -> void:
	if cs == null or str(cs.playing) == "": return
	if F849: cs.hold_wait = true; cs.skip_hold = 0.0
	if bool(cs.get("skipping")) or float(cs.get("seek")) > 0.0 or _loading(cs): return
	held_cut = cs; holding = F1038
	cs.process_mode = Node.PROCESS_MODE_DISABLED
	if not get_tree().paused: get_tree().paused = true; paused_by_us = true
	if Snd.voice_player: Snd.voice_player.stream_paused = true

## the intro's loading screen: behind it the scene's silent rehearsal runs on its own coroutine (not on the cutscene
## clock), so a hold there would only stall the bar and let the real start slip out under it
func _loading(cs: Node) -> bool:
	var l = cs.get("loading")
	return bool(cs.get("rehearsing")) or (is_instance_valid(l) and l is Node and (l as Node).is_inside_tree())

func _input(e: InputEvent) -> void:
	if not focused and (e is InputEventJoypadButton or e is InputEventJoypadMotion):
		# (Input's own state saw it: drop any action it pressed, too)
		for a in InputMap.get_actions():
			if Input.is_action_pressed(a) and e.is_action(a): Input.action_release(a)
		get_viewport().set_input_as_handled(); return
	# the click that takes the mouse back in play only grabs it (camera_rig captures on it); it doesn't fire
	if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not preload("res://scripts/level/phone342/phone342.gd").touch_click(e) \
		and _mouse_free() and Game.player and not get_tree().paused and not OS.get_cmdline_user_args().has("--no-capture"):
		var cs := _cs()
		if cs and str(cs.playing) != "": return
		var m: Node = Game.main.get_node_or_null("Menus") if Game.main else null
		if m and str(m.state) != "": return
		Input.action_release("fire")
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; freed = false
		get_viewport().set_input_as_handled()

## Headless has no mouse capture (mouse_mode always reads VISIBLE), so there the rule follows what a PC would do:
## the mouse is free from a focus loss until the pause menu closes (which recaptures it) or a click takes it.
var freed := false
var _was_menu := ""
func _mouse_free() -> bool:
	if DisplayServer.get_name() != "headless": return Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	return freed

func _process(_dt: float) -> void:
	var m: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	var st := str(m.state) if m else ""
	if _was_menu == "pause" and st == "": freed = false
	_was_menu = st
	if F849 and not focused and held_cut == null: _hold(_cs())
	# a held cutscene keeps its voice still, even if a line is started meanwhile (play() clears stream_paused)
	if held_cut and Snd.voice_player and Snd.voice_player.playing: Snd.voice_player.stream_paused = true
	# focus went while nothing could pause (the knockout's black, a lift's locked ride...): pause the moment it can,
	# so the fight doesn't run on while the window is away
	if not focused and held_cut == null and m and st == "" and not get_tree().paused and m._can_pause() \
		and not OS.get_cmdline_user_args().has("--no-focus-pause"):
		var cs := _cs()
		if cs == null or str(cs.playing) == "":
			m.open_pause()
			if mouse_at_out == Input.MOUSE_MODE_CAPTURED: m.prev_mouse = Input.MOUSE_MODE_CAPTURED   # (menus freed it on focus loss)
