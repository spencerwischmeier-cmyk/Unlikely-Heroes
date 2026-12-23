extends Node
## o734 logger (`--o734-log`, `--o734-wait=<s>` game time, default 40; quits when done; `--o734-list` prints every body).
## 1) census: collision bodies and shapes of the level by area and kind.
## 2) prices the Jolt step and the usual space queries with the level's still bodies in four arrangements, switched on the
##    physics server only (no node is touched), one second each, in turn:
##      asis    as the level builds them
##      merged  every still body's shapes packed into one body per 16 m cell and layer (what merging could give at best)
##      near    only the still bodies within 40 m of Vesk are in the space
##      none    no still body but those within 6 m (the floor under him)
## "merged" makes cam146 and others print errors (they know bodies by RID): that is the finding, not a fault of the level.
## Run with --fixed-fps 60 --no-audio-guard (two ticks a frame, the gap between them holds the step).
const MODES := ["asis", "merged", "near", "none"]
const RECTS := {     # (area_mood.gd's areas)
	"junkyard": Rect2(-54, 84, 108, 124), "yard_site": Rect2(-62, -116, 92, 46), "arena": Rect2(-30, -190, 60, 74), "market": Rect2(-111, 20, 54, 35), "gardens": Rect2(-96, -74, 52, 80), "viaduct": Rect2(-7, 46, 14, 47), "lantern_bridge": Rect2(-58, 28, 34, 10), "docks": Rect2(57, -48, 51, 94), "mast": Rect2(0, -74, 56, 40), "cableway": Rect2(-31, -57, 37, 21), "balloon_line": Rect2(35, -49, 28, 22), "freight gangway": Rect2(23, 25, 34, 10)}
var wait := 40.0
var rounds := 10
var t := 0.0
var _last_us := 0; var _last_fr := -1; var _q_us := 0; var _pause := false; var _tick := 0
var _mode := 0; var _round := -1; var _in := 0
var steps := {}          # mode -> gaps with the step
var paused := {}         # mode -> gaps with the server paused
var qs := {}             # query|mode -> us
var still: Array = []    # { rid, space, layer, mask, pos, n }
var packs: Array[RID] = []
var _begun := false
var _keep: Array = []

class Mark extends Node:
	var L
	var first := true
	func _physics_process(_d: float) -> void:
		if first: L._first()
		else: L._last()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o734-wait="): wait = float(a.substr(12))
		if a.begins_with("--o734-rounds="): rounds = int(a.substr(14))
	for f in [true, false]:
		var m := Mark.new(); m.L = self; m.first = f; m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.process_physics_priority = -1000000 if f else 1000000
		add_child(m)
	for m in MODES: steps[m] = PackedFloat32Array(); paused[m] = PackedFloat32Array()

static func area(p: Vector3) -> String:
	for k in RECTS: if (RECTS[k] as Rect2).has_point(Vector2(p.x, p.z)): return k
	if absf(p.x) <= 58.0 and p.z >= -12.0 and p.z <= 60.0: return "plaza"
	return "between / far"

func _process(dt: float) -> void:
	t += dt
	if t >= wait and not _begun: _begin()

func _begin() -> void:
	_begun = true
	var by := {}; var kinds := {}; var dup := {}; var dups := 0; var single := 0
	var ps := PhysicsServer3D
	var L: Node = Game.level
	for x in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		var o := x as CollisionObject3D
		var n := ps.body_get_shape_count(o.get_rid()) if o is PhysicsBody3D else 0
		var ar := area(o.global_position)
		var st := o is StaticBody3D and not (o is AnimatableBody3D)
		var k := "still" if st else o.get_class()
		if st and (o.collision_layer == 0 and o.collision_mask == 0): k = "still, off (layer 0)"
		elif st and o.get_script() != null: k = "still, own script"
		if not by.has(ar): by[ar] = [0, 0]
		by[ar][0] += 1; by[ar][1] += n
		if not kinds.has(k): kinds[k] = [0, 0]
		kinds[k][0] += 1; kinds[k][1] += n
		if not st: continue
		if n == 1: single += 1
		for i in n:
			var tr: Transform3D = o.global_transform * ps.body_get_shape_transform(o.get_rid(), i)
			var sh := ps.body_get_shape(o.get_rid(), i)
			var key := "%s %s %d %d" % [str(tr.origin.snapped(Vector3.ONE * 0.01)) + str(tr.basis.get_euler().snapped(Vector3.ONE * 0.01)), str(ps.shape_get_data(sh)).left(200), o.collision_layer, o.collision_mask]
			if dup.has(key): dups += 1
			dup[key] = true
		var sp := ps.body_get_space(o.get_rid())
		if sp.is_valid(): still.append({rid = o.get_rid(), space = sp, layer = o.collision_layer, mask = o.collision_mask, pos = o.global_position, n = n, box = _reach(o), node = o.get_instance_id()})
		if OS.get_cmdline_user_args().has("--o734-list"):
			print("[o734-body]\t%s\t%s\t%d\t%d\t%d\t%s\t%s" % [ar, preload("res://scripts/level/phys303/phys303_log.gd").owner_of(o), n, o.collision_layer, o.collision_mask, o.global_position.snapped(Vector3.ONE * 0.01), L.get_path_to(o) if L.is_ancestor_of(o) else o.get_path()])
	var ks := by.keys(); ks.sort()
	var tb := 0; var ts := 0
	for k in ks: print("[o734] area %-14s bodies %5d shapes %5d" % [k, by[k][0], by[k][1]]); tb += by[k][0]; ts += by[k][1]
	print("[o734] area %-14s bodies %5d shapes %5d; one-shape still bodies %d; shapes in the very same place as another %d" % ["all", tb, ts, single, dups])
	for k in kinds: print("[o734] kind %-28s bodies %5d shapes %5d" % [k, kinds[k][0], kinds[k][1]])
	_crowded()
	_pack()
	print("[o734] still bodies in the space %d -> %d packed; Vesk at %s" % [still.size(), packs.size(), Game.player.global_position.snapped(Vector3.ONE * 0.1)])
	_set_mode(0); _round = 0

## the busiest places for the camera's near list (cam92 asks for at most 64 bodies in 7.5 m; more would be dropped)
func _crowded() -> void:
	var sp := get_viewport().world_3d.direct_space_state
	var ball := SphereShape3D.new(); ball.radius = 7.5
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 1
	var top := {}
	for e in still:
		q.transform.origin = (e.pos as Vector3) + Vector3(0, 1.6, 0)
		var n := sp.intersect_shape(q, 256).size(); var ar := area(e.pos)
		if not top.has(ar) or n > top[ar][0]: top[ar] = [n, (e.pos as Vector3).snapped(Vector3.ONE * 0.1)]
	# where Vesk can stand on the mast with more than 64 near him: which bodies a list of 64 leaves out
	var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1
	var stand := 0; var over := 0; var left := {}
	for x in range(0, 56): for z in range(-74, -34):
		var y := 45.0
		for i in 6:
			rq.from = Vector3(x, y, z); rq.to = Vector3(x, -1, z)
			var h := sp.intersect_ray(rq)
			if h.is_empty(): break
			y = h.position.y - 0.6
			if h.normal.y < 0.7: continue
			q.transform.origin = h.position + Vector3(0, 1.6, 0)
			stand += 1
			var all := sp.intersect_shape(q, 256)
			if all.size() <= 64: continue
			over += 1
			var got := {}
			for g in sp.intersect_shape(q, 64): got[g.rid] = true
			for g in all: if not got.has(g.rid): left[str(g.collider.get_parent().name)] = int(left.get(str(g.collider.get_parent().name), 0)) + 1
			if over <= 12: print("[o734] over 64 at %s: %d" % [h.position.snapped(Vector3.ONE * 0.1), all.size()])
	print("[o734] mast: %d places to stand, %d with more than 64 bodies near; left out, by holder: %s" % [stand, over, left])
	for k in top: print("[o734] busiest 7.5 m in %-16s %3d bodies at %s" % [k, top[k][0], top[k][1]])

func _reach(o: CollisionObject3D) -> float:
	var r := 0.0
	for c in o.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape:
			var b: AABB = (c as CollisionShape3D).shape.get_debug_mesh().get_aabb()
			r = maxf(r, (c as Node3D).position.length() + b.get_center().length() + b.size.length() * 0.5)
	return r

func _pack() -> void:
	var ps := PhysicsServer3D
	var cells := {}
	for e in still:
		var c := Vector3i(((e.pos as Vector3) / 16.0).floor())
		var key := "%s %d %d" % [c, e.layer, e.mask]
		if not cells.has(key):
			var b := ps.body_create(); ps.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
			ps.body_set_collision_layer(b, e.layer); ps.body_set_collision_mask(b, e.mask)
			ps.body_attach_object_instance_id(b, e.node)      # (a script that asks what it hit gets a real body)
			cells[key] = b; packs.append(b); e.new = true
		var tr: Transform3D = ps.body_get_state(e.rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
		for i in ps.body_get_shape_count(e.rid): ps.body_add_shape(cells[key], ps.body_get_shape(e.rid, i), tr * ps.body_get_shape_transform(e.rid, i))

func _set_mode(m: int) -> void:
	_mode = m; _in = 0
	var ps := PhysicsServer3D
	var p: Vector3 = Game.player.global_position
	for e in still:
		var d: float = p.distance_to(e.pos) - float(e.box)
		var want := m == 0 or (m == 2 and d < 40.0) or (m == 3 and d < 6.0)
		ps.body_set_space(e.rid, e.space if want else RID())
	for b in packs: ps.body_set_space(b, still[0].space if m == 1 else RID())

func _first() -> void:
	var now := Time.get_ticks_usec()
	if _round >= 0 and _in > 20 and _last_us > 0 and Engine.get_process_frames() == _last_fr:
		(paused if _pause else steps)[MODES[_mode]].append((now - _q_us) / 1000.0)
	if _pause: PhysicsServer3D.set_active(true); _pause = false

func _last() -> void:
	_last_us = Time.get_ticks_usec(); _last_fr = Engine.get_process_frames()
	if _round >= 0:
		_in += 1
		if _in == 60: _queries()
		if _in >= 120:
			_set_mode((_mode + 1) % MODES.size())
			if _mode == 0:
				_round += 1
				if _round >= rounds: _report(); return
		if _in > 20 and _in % 4 == 1: PhysicsServer3D.set_active(false); _pause = true
	_mark.call_deferred()

func _mark() -> void: _q_us = Time.get_ticks_usec()

## the queries the game makes every tick, at Vesk
func _queries() -> void:
	var sp := get_viewport().world_3d.direct_space_state
	var p: Vector3 = Game.player.global_position + Vector3(0, 1.6, 0)
	var ball := SphereShape3D.new(); ball.radius = 7.5
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 1; q.transform.origin = p
	var a := Time.get_ticks_usec(); var hits := 0
	for i in 40: hits = sp.intersect_shape(q, 64).size()
	_add("near list (7.5 m ball, max 64)", a, 40)
	_keep = [hits]
	steps.get_or_add("hits " + MODES[_mode], PackedFloat32Array()).append(hits)
	var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1; rq.from = p
	a = Time.get_ticks_usec()
	for i in 400: rq.to = p + Vector3(40, 0, 0).rotated(Vector3.UP, i * TAU / 400.0) + Vector3(0, (i % 5) - 2, 0) * 4.0; sp.intersect_ray(rq)
	_add("ray 40 m", a, 400)
	var s2 := SphereShape3D.new(); s2.radius = 0.35
	q.shape = s2
	a = Time.get_ticks_usec()
	for i in 200: q.motion = Vector3(6, 1, 0).rotated(Vector3.UP, i * TAU / 200.0); sp.cast_motion(q)
	_add("camera boom sweep 6 m", a, 200)
	a = Time.get_ticks_usec()
	var pr := PhysicsTestMotionParameters3D.new(); pr.from = Game.player.global_transform; pr.motion = Vector3(0.05, 0, 0.05)
	for i in 100: PhysicsServer3D.body_test_motion(Game.player.get_rid(), pr)
	_add("Vesk's move test", a, 100)

func _add(k: String, a: int, n: int) -> void:
	var kk: String = k + "|" + MODES[_mode]
	if not qs.has(kk): qs[kk] = PackedFloat32Array()
	qs[kk].append(float(Time.get_ticks_usec() - a) / n)

static func _med(a: PackedFloat32Array) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort(); return b[b.size() / 2]

func _report() -> void:
	_round = -1
	for m in MODES:
		print("[o734] %-7s gap p50 %.3f ms, server paused %.3f -> Jolt step %.3f ms (n %d/%d); near list finds %d" % [m, _med(steps[m]), _med(paused[m]), _med(steps[m]) - _med(paused[m]), steps[m].size(), paused[m].size(), int(_med(steps["hits " + m]))])
	for k in ["near list (7.5 m ball, max 64)", "ray 40 m", "camera boom sweep 6 m", "Vesk's move test"]:
		print("[o734] %-32s us each: %s" % [k, ", ".join(MODES.map(func(m): return "%s %.1f" % [m, _med(qs[k + "|" + m])]))])
	for b in packs: PhysicsServer3D.free_rid(b)
	packs.clear()
	print("[o734] DONE")
	get_tree().quit()
