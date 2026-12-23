extends Node
## f939 (`--no-f939`, PC only): a clock that stands still while the game is paused. Many timers read Time.get_ticks_msec(), which
## runs on under the pause menu, the shop and the level-up card. After a long pause:
##   - the fight report card counted the pause in its time (hud)
##   - the area's second fight theme came in for the same fight (music495)
##   - smoke in the air was taken away at once instead of fading (smoke383)
##   - people dropped a cheer, a wave or a flinch half way (life77, life134, notice195, danger364)
##   - a line waiting for the subtitle box was lost, and the held line's words could be replaced (subs322)
##   - talk that waits its turn or rests between repeats came early or not at all (stack219, landmark_banter, vesk_calls,
##     dodger, Vesk's "hot, hot!")
##   - rests and beats in fights were used up (roller rushes, crew bumps, the hazard that gets the credit for a kill)
## ms(): any pause. menu_ms(): only the pause menu's (the shop talks, with subtitles, while the game is paused).
## Not for anything that must run under a pause: menu clicks (Snd._ok), pads, the menu's own timers.
static var ON := not OS.get_cmdline_user_args().has("--no-f939") and not preload("res://scripts/device.gd").phone()
const P457 := preload("res://scripts/level/pause457/pause457.gd")
static var inst: Node = null
static var _held := [0, 0]        # ms spent paused so far: any pause, the menu's
static var _at := [-1, -1]        # what each clock shows while it stands

static func _read(k: int) -> int:
	return Time.get_ticks_msec() - _held[k] if _at[k] < 0 else _at[k]
static func ms() -> int: return _read(0)
static func menu_ms() -> int: return _read(1)
static func sec() -> float: return _read(0) / 1000.0
static func menu_sec() -> float: return _read(1) / 1000.0

## one for the whole session: it outlives the level, so the clocks never jump on a Continue
static func start(tree: SceneTree) -> void:
	if not ON or (inst != null and is_instance_valid(inst)): return
	inst = new(); inst.name = "Clock939"
	tree.root.add_child.call_deferred(inst)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -4096          # before anything that reads it

func _process(_dt: float) -> void:
	var p := get_tree().paused
	_stand(0, p); _stand(1, p and P457._menu)

static func _stand(k: int, stand: bool) -> void:
	if stand:
		if _at[k] < 0: _at[k] = _read(k)
	elif _at[k] >= 0:
		_held[k] = Time.get_ticks_msec() - _at[k]; _at[k] = -1
