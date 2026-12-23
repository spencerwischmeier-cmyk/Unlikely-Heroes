extends Node
## o730 (PC only, `--no-o730` = off): Continue or New Game pressed soon after the title shows waits, behind the loading screen, until
## warm500 (with o631 and o727) has drawn every look of the level. Before, the level started with up to 190 looks still to draw,
## and on a new build's first launch each one held the picture in play while its shader was built.
##  - the press is kept, the title's state stays as it is (paused, warm500 at full speed), the loading screen comes up;
##  - warm500 gone, or HOLD_MAX s over: the press goes on as it always did, and the loading screen stays until the title is away
##    (Continue) or the intro's own loading screen covers it (New Game);
##  - warm500 already done when the button is pressed: nothing changes.
## Hook: the first line of menus._start.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o730")
const Screen := preload("res://scripts/cinema/loading_screen.gd")
const Device := preload("res://scripts/device.gd")
const HOLD_MAX := 20.0        # s; what is left then goes on in play (o698)
const HAND_MAX := 10.0        # s, for the title or the intro's screen to take over
static var log_on: bool = OS.get_cmdline_user_args().has("--o730-log") or OS.get_cmdline_user_args().has("--o730-test")
## f821 (`--no-f821` = off): pressed right as the title shows, the list is still empty, and an empty list read as "all done": the bulbs
## filled at once and then stood still for the whole wait. Now they go by what is drawn, out of about LOOKS while warm500 is still looking.
static var F821: bool = not OS.get_cmdline_user_args().has("--no-f821")
const LOOKS := 420            # what a full warm-up comes to; only the pace of the bulbs hangs on it
static var _now: Node         # the hold that is running
static var _through := false  # the kept press on its way

var M: Node
var W: Node
var screen: CanvasLayer
var cont := false

## true = the press is kept, menus._start returns
static func hold(menus: Node, continue_game: bool) -> bool:
	if _through or Device.tier() != "pc": return false
	if is_instance_valid(_now): return true
	var w := _warm()
	if log_on:
		var l: Node = (load("res://scripts/level/o730/o730_log.gd") as GDScript).new(); l.W = w; l.M = menus
		menus.get_tree().root.add_child(l)
	if not ON or w == null: return false
	var n: Node = (load("res://scripts/level/o730/o730.gd") as GDScript).new()
	n.name = "O730"; n.M = menus; n.W = w; n.cont = continue_game
	_now = n
	menus.get_tree().root.add_child(n)
	return true

static func _warm() -> Node:
	if Game.level == null: return null
	for c in Game.level.get_children():
		var s: Script = c.get_script()
		if s != null and s.resource_path.ends_with("/warm500.gd") and not c.is_queued_for_deletion(): return c
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()

## f821: how far warm500 is, 0..1
func _done() -> float:
	var looking: bool = W._found == 0 or W._turn != null and W._turn.busy
	var all: int = maxi(W._found, LOOKS - (W._held.size() - W._found)) if looking else W._found      # (after a reload the looks of this session are left out)
	return float(W._found - W._todo.size()) / maxi(1, all)

## nothing on the title can be pressed meanwhile
func _input(e: InputEvent) -> void:
	if not e is InputEventMouseMotion: get_viewport().set_input_as_handled()

func _run() -> void:
	var tree := get_tree()
	var t0 := Time.get_ticks_msec()
	Snd.play("ui_select", -4)
	screen = Screen.new()
	if cont: screen.place = "Getting the city ready"
	add_child(screen)
	var most := 1; var got := 0.0
	while is_instance_valid(W) and not W.is_queued_for_deletion() and Time.get_ticks_msec() - t0 < int(HOLD_MAX * 1000.0):
		var left: int = W._todo.size()
		most = maxi(most, left)
		got = maxf(got, _done() if F821 else 1.0 - float(left) / most)       # (the list still grows at first: the bulbs never go back)
		screen.progress = got * (0.95 if cont else 0.3)      # (New Game: the intro's own loading fills the rest)
		await tree.process_frame
		if not is_instance_valid(M) or not M.is_inside_tree(): queue_free(); return
	while not screen.covering(): await tree.process_frame
	var kept: int = W._todo.size() if is_instance_valid(W) and not W.is_queued_for_deletion() else 0
	if log_on: print("[o730] %s held %d ms, %d looks left" % ["Continue" if cont else "New Game", Time.get_ticks_msec() - t0, kept])
	if cont: screen.progress = 1.0
	else: screen.hand_over()
	_through = true
	M._start(cont)
	_through = false
	set_process_input(false)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(HAND_MAX * 1000.0):
		await tree.process_frame
		if not is_instance_valid(M) or not M.is_inside_tree(): break
		var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		var theirs = cs.get("loading") if cs != null else null
		if is_instance_valid(theirs):
			if theirs.covering(): break          # the same picture underneath: ours just goes
			continue
		if not (M.title_root as Control).visible and Time.get_ticks_msec() - t0 > 600: screen.done(); break
	if log_on: print("[o730] handed over after %d ms" % (Time.get_ticks_msec() - t0))
	if screen._closing: await screen.tree_exited
	queue_free()
