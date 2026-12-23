extends RefCounted
## o1023 (2026-12-23): the longest physics ticks met in fights, cut into short ones. PC only; `--no-o1023` = as before.
##  litter  calm172's one-time tidy-up of the litter near the route ran in a single tick 25 s into the level, 20 ms and more.
##          It now works SLICE_US at a time over the next ticks. Same rule, same pieces.
##  shadows draw506 looks at the shader text of every placed prop's material before it joins their shadows, 15 to 20 ms in one
##          tick about 22 s into every level. The texts are now looked at beforehand, SLICE_US at a time.
##  wave    a wave's bots were all built in the tick the wave began. The first still is, the others follow one a tick, in the
##          same order, on the same marks and round the same ring (story.gd keeps them in `due`).
##  shapes  the repair cell's and the ammo cap's shapes were worked out when the first one dropped, in the middle of a kill.
##          They are made shortly after the level starts, one a tick.
## `--o1023-log` prints what was removed and what each part took.
const Device := preload("res://scripts/device.gd")
const P505 := preload("res://scripts/level/pick505/pick505.gd")
const B299 := preload("res://scripts/level/boot299/boot299.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const O838 := preload("res://scripts/level/o838/o838.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1023") and Device.tier() == "pc"
static var LOG: bool = OS.get_cmdline_user_args().has("--o1023-log")

const SLICE_US := 600
const WARM_AFTER := 60       # ticks after the story starts

## The time one tick may still spend.
class Purse extends RefCounted:
	var owner: Node
	var t0 := Time.get_ticks_usec()
	var ticks := 1
	var worst := 0
	func _init(n: Node) -> void: owner = n
	func spent() -> bool: return Time.get_ticks_usec() - t0 > SLICE_US
	## on to the next tick; false when the owner has left the tree
	func next() -> bool:
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		var on: bool = await O838.frame(owner, true)
		t0 = Time.get_ticks_usec(); ticks += 1
		return on

## calm172._thin() in slices; `c` is the calm172 node.
static func thin(c: Node) -> void:
	var purse := Purse.new(c)
	var level: Node3D = c._L
	var loose: Array = []
	var big := PackedVector3Array()
	var wrecks: Array = []
	for k in (B299.kept(level, "chaos") if B299.ON else level.find_children("Chaos_*", "Node3D", true, false)).duplicate():
		if not is_instance_valid(k) or not k is MultiMeshInstance3D: continue      # (freed while this waited)
		var mmi := k as MultiMeshInstance3D
		var kind := String(mmi.name).trim_prefix("Chaos_")
		if mmi.multimesh == null or not (kind in c.LOOSE or kind in c.BIG or kind == "stall_wreck"): continue
		var xfs: Array = mmi.get_meta("xfs", [])
		var world := mmi.global_transform
		for i in mini(xfs.size(), mmi.multimesh.instance_count):
			if purse.spent():
				if not await purse.next(): return
				if not is_instance_valid(mmi): break
			var xf: Transform3D = xfs[i]
			if xf.basis.get_scale().x < 0.01: continue   # already gone
			var o := world * xf.origin
			var d: float = c._route_dist(o).x
			if d > c.NEAR + 1.0: continue
			if kind == "stall_wreck":
				if d <= c.WRECK_LINE: wrecks.append({ mmi = mmi, i = i, pos = o })
				else: big.append(o)
			elif kind in c.BIG: big.append(o)
			elif d <= c.NEAR: loose.append({ kind = kind, pos = o, d = d, mmi = mmi, i = i })
	for from in [["React44", "knock"], ["React71", "knock"], ["React73", "pot"]]:
		var sys := level.get_node_or_null(from[0])
		if sys == null: continue
		for it: Dictionary in (sys.items as Array).duplicate():
			if purse.spent() and not await purse.next(): return
			if not is_instance_valid(sys): break
			if String(it.get("kind", "")) != from[1] or not is_instance_valid(it.node): continue
			var o: Vector3 = (it.node as Node3D).global_position
			var d: float = c._route_dist(o).x
			if d <= c.NEAR: loose.append({ kind = from[1], pos = o, d = d, sys = sys, item = it })
	var gone: Array = wrecks.duplicate()

	# overlap: other litter within 1 m, or a set piece within 1.8 m
	var at := PackedVector3Array()
	for a in loose: at.append(a.pos)
	for i in loose.size():
		if purse.spent() and not await purse.next(): return
		var here := at[i]
		var ov := 0
		for j in at.size(): if j != i and here.distance_to(at[j]) < 1.0: ov += 1
		for p in big: if here.distance_to(p) < 1.8: ov += 1
		loose[i].score = ov * 2.0 + (1.0 - loose[i].d / c.NEAR)
	loose.sort_custom(func(x, y): return x.score > y.score)
	var lug_total := 0
	for a in loose: if a.kind in c.LUGGAGE: lug_total += 1
	var lug_cap := int(floor(lug_total * c.KEEP_STORY))
	var want := wrecks.size() + int(ceil(loose.size() * 0.5))
	var lug_removed := 0
	for a in loose:
		if gone.size() >= want: break
		if a.kind in c.LUGGAGE:
			if lug_removed >= lug_cap: continue
			lug_removed += 1
		gone.append(a)
	for a: Dictionary in gone:
		if purse.spent() and not await purse.next(): return
		if is_instance_valid(a.get("mmi", a.get("sys"))): c._gone(a)
	purse.worst = maxi(purse.worst, Time.get_ticks_usec() - purse.t0)
	if c._log or LOG:
		print("[calm172] litter near the route: ", loose.size(), " loose pieces, removed ", gone.size() - wrecks.size(), " (luggage ", lug_removed, "/", lug_total, "), stalls removed ", wrecks.size())
	if LOG: print("[o1023] litter: ", purse.ticks, " ticks, longest ", purse.worst, " us, ", places(gone))

## The removed places as one number, to compare with calm172's own pass.
static func places(gone: Array) -> String:
	var at := gone.map(func(a): return str((a.pos as Vector3).snapped(Vector3.ONE * 0.01)))
	at.sort()
	return "places %d" % hash(at)

## The shapes of the drops, one a tick; `n` is a node of the running level.
static func warm(n: Node) -> void:
	if not P505.ON: return
	for i in WARM_AFTER: if not await O838.frame(n, true): return
	var make: Array[Callable] = [P505.cell, _frame, P505.nut, P505.ammo, P505.ammo_caps]
	for f in make:
		var t := Time.get_ticks_usec()
		f.call()
		if LOG: print("[o1023] shape ", f.get_method(), " ", Time.get_ticks_usec() - t, " us")
		if not await O838.frame(n, true): return

static func _frame() -> void:
	var mi := MeshInstance3D.new()
	P505.cell_frame(mi)
	mi.free()

static var _codes := {}                    # shader text -> D498.plain_code() of it, only while draw506 plans
static var _texts := PackedStringArray()   # texts still to look at
static var _listed := false

static func code(text: String) -> int:
	if not _codes.has(text): _codes[text] = D498.plain_code(text)
	return _codes[text]

## True once the shaders on the placed batches `adds` (instance ids) are all looked at; a few more every call.
static func codes_ready(adds: Array[int]) -> bool:
	if not _listed:
		_listed = true
		var seen := {}
		for id in adds:
			var g := instance_from_id(id) as MultiMeshInstance3D
			if g == null or g.multimesh == null or g.multimesh.mesh == null or seen.has(g.multimesh.mesh): continue
			var m := g.multimesh.mesh
			seen[m] = true
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as ShaderMaterial
				if mat == null or mat.shader == null or seen.has(mat.shader): continue
				seen[mat.shader] = true
				_texts.append(mat.shader.code)
		return false
	var t0 := Time.get_ticks_usec()
	while not _texts.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US:
		code(_texts[-1])
		_texts.remove_at(_texts.size() - 1)
	return _texts.is_empty()

static func codes_done() -> void:
	_codes.clear(); _texts.clear(); _listed = false
