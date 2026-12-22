extends RefCounted
## spike532 (2026-12-22): two stalls that came back at the same moment in every run. PC, `--no-spike532`.
##   named    a node of the level looked for by name through the whole tree in play (16-28 ms on the cloud box; water351 the first time
##            Vesk nears water, also afk301, dodger_life, end242, roam495, tell259, walla376). They sit right under the level, under
##            Panic or under Spread_yard, so those places are asked first.
##   seat109  its "does anything visible hold this prop up" went through every box in the level from the left edge to the prop, up to
##            13 ms for one prop, about 25 s after a load. The boxes are sorted by x, so it now starts where one could still reach
##            the prop; the few wide ones are kept aside and asked as well.
##            Its sort of those 45,000 boxes (14 ms) is done on a worker thread.
## `--spike532-check` asks the old way too and compares.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spike532") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--spike532-check")
const WIDE := 4.0      # m: a box this wide along x is kept aside

## L.find_child(name, true, false)
static func named(L: Node, name: String) -> Node:
	var n: Node = null
	if ON:
		for at in ["", "Panic/", "Spread_yard/"]:
			n = L.get_node_or_null(at + name)
			if n != null: break
		if n != null and not CHECK: return n
	var f := L.find_child(name, true, false)
	if n != null: print("[spike532-check] %s: %s" % [name, "same" if n == f else "DIFFERENT"])
	return f if n == null else n

## the first of `boxes` (sorted by where they start on x) that starts at `x` or later
static func from(boxes: Array, x: float) -> int:
	var a := 0; var b := boxes.size()
	while a < b:
		var m := (a + b) >> 1
		if (boxes[m] as AABB).position.x < x: a = m + 1
		else: b = m
	return a
