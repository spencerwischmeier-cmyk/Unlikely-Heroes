extends Node
## a11y495: HOLD / TOGGLE for the four actions that need a held button (Settings > GAMEPLAY > ACCESSIBILITY, PC and pad;
## every row starts on HOLD, which leaves the input alone). On TOGGLE a press latches the action in Input, so every reader
## (player, weapons, camera, animation) sees a held button, and the next press lets it go:
##   FIRE          press to keep firing, press again to stop.
##   AIM           press to aim / strafe, press again to stop.
##   WEAPON WHEEL  press to open it, press again (or click) to take the pick. Two quick taps still swap to the last weapon.
##   JUMP          one press gives the full jump and the boost's glide; pressing again in the glide drops out of it. Landing
##                 lets go. Heights, speeds and the number of jumps are the ones a held button gives.
## Everything is let go when a menu, cutscene, shop, knockout or another window takes over.
const ACTS := ["fire", "aim", "weapon_wheel", "jump"]
## The latch is a pressed state of its own device: Input.action_press() is wiped by the real button's release event, and
## pressing it again there would read as a second press (a wasted double jump).
const DEV := 495
const ROWS := { fire = "hold_fire", aim = "hold_aim", weapon_wheel = "hold_wheel", jump = "hold_jump" }
static var ON: bool = preload("res://scripts/level/a11y495/a11y495.gd").ON
static var mode := {}            # action -> true on TOGGLE

var latched := {}                # action -> true while this node holds it
var _down := {}                  # action -> its real button is down (a trigger sends many events per press)
var _seen := {}                  # jump: has been in the air / wheel: has been open since the latch
var _glide_ask := 0              # ticks left to see whether a press in the glide was used for a wall kick

## pc_settings.gd: the settings, whenever they are applied
static func apply(s: Dictionary) -> void:
	for a in ACTS: mode[a] = ON and int(s.get(ROWS[a], 0)) == 1

## menus.gd: the rows show with a mouse, keyboard or pad (touch buttons already work this way where they need to)
static func rows() -> bool:
	return ON and not preload("res://scripts/device.gd").touch()

## teach.gd: the glide hint for how JUMP is set
static func glide_words(btn: String) -> String:
	if mode.get("jump", false): return "The boost glides on its own. Press %s again to drop." % btn
	return "Hold %s after the boost to glide and sink slowly across gaps." % btn

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.player_downed.connect(drop_all)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE: drop_all()

func _blocked() -> bool:
	return Game.input_locked or get_tree().paused or Game.player == null or not is_instance_valid(Game.player)

func _input(e: InputEvent) -> void:
	if e.is_echo() or e is InputEventMouseMotion or e.device == DEV: return
	for a in ACTS:
		if not mode.get(a, false) or not InputMap.has_action(a) or not e.is_action(a): continue
		var now := e.is_action_pressed(a)
		var was: bool = _down.get(a, false)
		_down[a] = now
		if now and not was and not _blocked(): _press(a)

func _press(a: String) -> void:
	if a == "jump":
		if latched.has(a) and int(Game.player.get("jumps")) >= 2 and not _landed(): _glide_ask = 3; return
		latch(a); return
	if latched.has(a): drop(a)
	else: latch(a)

func latch(a: String) -> void:
	latched[a] = true; _seen[a] = false
	if a == "jump": _glide_ask = 0
	var e := InputEventAction.new(); e.action = a; e.pressed = true; e.device = DEV
	Input.parse_input_event(e)

func drop(a: String) -> void:
	if not latched.has(a): return
	latched.erase(a)
	Input.action_release(a)     # (every device: the latch and the button still going down on it)

func drop_all() -> void:
	for a in latched.keys(): drop(a)

func _landed() -> bool:
	var p = Game.player
	return p.grounded or p.riding or p.swing_hook != null

func _process(_dt: float) -> void:
	if latched.is_empty(): return
	if _blocked(): drop_all(); return
	for a in latched.keys():
		if not mode.get(a, false): drop(a)
	if latched.has("weapon_wheel") and Game.combat:
		if Game.combat.wheel_open: _seen["weapon_wheel"] = true
		elif _seen["weapon_wheel"]: drop("weapon_wheel")      # closed by a click

func _physics_process(_dt: float) -> void:
	if not latched.has("jump") or _blocked(): return
	if _landed():
		if _seen["jump"]: drop("jump")
	else: _seen["jump"] = true
	if _glide_ask > 0 and latched.has("jump"):
		_glide_ask -= 1
		if int(Game.player.get("jumps")) < 2: _glide_ask = 0      # it was a wall kick: still held for its full height
		elif _glide_ask == 0: drop("jump")
