extends RefCounted
## spike531 (2026-12-22): the one-frame stalls still left with the night's batches together. PC, `--no-spike531`.
##   cam497, look272   each made its index of the dressing's multimesh pieces in the frame the camera first hid something (50-57 ms
##            on the cloud box for the two). They are now made a slice a frame from the start of the level. Multimeshes that come
##            in later, or whose pieces a later pass moves, are read (again) every AGAIN; what is still missing when an index is
##            needed is done there and then, so it holds what one made at that moment would.
##   lines210  the first voice line after a load looked for the cutscene player by name through every node there is (18-22 ms).
##            It is a child of the main scene (main.gd _install_systems), so that is asked first.
## `--spike531-check` compares the indexes with ones made in one go at that moment, and the cutscene player with the search's.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spike531") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--spike531-check")
const SLICE := 700      # us a frame
const EVERY := 32       # pieces between two looks at the clock

## an index of multimesh pieces in the making: cell -> [[multimesh node, i, xf, box]]
class Index extends RefCounted:
	const AGAIN := 3000     # ms
	var idx := {}
	var late := 0           # multimeshes left for the last moment
	var _done := {}         # multimesh node id -> its transforms when read
	var _wait := 0
	var _q: Array = []      # multimesh nodes to read
	var _i := 0             # the next piece of the last of them

	## one frame's worth; `roots` have the multimeshes as children, `add` is the owner's own rule for one stretch of pieces
	func step(roots: Array, add: Callable) -> void:
		if _q.is_empty():
			if Time.get_ticks_msec() < _wait: return
			_wait = Time.get_ticks_msec() + AGAIN
			_look(roots)
			return
		_read(Time.get_ticks_usec() + SLICE, add)

	## it is needed now: the rest of it at once
	func finish(roots: Array, add: Callable) -> Dictionary:
		_read(-1, add)
		_look(roots); late = _q.size()
		_read(-1, add)
		return idx

	static func _xforms(mi: MultiMeshInstance3D) -> Variant:
		var xs = mi.get_meta("xforms") if mi.has_meta("xforms") else null
		return (xs as Array).duplicate() if xs is Array else mi.multimesh.buffer

	## which multimeshes are new, changed or gone since they were read
	func _look(roots: Array) -> void:
		var gone := _done.duplicate()
		var old := false
		for r in roots:
			if not is_instance_valid(r): continue
			for mi in r.get_children():
				if not (mi is MultiMeshInstance3D) or mi.multimesh == null or mi.multimesh.mesh == null: continue
				var id: int = mi.get_instance_id()
				if _done.has(id):
					if _same(_done[id], mi): gone.erase(id); continue
					old = true
				_q.append(mi)
		if not old and gone.is_empty(): return
		for id in gone: _done.erase(id)
		for k in idx.keys():
			var a: Array = idx[k]
			var keep := a.filter(func(e): return is_instance_valid(e[0]) and not gone.has(e[0].get_instance_id()))
			if keep.is_empty(): idx.erase(k)
			elif keep.size() < a.size(): idx[k] = keep

	static func _same(was: Variant, mi: MultiMeshInstance3D) -> bool:
		var xs = mi.get_meta("xforms") if mi.has_meta("xforms") else null
		if xs is Array: return was is Array and was == xs
		return was is PackedFloat32Array and was == mi.multimesh.buffer

	func _read(end: int, add: Callable) -> void:
		while not _q.is_empty():
			var mi = _q[-1]
			if is_instance_valid(mi) and mi.multimesh != null and mi.multimesh.mesh != null:
				if _i == 0: _done[mi.get_instance_id()] = _xforms(mi)
				var c: int = mi.multimesh.instance_count
				while _i < c:
					var to := mini(_i + EVERY, c)
					add.call(idx, mi, _i, to)
					_i = to
					if end >= 0 and Time.get_ticks_usec() >= end: return
			_q.pop_back(); _i = 0

## the children of a level whose names begin with one of `names`: asking all of them takes 15 ms, so it is done a slice a frame,
## and the ones that come in after are noted as they come
class Roots extends RefCounted:
	var level := 0
	var out: Array = []
	var _names: Array
	var _kids: Array

	func _init(L: Node, names: Array) -> void:
		level = L.get_instance_id(); _names = names; _kids = L.get_children()
		L.child_entered_tree.connect(_came)

	func _came(n: Node) -> void: _kids.append(n)

	func step(end: int) -> bool:
		while not _kids.is_empty():
			var n = _kids.pop_back()
			if is_instance_valid(n):
				var nm := String(n.name)
				for w in _names: if nm.begins_with(w) and not out.has(n): out.append(n); break
			if end >= 0 and Time.get_ticks_usec() >= end: return false
		return true

	## all of them, now
	func all(L: Node) -> Array:
		step(-1)
		return out.filter(func(n): return is_instance_valid(n) and n.get_parent() == L)

static func check(who: String, a: Dictionary, b: Dictionary, late: int) -> void:
	var same := a.size() == b.size()
	var n := 0
	for k in b:
		n += (b[k] as Array).size()
		if not a.has(k): same = false; continue
		var x: Array = (a[k] as Array).map(func(e): return str(e)); var y: Array = (b[k] as Array).map(func(e): return str(e))
		x.sort(); y.sort()
		if x != y: same = false
	print("[spike531-check] %s index %s: %d pieces, %d cells, %d multimeshes at the last moment" % [who, "same" if same else "DIFFERENT", n, b.size(), late])

## a gameplay system by its node name: main's own child, else the search through everything as before
static func system(tree: SceneTree, name: String) -> Node:
	var n: Node = null
	if ON:
		for top in tree.root.get_children():
			n = top.get_node_or_null(name)
			if n != null: break
	if n != null and not CHECK: return n
	var f := tree.root.find_child(name, true, false)
	if n != null: print("[spike531-check] %s found: %s" % [name, "same" if n == f else "DIFFERENT"])
	return f if n == null else n
