extends Node
## o729: a frame-rate limit while a menu is up (title, pause, settings). `--no-o729` = off, PC only.
## The game's default is mailbox vsync with no frame cap (systems/frame_pacing.gd, pc127): no tearing and little lag, but
## mailbox doesn't hold the frame rate, so on the title and the pause menu the graphics card drew the whole city as often as
## it could for as long as they were up. Spencer's PC lost its graphics driver after a long stay on the title (2026-12-23).
##  - a menu up (title, pause, settings, the shop, the level-up card): no more frames than the screen shows, and at most MENU_MAX;
##  - nothing pressed for LEFT s, or the window isn't the active one: LEFT_FPS. The first key, click, stick or mouse move
##    brings the menu rate back on the next frame;
##  - while warm500 still draws the level's looks behind the title (one more a frame), no limit: they are done sooner, and
##    playing right away stutters less. At most WARM_MAX s;
##  - no menu up: the player's own frame cap (or none), exactly as before.
## A lower cap of the player's, `--max-fps=` or a probe's always wins. The settings menu reports its cap to player(), and
## whoever else sets Engine.max_fps meanwhile sets the cap to go back to. Headless runs are left alone (`--o729-test` runs it there: o729_test.gd).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o729")
const Device := preload("res://scripts/device.gd")
const MENU_MAX := 120
const LEFT := 90.0        # s without any input
const LEFT_FPS := 30
const WARM_MAX := 60.0
const STICK := 0.3        # a stick's own drift doesn't count as input

static var player_cap := 0   # what Engine.max_fps is when no menu is up
static var _warm := 0        # instance id of the warm-up that is running
static var _warm_t := 0      # ms, when it began
var limit := 0            # what this node asked for (0 = nothing)
var last_input := 0       # ms
var active := true        # the window has the focus
var M: Node

static func start(parent) -> void:      # (not typed: f1159)
	if preload("res://scripts/level/f1159/f1159.gd").gone(parent): return
	if not ON or OS.has_feature("web") or Device.tier() != "pc": return
	var test := OS.get_cmdline_user_args().has("--o729-test")
	if DisplayServer.get_name() == "headless" and not test: return
	var n: Node = (load("res://scripts/level/o729/o729.gd") as GDScript).new(); n.name = "O729"
	parent.add_child(n)
	if test: n.add_child((load("res://scripts/level/o729/o729_test.gd") as GDScript).new())

## the settings menu set the player's cap (it can equal the menu's own limit, which _process can't tell apart)
static func player(cap: int) -> void:
	player_cap = cap

## warm500, as it begins: no limit until it is gone
static func warming(n: Node) -> void:
	_warm = n.get_instance_id(); _warm_t = Time.get_ticks_msec()

static func _busy() -> bool:
	if _warm != 0 and (not is_instance_id_valid(_warm) or Time.get_ticks_msec() - _warm_t > int(WARM_MAX * 1000.0)): _warm = 0
	return _warm != 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000      # after the menus' own _process, so a menu that closes gives the rate back on that frame
	player_cap = Engine.max_fps; limit = 0
	last_input = Time.get_ticks_msec()

## the scene goes (quit to title reloads it): leave the player's own cap behind
func _exit_tree() -> void:
	if limit > 0 and Engine.max_fps == limit: Engine.max_fps = player_cap

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: active = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: active = true; last_input = Time.get_ticks_msec()

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) < STICK: return
	last_input = Time.get_ticks_msec()

func _menu_up() -> bool:
	if M == null or not is_instance_valid(M): M = Game.main.get_node_or_null("Menus") if Game.main else null
	return M != null and str(M.state) != "" or get_tree().paused and not OS.get_cmdline_user_args().has("--no-f820")   # f820: Gizmart and the level-up card too

## the rate for a menu: the screen's own, at most MENU_MAX (60 where the system doesn't tell)
static func menu_rate(hz: float) -> int:
	return clampi(ceili(hz - 0.05), LEFT_FPS, MENU_MAX) if hz > 1.0 else 60

func _process(_dt: float) -> void:
	if Engine.max_fps != limit or limit == 0: player_cap = Engine.max_fps   # the settings menu or a probe set it
	var want := 0
	if _menu_up() and not _busy():
		var left := not active or Time.get_ticks_msec() - last_input > int(LEFT * 1000.0)
		want = LEFT_FPS if left else menu_rate(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))
		if player_cap > 0 and player_cap <= want: want = 0       # the player's own cap is lower
	var fps := want if want > 0 else player_cap
	if Engine.max_fps != fps: Engine.max_fps = fps
	limit = want
