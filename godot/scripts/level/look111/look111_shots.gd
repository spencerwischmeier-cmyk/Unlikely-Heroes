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
	for i in n: await get_tree().process_frame

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])
	print("[look111] ", nm)

func _view(from: Vector3, at: Vector3, fov := 55.0) -> void:
	cam.fov = fov; cam.current = true
	cam.global_position = from
	cam.look_at(at)

func _want(k: String) -> bool: return only.is_empty() or only.has(k)

func _run() -> void:
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	if _want("people"): await _people(pl)
	if _want("life102"): await _l102(pl)
	if _want("vesk"): await _vesk(pl)
	get_tree().quit()

func _wake(pl: Node3D, p: Vector3) -> void:
	pl.global_position = p; pl.velocity = Vector3.ZERO

func _people(pl: Node3D) -> void:
	var D := get_parent().get_node("Life107")
	# walker sequence
	var w = null
	for t in 1500:
		for r in D.rigs:
			if r.p != null and r.p.state == "walk" and r.v > 1.8 and r.mod != null and is_instance_valid(r.n): w = r; break
		if w != null: break
		await get_tree().process_frame
	if w != null:
		for k in 8:
			var n: Node3D = w.n
			var side := n.global_transform.basis.x.normalized()
			var fw := -n.global_transform.basis.z.normalized()
			var tp := n.global_position + Vector3(0, 1.0, 0)
			_wake(pl, n.global_position + side * 6.0)
			_view(n.global_position + side * 4.5 + Vector3(0, 1.4, 0) + fw * 0.0, tp)
			if k < 2: await _frames(6)
			await _frames(7)
			print("[look111] walker k=%d v=%.2f lean=%.3f bank=%.3f" % [k, w.v, w.lean, w.bank])
			await _snap("walk_side%d" % k)
		# a front three-quarter view of the same walker
		for k in 2:
			var n2: Node3D = w.n
			var fw2 := -n2.global_transform.basis.z.normalized()
			_wake(pl, n2.global_position + fw2 * 7.0)
			_view(n2.global_position + fw2 * 4.5 + n2.global_transform.basis.x.normalized() * 1.5 + Vector3(0, 1.5, 0), n2.global_position + Vector3(0, 1.0, 0))
			await _frames(10)
			await _snap("walk_front%d" % k)
	# chat pair
	var c = null; var c2 = null
	for r in D.rigs:
		if r.chat and is_instance_valid(r.n):
			for q in D.rigs:
				if q != r and q.chat and is_instance_valid(q.n) and q.n.global_position.distance_to(r.n.global_position) < 3.0: c = r; c2 = q; break
		if c != null: break
	if c != null:
		var mid: Vector3 = (c.n.global_position + c2.n.global_position) * 0.5
		var axis: Vector3 = (c2.n.global_position - c.n.global_position); axis.y = 0
		var perp := axis.cross(Vector3.UP).normalized()
		_wake(pl, mid + perp * 6.5)
		await _frames(30)
		c.gest_t = 0.0; c.gest_v = 1.0; c.gest_len = 6.0
		c2.nod_t = 0.0
		for k in 6:
			_view(mid + perp * 3.8 + Vector3(0, 1.5, 0), mid + Vector3(0, 1.1, 0))
			await _frames(12)
			print("[look111] chat k=%d gest=%.2f nod=%.2f/%.2f" % [k, c.gest, c.nod, c2.nod])
			await _snap("chat%d" % k)
		# from the pair's two sides, closer, at the gesture
		_view(mid - perp * 3.0 + Vector3(0, 1.4, 0), mid + Vector3(0, 1.1, 0))
		await _frames(8)
		await _snap("chat_back")
	# glance at Vesk
	for r in D.rigs:
		if r.kind == "stand" and is_instance_valid(r.n) and r.mod != null and r.p == null:
			var n3: Node3D = r.n
			var f3 := n3.global_transform.basis.z.normalized() * -1.0
			_wake(pl, n3.global_position + f3 * 2.5 + n3.global_transform.basis.x.normalized() * 1.2)
			_view(n3.global_position + n3.global_transform.basis.x.normalized() * 4.5 + f3 * 1.5 + Vector3(0, 1.4, 0), n3.global_position + Vector3(0, 1.1, 0) + f3 * 1.2)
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
		i += 1
		_wake(pl, p + Vector3(3, 0, 4))
		await _frames(25)
		if not n.visible: print("[look111] hidden ", tag, p); continue
		var off := Vector3(2.2, 1.0, 3.6) if k != "bird" else Vector3(1.8, 0.7, 2.6)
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
	pl.global_position = Vector3(-14, 8.0, 25); pl.velocity = Vector3(0, 0, 0)
	await _frames(30)
	pl.global_position.y += 0.0
	pl.wall_n = Vector3(1, 0, 0)
	pl._wall_kick()
	var t := 0
	var k := 0
	for f in 140:
		await get_tree().physics_frame
		var p: Vector3 = pl.global_position
		_view(p + Vector3(0, 1.0, 0) + Vector3(0.5, 0.4, -1.0).normalized() * 4.8 + Vector3(0, 0.0, 0), p + Vector3(0, 0.9, 0), 55.0)
		var grounded: bool = pl.is_on_floor()
		if f in [3, 7, 12, 20, 34, 50] or (grounded and f > 25 and k < 3 and f % 4 == 0):
			print("[look111] vesk f=%d y=%.2f vy=%.2f anim=%s grounded=%s" % [f, p.y, pl.velocity.y, pl.cur_anim, grounded])
			await _snap("vesk_%02d" % f)
			if grounded: k += 1
