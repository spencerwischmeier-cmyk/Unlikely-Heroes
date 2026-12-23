extends RefCounted
## load501, load502 (`--no-load501` = the old way): searches of the whole level, a few ms a frame. A single find_children over the level
## took 0.02-0.04 s in one frame on the cloud box, and the passes in the first 40 s after Continue / New Game each did one or more.
static var ON := not OS.get_cmdline_user_args().has("--no-load501")
const SLICE_US := 4000

## `all(root, "Decal", node)`: root.find_children("*", "Decal", true, false), the same list in the same order, over several frames.
## `node` is who waits; null = it left the tree meanwhile. Used by decal358, look183, snd148, vfx255 and windsnd365
## (fix185 shares boot299's kept list instead).
static func all(root: Node, cls: String, node: Node, clock: Array = []) -> Variant:
	if not ON: return root.find_children("*", cls, true, false)
	if clock.is_empty(): clock.append(Time.get_ticks_usec())       # (one clock for the nested calls)
	var out: Array[Node] = []
	for c in root.get_children():
		if Time.get_ticks_usec() - int(clock[0]) > SLICE_US:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(node) or not is_instance_valid(root): return null
			clock[0] = Time.get_ticks_usec()
		if not is_instance_valid(c) or c.get_parent() != root: continue
		if c.is_class(cls): out.append(c)
		if c.get_child_count() > 100 or preload("res://scripts/level/o984/o984.gd").holds_level(c):      # (Main's child is the whole level)
			var sub: Variant = await all(c, cls, node, clock)
			if sub == null: return null
			out.append_array(sub)
		else: out.append_array(c.find_children("*", cls, true, false))
	return out

## The same for the two hit-point indexes (impactfx336, hitsurf381), which walk the level themselves, 0.04 s each: parents before
## children, in order. `look.call(n)`: 0 = leave out n and all under it, 1 = go on below, 2 = take n and go on below.
static func walk(root: Node, look: Callable, node: Node) -> Variant:
	var out: Array = []
	var todo: Array = [root]
	var t := Time.get_ticks_usec()
	while not todo.is_empty():
		if ON and Time.get_ticks_usec() - t > SLICE_US:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(node) or not is_instance_valid(root): return null
			t = Time.get_ticks_usec()
		var n: Variant = todo.pop_back()
		if not is_instance_valid(n) or not ((n as Node).is_inside_tree()): continue
		var r: int = look.call(n)
		if r == 0: continue
		if r == 2: out.append(n)
		var kids := (n as Node).get_children()
		kids.reverse(); todo.append_array(kids)
	return out
