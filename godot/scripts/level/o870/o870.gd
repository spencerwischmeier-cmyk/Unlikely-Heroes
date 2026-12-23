extends RefCounted
## o870 (`--no-o870` = off): work shared out over physics ticks is not shared out over frames. After one long frame the engine makes up
## to 8 ticks at once to catch up, and eight shares of every search and builder landed in that one frame: a second hitch after the
## first (project memory o772). share() waits as flake265's frame(n, true) does, but only the first PER_FRAME ticks of a drawn frame
## count. Down to 30 frames a second nothing changes: such a frame has at most two ticks. For the big searches and builders only; what
## counts ticks to tell the time goes on using frame().
const F := preload("res://scripts/level/flake265/flake265.gd")
const PER_FRAME := 2
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o870")
static var _frame := -1       # the drawn frame `_first` belongs to
static var _first := 0        # the first tick somebody asked in, in that frame

static func share(n: Node) -> bool:
	while true:
		if not await F.frame(n, true): return false
		if not ON or _turn() < PER_FRAME: return true
	return false

## which of this drawn frame's ticks is this (0 = the first)
static func _turn() -> int:
	var f := Engine.get_process_frames(); var t := Engine.get_physics_frames()
	if f != _frame: _frame = f; _first = t
	return t - _first
