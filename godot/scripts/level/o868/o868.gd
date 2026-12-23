extends RefCounted
## o868 (2026-12-23, `--no-o868` = off, PC only): the longest single steps of the searches that spike504, spike498 and
## first506 spread over frames.
##   SEARCH   spike504.search took a whole area (Roof Gardens, Market Terrace: 1,300-1,700 nodes) in one step, and dropped
##            what had gone or come meanwhile in one go. An area with many pieces is gone through piece by piece now, and what
##            goes while the lists are tidied is taken out by its id.
##   BIRDS    birds377 looked through the whole level for each of its systems that is not right under it, and took over all birds in one frame.
##   LIGHTS   lightsrc356 tested a light in one step (up to 84 rays); it waits between the rays now.
##   CAMERA   cam444's look at the start of the yard gate and pylon fights ran in 6 ms steps; it is short steps now, and one
##            look is done as Vesk walks in, before the fight.
##   PEOPLE   crowd123 gave up to 14 people their posture layer in one frame when Vesk came near a crowd.
## Same results in the same order. `--o868-log` prints every step over 2 ms and a summary per search, with or without the piece.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o868") and not Device.phone()
static var LOG: bool = OS.get_cmdline_user_args().has("--o868-log")
const F := preload("res://scripts/level/flake265/flake265.gd")
const O870 := preload("res://scripts/level/o870/o870.gd")      # o870, o897: with the other searches, out of one purse; o838: the wait ends when the game closes
const SLICE_US := 1300      # a step stops at the first piece past this
const FIRST_US := 1700      # cam444's look at a fight's start
const PEOPLE_US := 900
const MANY := 40            # a node with more children than this is gone through child by child
const DROP_US := 900        # looking up what vanished stops here, the rest goes on a frame later
const ROUNDS := 60
static var steps := {}      # name -> [steps, over 2 ms, worst usec, total usec]

## a step that began at t0 ends here
static func lap(what: String, t0: int) -> void:
	var us := Time.get_ticks_usec() - t0
	if steps.is_empty(): Engine.get_main_loop().root.tree_exiting.connect(summary)
	var s: Array = steps.get_or_add(what, [0, 0, 0, 0])
	s[0] += 1; s[2] = maxi(s[2], us); s[3] += us
	if us > 2000:
		s[1] += 1
		print("[o868] %s %.1f ms at frame %d" % [what, us / 1000.0, Engine.get_process_frames()])

static func summary() -> void:
	for k in steps: print("[o868] total %s: %d steps, %d over 2 ms, worst %.1f, sum %.0f ms" % [k, steps[k][0], steps[k][1], steps[k][2] / 1000.0, steps[k][3] / 1000.0])

# ------------------------------------------------------------------ the search
## spike504.search with every step cut (see there for what it gives)
static func search(owner: Node, L: Node, classes: Array, physics: bool, slice: int) -> Variant:
	var S = load("res://scripts/level/spike504/spike504.gd")
	var out: Array = []
	for c in classes: out.append([])
	var was: Array = classes.map(func(c): return L.find_children("*", c, true, false)) if S.CHECK else []
	var late: Array = []       # what entered the tree while this ran
	var late_id := {}          # their ids
	var gone := [{}, {}]       # ids that left the tree since the tidying began: not late when they left, late
	var tree := owner.get_tree()
	var came := func(n: Node) -> void:
		for c in classes:
			if n.is_class(c):
				late.append(n); late_id[n.get_instance_id()] = true
				break
	var went := func(n: Node) -> void:
		for c in classes:
			if n.is_class(c):
				var id := n.get_instance_id()
				gone[1 if late_id.has(id) else 0][id] = true
				break
	tree.node_added.connect(came)
	var who: String = S._name(owner)
	var st := {owner = owner, L = L, classes = classes, out = out, physics = physics, slice = slice, who = who, t0 = Time.get_ticks_usec(), frames = 1, worst = 0}
	var done := await _deep(st, L, 0)
	_step(st, "walk")
	if S.LOG: print("[spike504] %s searched %s in %d frames, worst %.1f ms" % [who, classes, st.frames, st.worst / 1000.0])
	var r := {}
	if done:
		tree.node_removed.connect(went)
		r = await _tidy(st, late, late_id)
		for go in ROUNDS:
			if r.is_empty() or not await _add_late(st, r, late): r = {}; break
			if Time.get_ticks_usec() - st.t0 > 300 and not await _wait(st, "tidy"): r = {}; break
			_drop(st, r, gone)
			if gone[0].size() + gone[1].size() == 0 and late.size() - r.j <= 16: break
		tree.node_removed.disconnect(went)
	tree.node_added.disconnect(came)
	if r.is_empty(): return null
	# (no wait from here on: the last few that came)
	while r.j < late.size(): _late_one(st, r, late)
	for i in classes.size(): (r.main[i] as Array).append_array(r.tail[i])
	_step(st, "end")
	if S.CHECK:
		for i in classes.size():
			S.same(owner, String(classes[i]), r.main[i], L.find_children("*", classes[i], true, false), late_id.size())
			var a := {}
			for n in r.main[i]: a[n.get_instance_id()] = 1
			if a.size() != r.main[i].size(): print("[spike504] check %s %s: DIFFERS, %d are in it twice" % [who, classes[i], r.main[i].size() - a.size()])
			var lost: int = was[i].filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and not a.has(n.get_instance_id())).size()
			print("[spike504] check %s %s: the old way had %d, %d of them missing here" % [who, classes[i], was[i].size(), lost])
	return r.main

static func _step(st: Dictionary, what: String) -> void:
	st.worst = maxi(st.worst, Time.get_ticks_usec() - st.t0)
	if LOG: lap(what + " " + st.who, st.t0)

static func _wait(st: Dictionary, what: String) -> bool:
	_step(st, what)
	if not await O870.frame(st.owner, st.physics) or not is_instance_valid(st.L): return false
	st.t0 = Time.get_ticks_usec(); st.frames += 1
	return true

## everything below n in the engine's order: a node's children one by one for the level, its areas and every crowded node
static func _deep(st: Dictionary, n: Node, depth: int) -> bool:
	for c in n.get_children():
		if not is_instance_valid(c): continue
		for i in st.classes.size(): if c.is_class(st.classes[i]): st.out[i].append(c)
		var k: int = c.get_child_count()
		if depth == 0 or k > MANY:
			if not await _deep(st, c, depth + 1): return false
		elif k > 0:
			for i in st.classes.size(): st.out[i].append_array(c.find_children("*", st.classes[i], true, false))
		if Time.get_ticks_usec() - st.t0 > st.slice and not await _wait(st, "walk"): return false
	return true

## the lists without what is gone or came late. {} = stop
static func _tidy(st: Dictionary, late: Array, late_id: Dictionary) -> Dictionary:
	var r := {main = [], main_id = [], tail = [], tail_id = [], had = {}, j = 0}
	for i in st.out.size():
		var keep: Array = []; var ids := PackedInt64Array(); var k := 0
		for n in st.out[i]:
			if is_instance_valid(n) and n.is_inside_tree():
				var id: int = n.get_instance_id()
				if not late_id.has(id): keep.append(n); ids.append(id)
			k += 1
			if k % 64 == 0 and Time.get_ticks_usec() - st.t0 > st.slice and not await _wait(st, "tidy"): return {}
		st.out[i] = []
		r.main.append(keep); r.main_id.append(ids); r.tail.append([]); r.tail_id.append(PackedInt64Array())
	return r

## what came late, in a list of its own (each once, in the order it came)
static func _add_late(st: Dictionary, r: Dictionary, late: Array) -> bool:
	while r.j < late.size():
		_late_one(st, r, late)
		if r.j % 16 == 0 and Time.get_ticks_usec() - st.t0 > st.slice and not await _wait(st, "tidy"): return false
	return true

static func _late_one(st: Dictionary, r: Dictionary, late: Array) -> void:
	var n = late[r.j]
	r.j += 1
	if not is_instance_valid(n) or not n.is_inside_tree() or not st.L.is_ancestor_of(n) or r.had.has(n.get_instance_id()): return
	var id: int = n.get_instance_id()
	r.had[id] = true
	for i in st.classes.size(): if n.is_class(st.classes[i]): r.tail[i].append(n); r.tail_id[i].append(id)

## takes what left the tree out of the lists by its id, as many as fit in a step (the rest stays in `gone` for the next)
static func _drop(st: Dictionary, r: Dictionary, gone: Array) -> void:
	for late in 2:
		var ids: Array = (gone[late] as Dictionary).keys()
		var lists: Array = r.tail if late else r.main
		var list_ids: Array = r.tail_id if late else r.main_id
		var at: Array = lists.map(func(_l): return [])
		for id in ids:
			if Time.get_ticks_usec() - st.t0 > DROP_US: break
			gone[late].erase(id)
			var back := false
			for i in lists.size():
				var p: int = (list_ids[i] as PackedInt64Array).find(id)
				if p < 0: continue
				var n = lists[i][p]
				back = late == 1 and is_instance_valid(n) and n.is_inside_tree() and st.L.is_ancestor_of(n)     # (left and came back: it is in the right list)
				if not back: at[i].append(p)
			if late and not back: r.had.erase(id)
		for i in lists.size():
			if at[i].is_empty(): continue
			lists[i] = _without(lists[i], at[i])
			var pk := PackedInt64Array(); var from := 0
			for p in at[i]: pk.append_array((list_ids[i] as PackedInt64Array).slice(from, p)); from = p + 1
			pk.append_array((list_ids[i] as PackedInt64Array).slice(from)); list_ids[i] = pk

## the list without the entries at these places (sorts `at`), from whole stretches: the lists have up to 17,000 entries
static func _without(list: Array, at: Array) -> Array:
	at.sort()
	var res: Array = []; var from := 0
	for p in at: res.append_array(list.slice(from, p)); from = p + 1
	res.append_array(list.slice(from))
	return res

# ------------------------------------------------------------------ one node by name
## birds377_src.node, a little a frame
static func node(owner: Node, L: Node, nm: String) -> Node:
	if L == null: return null
	var n := L.get_node_or_null(nm)
	if n != null: return n
	var t0 := Time.get_ticks_usec()
	for a in L.get_children():
		if not is_instance_valid(a): continue
		if a.name == nm: return a
		for b in a.get_children():
			if not is_instance_valid(b): continue
			if b.name == nm: return b
			var f: Node = b.find_child(nm, true, false)
			if f != null: return f
			if Time.get_ticks_usec() - t0 > SLICE_US:
				if LOG: lap("birds", t0)
				if not await O870.frame(owner) or not is_instance_valid(L): return null
				t0 = Time.get_ticks_usec()
				if not is_instance_valid(a): break
	if LOG: lap("birds", t0)
	return null
