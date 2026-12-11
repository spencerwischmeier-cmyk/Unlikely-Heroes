extends Node
## load244 probe (dev measurement, `--load244-log`): where the time goes from launch to the first frame the player
## controls Vesk, for New Game (after the intro) and Continue (`--title --auto-continue` / `--auto-new`).
## Game.mem_mark's build steps (level parts, area files, systems, ground, crowd, batcher ...) are timed with the wall
## clock; this node adds the frames: first drawn frame, title up, the press, the intro's loading screen and take, the
## first frame of control, and every frame over 45 ms in the 20 s after control. Costs nothing without the flag.
static var ON: bool = OS.get_cmdline_user_args().has("--load244-log")
static var _last := 0
static var rows: Array = []      # [tag, ms since the previous mark, ms since launch]

static func mark(tag: String) -> void:
	if not ON: return
	var now := Time.get_ticks_msec()
	rows.append([tag, now - _last, now])
	_last = now
	print("[load244] %7d ms  +%6d  %s" % [now, rows.back()[1], tag])

var _f := 0
var _state := "boot"
var _ctl_t := -1
var _ctl_f := 0
var _t_last := 0
var _spikes: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2000000000
	Game.cutscene_started.connect(func(id): mark("cutscene started " + str(id)))
	Game.cutscene_finished.connect(func(id): mark("cutscene finished " + str(id)))

func _process(_dt: float) -> void:
	_f += 1
	var now := Time.get_ticks_usec()
	var ms := (now - _t_last) / 1000.0
	_t_last = now
	if _f == 1: mark("first frame")
	var M: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if M == null and Game.main:
		for c in Game.main.get_children(): if c.get("title_root") != null: M = c
	var C: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var title_up: bool = M != null and M.get("state") == "title"
	var loading: bool = C != null and C.get("loading") != null
	var cut: bool = C != null and String(C.get("playing")) != ""
	match _state:
		"boot":
			if title_up: mark("title up"); _state = "title"
			elif not Game.input_locked and not cut and not loading and _f > 2: _control()
		"title":
			if not title_up: mark("pressed (title gone)"); _state = "pressed"
		"pressed", "intro":
			if loading and _state != "intro": mark("intro loading screen up"); _state = "intro"
			if not Game.input_locked and not cut and not loading: _control()
		"control":
			if ms > 45.0: _spikes.append([snappedf((Time.get_ticks_msec() - _ctl_t) / 1000.0, 0.01), snappedf(ms, 0.1)])
			if Time.get_ticks_msec() - _ctl_t > 20000:
				_state = "done"
				print("[load244] after control: %d frames over 45 ms in 20 s: %s" % [_spikes.size(), str(_spikes.slice(0, 30))])
				print("[load244] TOTAL launch to control %d ms" % _ctl_t)
				if OS.get_cmdline_user_args().has("--load244-quit"): get_tree().quit()

func _control() -> void:
	_ctl_t = Time.get_ticks_msec(); _ctl_f = _f
	mark("CONTROL (frame %d)" % _f)
	_state = "control"
