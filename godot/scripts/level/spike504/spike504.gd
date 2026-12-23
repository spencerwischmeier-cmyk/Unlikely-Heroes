extends RefCounted
## spike504: freezes 6-26 s after every load (New Game, Continue, KO respawn), found with spike294's logger on a calm
## walk: one frame each at 2.5, 3, 6, 8, 20, 24 and 26 s. Each was a one-off look pass on a timer that searched the
## whole level (20-30k nodes) in that one frame. `--no-spike504` = the old way.
##   glow170      its three looks at every material (71-85 ms each on the cloud box)
##   sharp182     its second look for container skins (59 ms; the first, 1 s in, is left alone: the level is still building)
##   float177     the box list of its first look (53 ms)
##   mat362       the search of its late look (45 ms), then steps of time instead of 1,500 nodes
##   lights226    its three searches (30-38 ms each)
##   lightsrc356  its searches, then its lights a few at a time
## (snd148, vfx255 and windsnd365 had the same freeze: load501 slices those.) windsnd365 and wind225 also have the fix
## that lets flags and cloth sound after a Continue.
## The search is spread out; what a pass changes in the picture still changes in one frame, a few frames later.
## `--spike504-check` does the old search too, in the frame the new one ends, and prints any difference; `--spike504-log`
## prints how long each took.
const F := preload("res://scripts/level/flake265/flake265.gd")
const O838 := preload("res://scripts/level/o838/o838.gd")      # o838: the wait ends when the game closes
const O638 := preload("res://scripts/level/o638/o638.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-spike504")
static var CHECK := OS.get_cmdline_user_args().has("--spike504-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--spike504-log")
const O868 := preload("res://scripts/level/o868/o868.gd")
static var SLICE_US: int = O868.SLICE_US if O868.ON else 2000

static func due(t0: int) -> bool:
	return Time.get_ticks_usec() - t0 > SLICE_US

## L.find_children("*", cls, true, false) for each of `classes`, a few ms a frame: one array per class, in the same
## order, without what was freed meanwhile; what was added while it ran (pop222's shadow twins, streamed props: many on a
## busy box) comes last. Null when `owner` left the tree (stop, like a false from flake265's waits).
## `physics`: go on in physics frames (for passes that ask the physics space).
static func search(owner: Node, L: Node, classes: Array, physics := false, slice := SLICE_US) -> Variant:
	if O868.ON: return await O868.search(owner, L, classes, physics, slice)
	var out: Array = []
	for c in classes: out.append([])
	var was: Array = classes.map(func(c): return L.find_children("*", c, true, false)) if CHECK else []     # (what --no-spike504 would have got)
	var late: Array = []     # [node, ..] that entered the tree while this ran
	var tree := owner.get_tree()
	var seen := func(n: Node) -> void:
		for c in classes: if n.is_class(c): late.append(n); break
	tree.node_added.connect(seen)
	var done := await _walk(owner, L, classes, out, physics, slice)
	var left := [false]      # o638: something was taken out while the lists were being tidied
	if done and O638.ON:
		var out_of_tree := func(n: Node) -> void:
			if not left[0]: for c in classes: if n.is_class(c): left[0] = true; break
		tree.node_removed.connect(out_of_tree)
		for go in 4:
			left[0] = false
			done = await _tidy(owner, out, physics, slice)
			if not done or not left[0]: break
		tree.node_removed.disconnect(out_of_tree)
	tree.node_added.disconnect(seen)
	if not done: return null
	var tl := Time.get_ticks_usec()
	late = late.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and L.is_ancestor_of(n))
	var ids := {}
	for n in late: ids[n.get_instance_id()] = n     # (once each; the walk may have met it too)
	for i in out.size():
		if O638.ON and not left[0] and ids.size() <= 32:
			for id in ids:      # (few, and find() is the engine's own loop)
				var at: int = out[i].find(ids[id])
				if at >= 0: out[i].remove_at(at)
		else: out[i] = out[i].filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and not ids.has(n.get_instance_id()))
		for id in ids: if ids[id].is_class(classes[i]): out[i].append(ids[id])
	if O868.LOG: O868.lap("end %s (late %d, left %s)" % [_name(owner), ids.size(), left[0]] if Time.get_ticks_usec() - tl > 2000 else "end " + _name(owner), tl)
	if CHECK:
		for i in classes.size():
			same(owner, String(classes[i]), out[i], L.find_children("*", classes[i], true, false), ids.size())
			var a := {}
			for n in out[i]: a[n.get_instance_id()] = 1
			var gone: int = was[i].filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and not a.has(n.get_instance_id())).size()
			print("[spike504] check %s %s: the old way had %d, %d of them missing here" % [_name(owner), classes[i], was[i].size(), gone])
	return out

## o638: drops what was freed or taken out, a few ms a frame (17,000 entries took one long frame)
static func _tidy(owner: Node, out: Array, physics: bool, slice: int) -> bool:
	var t0 := Time.get_ticks_usec()
	for i in out.size():
		var keep: Array = []; var k := 0
		for n in out[i]:
			if is_instance_valid(n) and n.is_inside_tree(): keep.append(n)
			k += 1
			if k % 256 == 0 and Time.get_ticks_usec() - t0 > slice:
				if O868.LOG: O868.lap("tidy " + _name(owner), t0)
				if not await _next(owner, physics): return false
				t0 = Time.get_ticks_usec()
		out[i] = keep
	return true

static func _walk(owner: Node, L: Node, classes: Array, out: Array, physics: bool, slice: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var frames := 1; var worst := 0
	for a in L.get_children():
		if not is_instance_valid(a): continue
		_match(a, classes, out)
		for b in a.get_children():
			if not is_instance_valid(b): continue
			_match(b, classes, out)
			for i in classes.size(): out[i].append_array(b.find_children("*", classes[i], true, false))
			if Time.get_ticks_usec() - t0 > slice:
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				if O868.LOG: O868.lap("walk " + _name(owner), t0)
				if not await _next(owner, physics): return false
				if not is_instance_valid(L): return false
				frames += 1; t0 = Time.get_ticks_usec()
				if not is_instance_valid(a): break
	worst = maxi(worst, Time.get_ticks_usec() - t0)
	if LOG: print("[spike504] %s searched %s in %d frames, worst %.1f ms" % [_name(owner), classes, frames, worst / 1000.0])
	return true

## the next share's turn (o870: at most two of them in the frame after a long one)
static func _next(owner: Node, physics: bool) -> bool:
	return await preload("res://scripts/level/o870/o870.gd").share(owner) if physics else await O838.frame(owner)

static func _match(n: Node, classes: Array, out: Array) -> void:
	for i in classes.size(): if n.is_class(classes[i]): out[i].append(n)

static func _name(n: Node) -> String:
	return (n.get_script() as Script).resource_path.get_file().get_basename()

static func same(owner: Node, what: String, new: Array, old: Array, late := 0) -> void:
	if new == old: print("[spike504] check %s %s: same %d" % [_name(owner), what, new.size()]); return
	var a := {}; var b := {}
	for n in new: a[n.get_instance_id()] = n
	for n in old: b[n.get_instance_id()] = n
	var more: Array = new.filter(func(n): return not b.has(n.get_instance_id()))
	var less: Array = old.filter(func(n): return not a.has(n.get_instance_id()))
	if more.is_empty() and less.is_empty() and late > 0: print("[spike504] check %s %s: same %d, %d added meanwhile come last" % [_name(owner), what, new.size(), late]); return
	print("[spike504] check %s %s: DIFFERS %d / %d, extra %s, missing %s%s" % [_name(owner), what, new.size(), old.size(),
		more.slice(0, 4), less.slice(0, 4), ", order only" if more.is_empty() and less.is_empty() else ""])
