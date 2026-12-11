extends Node
## look111 still tour with a free camera (HUD hidden). Parts: people (life107 walker sequence, chat pair, glance), life102
## (Halt porter, pigeons, crews), vesk (wall kick and landing, anim108). Saves <prefix>_<name>.png then quits.
var spec := ""
var prefix := ""
var only: Array = []
var cam: Camera3D
var game: Node
var _running := false

func _ready() -> void:
	process_priority = 900
	var parts := spec.split(",only=")
	prefix = parts[0]
	if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	if _running or prefix == "": return
	game = get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or Engine.get_physics_frames() < 200: return
	var d := get_parent().get_node_or_null("Life107")
	if d != null and d.rigs.size() < 20: return
	_running = true
	_run()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])
	print("[look111] ", nm)

func _view(from: Vector3, at: Vector3, fov := 55.0) -> void:
	cam.fov = fov; cam.current = true
	cam.global_position = from
	cam.look_at(at)

## a camera spot `dist` m from `at` (head height) with a clear line: tries the preferred bearing first, then others
func _spot(at: Vector3, bearing: float, dist: float, h := 0.5) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var best := at + Vector3(sin(bearing), 0, cos(bearing)) * dist + Vector3(0, h, 0)
	for i in 12:
		var a := bearing + (i / 2 + 1) * 0.52 * (1.0 if i % 2 == 0 else -1.0) if i > 0 else bearing
		var c := at + Vector3(sin(a), 0, cos(a)) * dist + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(at, c)
		if space.intersect_ray(q).is_empty():
			return c
	return best

func _want(k: String) -> bool: return only.is_empty() or only.has(k)

func _run() -> void:
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	if _want("people"): await _people(pl)
	if _want("life102") or _want("porter"): await _l102(pl)
	if _want("vesk"): await _vesk(pl)
	get_tree().quit()

func _wake(pl: Node3D, p: Vector3) -> void:
	pl.global_position = p; pl.velocity = Vector3.ZERO

func _ok(r: Dictionary) -> bool:
	return is_instance_valid(r.n) and r.n.is_inside_tree() and (r.n as Node3D).visible

func _people(pl: Node3D) -> void:
	var D := get_parent().get_node("Life107")
	var kinds := {}
	for r in D.rigs: kinds[r.kind] = kinds.get(r.kind, 0) + 1
	print("[look111] rigs ", kinds)
	# walkers: ambient ones too. Visit a few spots and wait for someone moving at speed.
	var w = null
	var tour := [Vector3(0, 0.2, 30), Vector3(-30, 0.2, 31), Vector3(0, 0.2, 100), Vector3(-45, 0.2, -120), Vector3(40, 0.2, 60)]
	for sp in tour:
		_wake(pl, sp)
		for t in 240:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			for r in D.rigs:
				if _ok(r) and r.moving and r.v > 1.3 and r.d < 400.0 and r.mod != null: w = r; break
			if w != null: break
		if w != null: break
	if w == null: print("[look111] no walker found")
	if w != null:
		print("[look111] walker kind ", w.kind)
		for k in 10:
			var n: Node3D = w.n
			if not _ok(w): break
			var side := n.global_transform.basis.x.normalized()
			var tp := n.global_position + Vector3(0, 0.95, 0)
			_wake(pl, n.global_position + side * 6.0)
			_view(_spot(tp, atan2(side.x, side.z), 3.4, 0.3), tp, 50.0)
			await _frames(5)
			print("[look111] walker k=%d v=%.2f lean=%.3f bank=%.3f" % [k, w.v, w.lean, w.bank])
			await _snap("walk%d" % k)
		var n2: Node3D = w.n
		var fw2 := -n2.global_transform.basis.z.normalized()
		for k in 2:
			_wake(pl, n2.global_position + fw2 * 6.0)
			_view(_spot(n2.global_position + Vector3(0, 0.95, 0), atan2(fw2.x, fw2.z) + 0.5, 3.4, 0.3), n2.global_position + Vector3(0, 0.95, 0), 50.0)
			await _frames(8)
			await _snap("walk_front%d" % k)
	# chat pairs: up to five different pairs, a gesture and a nod forced
	var pairs: Array = []
	for r in D.rigs:
		if not (r.chat and _ok(r)): continue
		for q in D.rigs:
			if q != r and q.chat and _ok(q) and q.n.global_position.distance_to(r.n.global_position) < 3.0 and not pairs.any(func(x): return x[0] == q or x[1] == q or x[0] == r):
				pairs.append([r, q]); break
		if pairs.size() >= 5: break
	print("[look111] chat pairs ", pairs.size())
	var pi := 0
	for pr in pairs:
		var c = pr[0]; var c2 = pr[1]
		var mid: Vector3 = (c.n.global_position + c2.n.global_position) * 0.5
		var axis: Vector3 = (c2.n.global_position - c.n.global_position); axis.y = 0
		var perp := axis.cross(Vector3.UP).normalized()
		_wake(pl, mid + perp * 6.5)
		await _frames(40)
		if not (_ok(c) and _ok(c2)): continue
		c.gest_t = 0.0; c.gest_v = 1.0; c.gest_len = 6.0
		c2.nod_t = 0.0
		for k in 3:
			mid = (c.n.global_position + c2.n.global_position) * 0.5
			_view(_spot(mid + Vector3(0, 0.6, 0), atan2(perp.x, perp.z), 3.6, 0.5), mid + Vector3(0, 0.6, 0), 50.0)
			await _frames(14)
			print("[look111] chat%d k=%d clip=%s gest=%.2f/%.2f nod=%.2f/%.2f lean=%.3f asleep=%s" % [pi, k, c.clip, c.gest, c2.gest, c.nod, c2.nod, c.lean, c.asleep])
			await _snap("chat%d_%d" % [pi, k])
		pi += 1
	# glance at Vesk
	for r in D.rigs:
		if r.kind == "stand" and _ok(r) and r.mod != null and r.p == null:
			var n3: Node3D = r.n
			var f3 := -n3.global_transform.basis.z.normalized()
			var x3 := n3.global_transform.basis.x.normalized()
			_wake(pl, n3.global_position + f3 * 2.5 + x3 * 1.2)
			var hp := n3.global_position + Vector3(0, 0.9, 0) + f3 * 1.0
			_view(_spot(hp, atan2(x3.x, x3.z), 4.0, 0.5), hp, 50.0)
			await _frames(70)
			await _snap("glance")
			break

func _l102(pl: Node3D) -> void:
	var D := get_parent().get_node_or_null("Life102")
	if D == null: print("[look111] no Life102"); return
	Game.data.completed["%s:junkyard" % Game.data.level] = true
	Game.data.completed["%s:yard" % Game.data.level] = true
	_wake(pl, Vector3(0, 0.2, 103))
	await _frames(150)
	var i := 0
	var seen := {}
	for it in D.items:
		var k: String = it.k
		var n: Node3D = it.n
		if not is_instance_valid(n): continue
		var p := n.global_position
		if p.z < 85 and not (p.z < -70): continue
		var tag := "%s%d" % [k, i]
		if k == "bird":
			var key := "b%d" % int(p.z / 20.0)
			if seen.has(key) and seen[key] >= 2: continue
			seen[key] = seen.get(key, 0) + 1
		if k == "static": continue
		if only.has("porter") and k != "bot": continue
		i += 1
		_wake(pl, p + Vector3(3, 0, 4))
		await _frames(25)
		if not n.visible: print("[look111] hidden ", tag, p); continue
		var off := Vector3(3.4, 1.2, 4.6) if k != "bird" else Vector3(1.8, 0.7, 2.6)
		_view(n.global_position + off, n.global_position + Vector3(0, 0.8 if k != "bird" else 0.15, 0))
		await _frames(4)
		print("[look111] l102 %s at %s" % [tag, p])
		await _snap("l102_%s" % tag)
	# wide views
	_wake(pl, Vector3(0, 0.2, 100))
	await _frames(20)
	_view(Vector3(8, 3.2, 112), Vector3(0, 1.0, 98), 65.0)
	await _frames(4)
	await _snap("l102_halt_wide")
	_wake(pl, Vector3(28, 0.2, -90))
	await _frames(60)
	_view(Vector3(40, 3.5, -92), Vector3(28, 1.0, -94), 65.0)
	await _frames(4)
	await _snap("l102_arena_wide")

func _vesk(pl: Node3D) -> void:
	pl.set_physics_process(true)
	pl.global_position = Vector3(-9, 4.0, 106); pl.velocity = Vector3(0, 0, 0)
	await _frames(30)
	pl.global_position.y += 0.0
	pl.wall_n = Vector3(1, 0, 0)
	pl._wall_kick()
	var t := 0
	var k := 0
	for f in 140:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		var p: Vector3 = pl.global_position
		_view(_spot(p + Vector3(0, 0.9, 0), 0.5, 3.6, 0.3), p + Vector3(0, 0.9, 0), 50.0)
		var grounded: bool = pl.is_on_floor()
		if f in [30, 34, 38, 41, 44, 47, 50, 53, 56, 59] or (grounded and f > 25 and k < 3 and f % 4 == 0):
			print("[look111] vesk f=%d y=%.2f vy=%.2f anim=%s grounded=%s rot=%s tw=%.2f tuck=%.2f roll=%.2f flip=%.2f slide=%.2f" % [f, p.y, pl.velocity.y, pl.cur_anim, grounded, pl.body.rotation, pl.apol.twirl, pl.apol.tuck, pl.apol.roll, pl.flip_t, pl.slide_vis])
			await _snap("vesk_%02d" % f)
			if grounded: k += 1
