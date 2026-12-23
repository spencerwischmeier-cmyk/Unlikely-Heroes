extends RefCounted
## o953 (`--no-o953` = off): cam495 looks through the whole level four times, 5 s and more after a load (loose props, small groups, solid bodies,
## groups again): each was one step of 17 to 19 ms while he already runs about. Which piece goes with which depends on the order it meets
## them in, so list() gives exactly what find_children() would have given when it began, in the same order, a slice of time a frame.
## What joins the level meanwhile is left out, as it was then. `--o953-check` compares each list with the old one, `--o953-log` prints the times.
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
static var CHECK := OS.get_cmdline_user_args().has("--o953-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--o953-log")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o953") and H241.ON
static var TWICE := OS.get_cmdline_user_args().has("--o953-twice")
const SLICE_US := 2000
const DEEP := 3               # below this many steps from the level the engine looks in one go (small branches)

## L.find_children("*", cls, true, false). Empty when the level was left meanwhile (the callers look for that themselves).
static func list(L: Node, cls: String) -> Array:
	var t0 := Time.get_ticks_usec()
	if not ON:
		var all := L.find_children("*", cls, true, false)
		if LOG: print("[o953] %s: %d in one step of %.1f ms" % [cls, all.size(), (Time.get_ticks_usec() - t0) / 1000.0])
		return all
	var was: Array = []
	if CHECK: was = L.find_children("*", cls, true, false)
	t0 = Time.get_ticks_usec()
	var tree := L.get_tree(); var moved := {}      # what came or went meanwhile: true when it was new
	var in_ := func(n: Node) -> void: if n.is_class(cls) and not moved.has(n.get_instance_id()): moved[n.get_instance_id()] = true
	var out_ := func(n: Node) -> void: if n.is_class(cls) and not moved.has(n.get_instance_id()): moved[n.get_instance_id()] = false
	tree.node_added.connect(in_); tree.node_removed.connect(out_)
	var out: Array = []; var frames := 1; var worst := 0; var left := false
	var stack: Array = [L]; var deep: Array[int] = [0]      # still to look at, the next one last
	while not stack.is_empty():
		var n = stack.pop_back(); var d: int = deep.pop_back()
		if not is_instance_valid(n): continue
		if d > 0 and n.is_class(cls): out.append(n)
		if d < DEEP:
			var kids: Array = n.get_children()
			for i in range(kids.size() - 1, -1, -1): stack.append(kids[i]); deep.append(d + 1)
		elif n.get_child_count() > 0: out.append_array(n.find_children("*", cls, true, false))
		if Time.get_ticks_usec() - t0 > SLICE_US:
			worst = maxi(worst, Time.get_ticks_usec() - t0)
			await tree.process_frame
			if not is_instance_valid(L) or not L.is_inside_tree(): left = true; break
			frames += 1; t0 = Time.get_ticks_usec()
	tree.node_added.disconnect(in_); tree.node_removed.disconnect(out_)
	if left: return []
	if not moved.is_empty():
		var ids := {}; var kept: Array = []; var k := 0
		for n in out:
			k += 1
			if k % 256 == 0 and Time.get_ticks_usec() - t0 > SLICE_US:
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				await tree.process_frame
				if not is_instance_valid(L) or not L.is_inside_tree(): return []
				frames += 1; t0 = Time.get_ticks_usec()
			if not is_instance_valid(n): continue
			var id: int = n.get_instance_id()
			if moved.has(id):
				if moved[id] or ids.has(id): continue      # new; or put somewhere else and met twice
				ids[id] = true
			kept.append(n)
		out = kept
	worst = maxi(worst, Time.get_ticks_usec() - t0)
	if LOG: print("[o953] %s: %d in %d frames, longest step %.1f ms; %d came or went meanwhile" % [cls, out.size(), frames, worst / 1000.0, moved.size()])
	if CHECK:
		var ok := func(n) -> bool: return is_instance_valid(n) and not moved.has(n.get_instance_id())
		print("[o953] check %s: %s" % [cls, "same, same order" if out.filter(ok) == was.filter(ok) else "DIFFERS"])
	return out

## (dev, `--o953-twice`) 40 s after cam495's look, with the game paused: the whole look again the new way, the old way and the
## new way, and every group compared piece by piece (which node, which copy, box, cell, order), and the bodies the boom may pass
static func twice(L: Node, units, id: int) -> void:
	await L.get_tree().create_timer(40.0).timeout
	L.get_tree().paused = true
	var c220 := preload("res://scripts/level/cam220/cam220.gd")
	var got: Array = []; var was: Array = c220._units.duplicate()
	for on in [true, false, true]:
		ON = on; c220._units = was.duplicate()
		units._cells = {}; units.count = 0; units.STALLS.reset()
		await units._scan(L, id)
		var all: Array = []
		for k in units._cells: for u in units._cells[k]: all.append(_line(u, k))
		for u in units.STALLS.units: all.append(_line(u, "stall"))
		for b in units.STALLS.bodies: all.append(str(b))
		all.append("cam220 %s" % [c220._units.map(func(u): return u.name)])
		got.append(all)
	for p in [[0, 1, "new and old"], [1, 2, "old and new"]]:
		var a: Array = got[p[0]]; var b: Array = got[p[1]]
		var other: Array = range(a.size()).filter(func(k): return k >= b.size() or a[k] != b[k])
		print("[o953] twice: %s, %d lines and %d, %d differ" % [p[2], a.size(), b.size(), other.size()])
		for k in other.slice(0, 5): print("[o953]    %s\n[o953] <> %s" % [a[k].left(400), b[k].left(400) if k < b.size() else ""])
	print("[o953] twice: %d groups, %d stalls, %d bodies" % [units.count, units.STALLS.units.size(), units.STALLS.bodies.size()])
	L.get_tree().paused = false

static func _line(u: Dictionary, k) -> String:
	return "%s %s %s %s %s" % [k, u.name, u.box, u.ms.map(func(m): return m.get_instance_id() if is_instance_valid(m) else 0), u.get("mm", []).map(func(e): return "%d:%d" % [e.n.get_instance_id(), e.i])]
