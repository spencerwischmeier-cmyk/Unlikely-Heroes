extends RefCounted
## f1037 (`--no-f1037` = as before): the level after a Continue at all 15 story steps, compared with the level built with the save known.
##   VAULT   Once the bank's vault was open, its wheel, the bar and the two clamps hung in the empty doorway, in play as after a Continue.
##           cam254 moves the loose meshes that draw a prop-sized body under that body, so that the camera can hide them with it. The
##           vault's wheel left its leaf and the bar left its lock that way, and neither swung or went away any more. cam254 now notes what
##           it took and from where (took()), and the lock gets its pieces back before it opens (home()).
##   MOVERS  The same had happened to the four jet flames of the hauler parked in the junkyard (put out when it was built, they lay flat in its nozzles), to a mast sprocket (still drawn
##           after it was taken, standing still before) and to parts of the turning things on the mast, two robot arms and the two banners by the bank (they stood still). A piece
##           whose old parent moves, is hidden or goes now follows it (watch()): a few parents are looked at each frame. The body it was
##           moved under keeps an empty handle, so the camera still hides the piece with the prop (g659's company).
##   LUNCH   The two crew bots on their break flee with their lunch box, and a save that has seen it was to have no box. It looked at the save
##           as the level was built, behind the title, on blank data. story_beats.gd now clears seen beats when the save has been read.
##   ERRORS  Two engine errors on such a Continue: an effect made and freed within one frame was handed to a deferred call (later()).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1037")
const G659 := preload("res://scripts/level/g659/g659.gd")
const PER_FRAME := 6
static var log_on: bool = OS.get_cmdline_user_args().has("--f1037-log")
static var _took: Array = []      # { p: id of the node the pieces hung under, at: where that stood, ms: [mesh ids] } (ids, never nodes)
static var _i := 0

static func begin() -> void:
	_took.clear(); _i = 0

## cam254 is about to move `m` out from under its parent
static func took(m: Node3D) -> void:
	var p := m.get_parent() as Node3D
	if not ON or p == null or p == Game.level: return
	if _took.is_empty() or _took.back().p != p.get_instance_id():
		for k in _took.size():
			if _took[k].p == p.get_instance_id(): (_took[k].ms as Array).append(m.get_instance_id()); return
		_took.append({ p = p.get_instance_id(), at = p.global_transform, ms = [] })
	(_took.back().ms as Array).append(m.get_instance_id())

## everything taken out from under `nodes` hangs there again, as it did when it was built
static func home(nodes: Array) -> void:
	if not ON: return
	for k in range(_took.size() - 1, -1, -1):
		var p := instance_from_id(_took[k].p) as Node3D
		if p and nodes.any(func(n): return is_instance_valid(n) and (n == p or (n as Node).is_ancestor_of(p))): _back(k, p)

static func _back(k: int, p: Node3D) -> void:
	var by_body := {}      # body id -> its pieces
	var inv: Transform3D = (_took[k].at as Transform3D).affine_inverse()
	for e in _took[k].ms:
		var m := instance_from_id(e) as Node3D
		if m == null or not m.is_inside_tree(): continue
		var place := inv * m.global_transform     # (as it stands by the parent's old place: another pass may have nudged it since)
		var b := m.get_parent()
		if b:
			if not by_body.has(b.get_instance_id()): by_body[b.get_instance_id()] = []
			(by_body[b.get_instance_id()] as Array).append(m)
			b.remove_child(m)
		p.add_child(m); m.transform = place
	for id in by_body:
		var h := MeshInstance3D.new(); h.mesh = ArrayMesh.new(); h.name = "F1037Handle"
		(instance_from_id(id) as Node).add_child(h)
		G659.with(h, by_body[id])
	if log_on: print("[f1037] %d pieces back under %s" % [(_took[k].ms as Array).size(), p.get_path()])
	_took.remove_at(k)

## each frame (cam254): the next few parents
static func watch() -> void:
	for n in mini(PER_FRAME, _took.size()):
		_i += 1
		if _i >= _took.size(): _i = 0
		if _took.is_empty(): return
		var why := _astray(_took[_i])
		if why == "": continue
		if log_on: print("[f1037] at %.1f s: parent %s" % [Time.get_ticks_msec() * 0.001, why])
		if why != "gone": _back(_i, instance_from_id(_took[_i].p) as Node3D); continue
		if log_on: print("[f1037] %d pieces gone with their parent" % (_took[_i].ms as Array).size())
		for e in _took[_i].ms:
			var m := instance_from_id(e) as Node3D
			if m: m.queue_free()
		_took.remove_at(_i)

static func _astray(t: Dictionary) -> String:
	var p := instance_from_id(t.p) as Node3D
	if p == null or p.is_queued_for_deletion(): return "gone"
	if not p.is_inside_tree(): return ""
	if not p.is_visible_in_tree(): return "hidden"
	var was: Transform3D = t.at
	var now := p.global_transform
	return "moved" if now.origin.distance_squared_to(was.origin) > 0.0004 or now.basis.x.distance_squared_to(was.basis.x) > 0.0001 \
			or now.basis.y.distance_squared_to(was.basis.y) > 0.0001 else ""

## for tests: [why, first mesh, parent or null] of every group that is astray now
static func strays() -> Array:
	var out: Array = []
	for t in _took:
		var why := _astray(t)
		if why != "": out.append([why, instance_from_id(t.ms[0]), instance_from_id(t.p)])
	return out

## what.call_deferred(n), unless `n` is gone by then
static func later(what: Callable, n: Node) -> void:
	if ON: _late.call_deferred(what, n.get_instance_id())
	else: what.call_deferred(n)

static func _late(what: Callable, id: int) -> void:
	var n := instance_from_id(id)
	if n and what.is_valid(): what.call(n)
