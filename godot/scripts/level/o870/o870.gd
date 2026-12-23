extends RefCounted
## o870 (`--no-o870` = off): work shared out over physics ticks is not shared out over frames. After one long frame the engine makes up
## to 8 ticks at once to catch up, and eight shares of every search and builder landed in that one frame: a second hitch after the
## first (project memory o772). share() waits as flake265's frame(n, true) does, but only the first PER_FRAME ticks of a drawn frame
## count. Down to 30 frames a second nothing changes: such a frame has at most two ticks. For the big searches and builders only; what
## counts ticks to tell the time goes on using frame().
const F := preload("res://scripts/level/o838/o838.gd")      # flake265's frame() for static functions: ends with its node, also as the game closes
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

## a walk's own question (spike435's and spike498's Walk.step, called from a _physics_process or after a tick): is it not its turn in
## this tick? `last` is the tick it was last told so: asked again in the same tick it goes on, so `while not walk.step(): pass` ends.
static func not_yet(last: int) -> bool:
	return ON and Engine.is_in_physics_frame() and last != Engine.get_physics_frames() and _turn() >= PER_FRAME

## ---- o897 (`--no-o897` = off): one purse for all of them. Eight or so searches run at once in the first seconds after a load, each
## with its own 2-4 ms a frame: 15 to 30 ms together, on a fast PC too, for these are times and not amounts of work. While the picture
## is up, frame() (instead of flake265's) lets shares begin only until PURSE_US of the drawn frame are used (more in a long one); the rest come in the next
## frames, longest waiting first, so every one gets there. Under the title and the black everything goes on at full speed.
const PURSE_US := 4000
const PART := 0.1              # of the last frame, if that is more: on a slow machine the searches would take too long to finish
const PURSE_MOST := 12000
const TURNS := 3               # for each PURSE_US. Only the longest waiting may begin, or the first few would use up every frame's purse
const LOST := 10                # frames after which somebody in the line who no longer asks is gone (freed with its level)
static var PURSE: bool = not OS.get_cmdline_user_args().has("--no-o897") and preload("res://scripts/device.gd").tier() == "pc"
static var _line: Array = []    # [ticket, the last frame it asked in], longest waiting first
static var _tickets := 0
static var _pf := -1            # the drawn frame the two below belong to
static var _used := 0           # us of shares done in it
static var _purse := PURSE_US
static var _began := 0          # when it was first asked in that frame
static var _hidden := false     # nothing of the level can be seen in it
static var _from := 0           # when the share now going on began (0: none)

static func frame(n: Node, physics := false) -> bool:
	_close()
	if not PURSE:
		if LOG: _count()
		return await share(n) if physics else await F.frame(n)
	_tickets += 1
	var me := [_tickets, Engine.get_process_frames()]
	_line.append(me)
	while true:
		var here: bool = await share(n) if physics else await F.frame(n)
		if not here: _line.erase(me); return false
		me[1] = Engine.get_process_frames()
		if _may(me, n): break
	_line.erase(me)
	if LOG: _count()
	_from = Time.get_ticks_usec()
	return true

## `--o870-log`: every 100 shares the time and the frame, to see when the searches are through
static var LOG: bool = OS.get_cmdline_user_args().has("--o870-log")
static var _shares := 0
static func _count() -> void:
	_shares += 1
	if _shares % 100 == 0: print("[o870] %.2f s, frame %d: %d shares so far, %d waiting" % [Time.get_ticks_msec() / 1000.0, Engine.get_process_frames(), _shares, _line.size()])

## a share ends where its job waits again; one that finished for good ends, for the purse, where the next one asks
static func _close() -> void:
	if _from > 0 and _pf == Engine.get_process_frames(): _used += Time.get_ticks_usec() - _from
	_from = 0

static func _may(me: Array, n: Node) -> bool:
	_close()
	var f := Engine.get_process_frames()
	if f != _pf:
		var now := Time.get_ticks_usec()
		_purse = clampi(int((now - _began) * PART), PURSE_US, PURSE_MOST) if f == _pf + 1 else PURSE_US
		_pf = f; _began = now; _used = 0; _hidden = _covered(n.get_tree())
	if _hidden: return true
	while not _line.is_empty() and f - int(_line[0][1]) > LOST: _line.pop_front()
	if _used >= _purse: return false
	for i in mini(TURNS * _purse / PURSE_US, _line.size()): if is_same(_line[i], me): return true
	if not _line.has(me): _line.append(me)      # (it was taken for gone)
	return false

static func _covered(tree: SceneTree) -> bool:
	if tree.paused: return true
	var c := tree.root.get_node_or_null("Title416Cover")
	return c != null and c.get_child_count() > 0 and (c.get_child(0) as CanvasItem).modulate.a > 0.99
