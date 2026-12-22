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
static var ON := not OS.get_cmdline_user_args().has("--no-spike504")
static var CHECK := OS.get_cmdline_user_args().has("--spike504-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--spike504-log")
const SLICE_US := 2000

static func due(t0: int) -> bool:
	return Time.get_ticks_usec() - t0 > SLICE_US

## L.find_children("*", cls, true, false) for each of `classes`, a few ms a frame: one array per class, in the same
## order, without what was freed meanwhile. Null when `owner` left the tree (stop, like a false from flake265's waits).
## `physics`: go on in physics frames (for passes that ask the physics space).
static func search(owner: Node, L: Node, classes: Array, physics := false) -> Variant:
	var out: Array = []
	for c in classes: out.append([])
	var t0 := Time.get_ticks_usec()
	var frames := 1; var worst := 0
	for a in L.get_children():
		if not is_instance_valid(a): continue
		_match(a, classes, out)
		for b in a.get_children():
			if not is_instance_valid(b): continue
			_match(b, classes, out)
			for i in classes.size(): out[i].append_array(b.find_children("*", classes[i], true, false))
			if due(t0):
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				if not await F.frame(owner, physics): return null
				if not is_instance_valid(L): return null
				frames += 1; t0 = Time.get_ticks_usec()
				if not is_instance_valid(a): break
	for i in out.size(): out[i] = out[i].filter(func(n): return is_instance_valid(n) and n.is_inside_tree())
	worst = maxi(worst, Time.get_ticks_usec() - t0)
	if LOG: print("[spike504] %s searched %s in %d frames, worst %.1f ms" % [_name(owner), classes, frames, worst / 1000.0])
	if CHECK:
		for i in classes.size(): same(owner, String(classes[i]), out[i], L.find_children("*", classes[i], true, false))
	return out

static func _match(n: Node, classes: Array, out: Array) -> void:
	for i in classes.size(): if n.is_class(classes[i]): out[i].append(n)

static func _name(n: Node) -> String:
	return (n.get_script() as Script).resource_path.get_file().get_basename()

static func same(owner: Node, what: String, new: Array, old: Array) -> void:
	if new == old: print("[spike504] check %s %s: same %d" % [_name(owner), what, new.size()]); return
	var a := {}; var b := {}
	for n in new: a[n.get_instance_id()] = n
	for n in old: b[n.get_instance_id()] = n
	var more: Array = new.filter(func(n): return not b.has(n.get_instance_id()))
	var less: Array = old.filter(func(n): return not a.has(n.get_instance_id()))
	print("[spike504] check %s %s: DIFFERS %d / %d, extra %s, missing %s%s" % [_name(owner), what, new.size(), old.size(),
		more.slice(0, 4), less.slice(0, 4), ", order only" if more.is_empty() and less.is_empty() else ""])
