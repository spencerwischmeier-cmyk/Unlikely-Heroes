extends RefCounted
## o984 (2026-12-23): six searches of the whole level that still ran in one frame each, in the first 15 s after a load. One such
## find_children takes 23-28 ms (cloud box). Nobody had seen them because each sat in a pass that was already spread out:
##   cam495          its loose props, small groups, stall bodies and stall drawings (from 4 s after the level is there)
##   cam254          the still groups' grid
##   water351        Container Row's painted rings
##   audio_director  the second look for sound players: load501 stepped through the children of the root, and Main, which holds
##                   the whole level, was one of them (load501.gd now goes into it)
## The first two go through each() now: the same nodes in the same order, looked up one child of the level at a time while the loop
## runs, so the loop's own pauses cover the search too and nothing gets done later than before. PC only, `--no-o984` = as before.
## `--o984-check` makes the old search as well and prints any difference.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o984") and preload("res://scripts/device.gd").tier() == "pc"
static var CHECK: bool = OS.get_cmdline_user_args().has("--o984-check")

## `for n in each(L, cls)` = `for n in L.find_children("*", cls, true, false)`; an entry can be null (nothing found for 1 ms, so that
## the loop can pause) or freed: ask is_instance_valid
static func each(L: Node, cls: String) -> Variant:
	return Each.new(L, cls, CHECK) if ON else L.find_children("*", cls, true, false)

class Each:
	var cls: String
	var kids: Array[Node]      # the level's children not looked at yet, from `at` on
	var at := 0
	var part: Array = []       # what the last one held, from `i` on
	var i := 0
	var old: Array = []        # check: what one search finds as the loop begins, and what the loop got
	var got: Array = []
	var top: Node
	var check: bool

	func _init(L: Node, c: String, chk: bool) -> void:
		check = chk; cls = c; kids = L.get_children(); top = L
		if check: old = L.find_children("*", cls, true, false)

	func _iter_init(_s: Array) -> bool:
		at = 0; i = -1; part = []
		return _iter_next(_s)

	func _iter_next(_s: Array) -> bool:
		i += 1
		if i < part.size(): return true
		var t0 := Time.get_ticks_usec()
		while at < kids.size():
			var k: Variant = kids[at]; at += 1
			if is_instance_valid(k) and (k as Node).is_inside_tree():
				part = (k as Node).find_children("*", cls, true, false)
				if (k as Node).is_class(cls): part.push_front(k)
				if check: got.append_array(part)
				i = 0
				if not part.is_empty(): return true
			if Time.get_ticks_usec() - t0 > 1000:
				part = [null]; i = 0
				return true
		if check: _compare()
		return false

	func _iter_get(_s: Variant) -> Variant: return part[i]

	func _compare() -> void:
		var here := func(n) -> bool: return is_instance_valid(n) and n.is_inside_tree()
		var has := {}; var had := {}
		for n in got: if is_instance_valid(n): has[n.get_instance_id()] = true
		old = old.filter(here)
		for n in old: had[n.get_instance_id()] = true
		var both := got.filter(func(n) -> bool: return here.call(n) and had.has(n.get_instance_id()))
		var lost := old.filter(func(n: Node) -> bool: return not has.has(n.get_instance_id()))
		print("[o984-check] %s: one search had %d, %d missing here%s; %d more that came meanwhile" % [cls, old.size(), lost.size(), "" if both == old else ", OTHER ORDER", got.size() - both.size()])
		for n: Node in lost.slice(0, 5): print("[o984-check]   missing ", top.get_path_to(n))

## load501: a node that has to be stepped through, not searched in one go, though it has few children
static func holds_level(n: Node) -> bool:
	return ON and Game.level != null and is_instance_valid(Game.level) and n.is_ancestor_of(Game.level)
