extends Node
## focus213: pause, focus loss and alt-tab on PC (`--no-focus213` = off). Found with focus213_check.gd:
##  - The pause menu didn't hold the story: the voice player sits under Snd (always processing), so a line playing
##    when you paused talked on over the menu, and queued lines kept starting (a zone's arrival lines, a story beat's
##    exchange) - you came back having missed them. Now the cast line pauses with the game and picks up where it
##    stopped; the queue waits. (Gizmart, which also pauses the tree, keeps its own chatter: only the pause menu
##    pages hold the voice.)
##  - Alt-tab / clicking another window mid-fight let the fight run on without you. Losing focus now opens the
##    pause menu whenever Esc could (not in cutscenes or the shop, which already hold still).
##  - Held keys and buttons: losing focus now drops every held key / button / stick (Input.action_release on each held action),
##    so W or fire held at the moment of the alt-tab can't keep Vesk running or firing when you come back.
##  - Rumble stops on focus loss and when the pause menu opens (a 0.8 s boss-quake buzz ran on into the menu).
## `--no-focus-pause`: no pause on focus loss (the rest stays on).

const MENU := ["pause", "settings", "moves", "progress"]
var M: Node
var held := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _menus() -> Node:
	if M == null or not is_instance_valid(M): M = Game.main.get_node_or_null("Menus") if Game.main else null
	return M

## let go of every held action (the engine's own release_pressed_events isn't exposed to scripts)
static func release_all() -> void:
	for a in InputMap.get_actions():
		if Input.is_action_pressed(a): Input.action_release(a)

static func stop_rumble() -> void:
	for d in Input.get_connected_joypads(): Input.stop_joy_vibration(d)
	var P = load("res://scripts/pad.gd")
	if int(P.last_device) >= 0: Input.stop_joy_vibration(int(P.last_device))

func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT: return
	release_all()
	stop_rumble()
	var m := _menus()
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and str(cs.get("playing")) != "": return     # (a cutscene can't pause; it plays on)
	if m and not OS.get_cmdline_user_args().has("--no-focus-pause") and str(m.state) == "" and m._can_pause():
		m.open_pause()

func _process(_dt: float) -> void:
	var m := _menus()
	var want: bool = m != null and get_tree().paused and str(m.state) in MENU
	if want == held: return
	held = want
	if want: stop_rumble()
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp: vp.stream_paused = want
