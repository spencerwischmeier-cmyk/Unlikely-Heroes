extends RefCounted
## o633 (2026-12-22, `--no-o633` = off): the life scripts that watch the townsfolk a few times a second did it in stalls
## of 0.6-4.5 ms on one frame. The same answers for less, nothing on screen changes:
##   REACT    life497 / life498 looked through every child of the level (comparing script paths) for the two react prop
##            systems, 1.5 ms each time, 4 times a second for the whole game. react44 now reports itself here.
##   QUEUE    life497's check of the props by the shuttle queue goes a few props a frame instead of all in one.
##   VOICES   walla376 read every crowd person's record again for each crowd bed: their places are read once a look.
##   LENS     crowd123 walked the crowd and the townsfolk twice per look (for the lens, then for the posture caps): once now.
##   DASH     react496 went through all its pipes and valves too on every frame of a dash: only through what can shake.
## `--o633-check` works REACT, VOICES and LENS both ways side by side and counts differences (a line every 10 s).
static var ON := not OS.get_cmdline_user_args().has("--no-o633")
static var CHECK := ON and OS.get_cmdline_user_args().has("--o633-check")
const QUEUE_N := 48                # life497: props looked at a frame (it stops at the first one near the queue)

static var _react := PackedInt64Array()      # instance ids of the react44.gd nodes that entered the tree

static func add_react(r: Node) -> void:
	for i in range(_react.size() - 1, -1, -1): if not is_instance_id_valid(_react[i]): _react.remove_at(i)      # (an earlier level's)
	if not _react.has(r.get_instance_id()): _react.append(r.get_instance_id())

## the react systems under `parent` in tree order, or [] while one of them is still placing its props
static func react(parent: Node) -> Array:
	var out: Array = []
	for id in _react:
		var r := instance_from_id(id) as Node
		if r == null or r.get_parent() != parent: continue
		if not bool(r.stats.ready): return []
		out.append(r)
	if out.size() > 1: out.sort_custom(func(a: Node, b: Node) -> bool: return a.get_index() < b.get_index())
	return out

static var _n := {}                # check name -> [looks, differences]
static var _said := 0

static func check(what: String, same: bool) -> void:
	var e: Array = _n.get(what, [0, 0])
	e[0] += 1; _n[what] = e
	if not same:
		e[1] += 1
		if e[1] <= 5: print("[o633] DIFFERENT: %s" % what)
	var now := Time.get_ticks_msec()
	if now - _said > 10000: _said = now; print("[o633] check (looks, differences): %s" % str(_n))
