extends Node
## vis268: visual pass 3 items O, Q (and the M / N fixes live in panic/evac.gd and react/react44_props.gd). `--no-vis268` = off
## (areas/zzz...z_vis268.gd), `--vis268-log` prints what it changed and ship distances.
##  O) react73 wall awnings that have no wall within 0.5 m behind them (a pole or a corner, so the cloth is a slab floating at head
##     height, 2.0-2.6 m) are dropped (hidden and taken out of the reactive list). Cloth is 2.4 m wide, so the wall must be behind
##     the middle and behind at least one end. The Cafe parasol (market_look.gd mk_parasol_teal) is kit dressing on its own pole
##     with collision: left alone.
##  Q) air traffic out of player space: route_life airships and the exodus ships (panic/traffic.gd) are held above 42 m while they
##     are within 40 m (horizontally) of an island (walkway), easing back to their own height by 70 m. Only the y of the node is
##     changed, after the owners have moved it (this node runs last).
var L: Node3D
var _a := OS.get_cmdline_user_args()
var _log := OS.get_cmdline_user_args().has("--vis268-log")
var _rects: Array = []
var _lists: Array = []     # [Array of ship Node3D]
var _t := 0.0
var _raised := 0
var _near_min := 1e9
var _traffic: Node = null
var _last_y := {}
var _max_step := 0.0
var _lift := {}

func _ready() -> void:
	process_priority = 1000
	set_process(false)
	_run.call_deferred()

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not is_inside_tree(): return
		await get_tree().process_frame
	for i in 30:
		if not is_inside_tree(): return
		await get_tree().process_frame
	_ships_setup()
	if _log:
		for n in get_tree().root.find_children("React_vending", "Node3D", true, false):
			print("[vis268] vending ", (n as Node3D).global_position, " yaw ", (n as Node3D).global_rotation.y, " visible ", (n as Node3D).is_visible_in_tree(), " children ", n.get_child_count(), " ", n.get_parent().name)
	if _a.has("--vis268-probe"): _probe()
	for a in _a:
		if a.begins_with("--vis268-shot="): _shot(a.substr(14))
		if a.begins_with("--vis268-liftoff="): _liftoff(a.substr(17))
	set_process(not _lists.is_empty())
	# react73 places its clusters one per physics frame; check the awnings once it says it is ready
	var r73: Node = null
	for c in Game.level.get_children():
		if c.name == "React73": r73 = c
	if r73 != null:
		var t := 0.0
		while t < 30.0 and is_instance_valid(r73) and not r73.stats.ready:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
		if is_instance_valid(r73) and r73.stats.ready: _awnings(r73)

# ---------------------------------------------------------------- O
func _awnings(r: Node) -> void:
	var ss := Game.level.get_world_3d().direct_space_state
	var dropped := 0; var kept := 0
	var keep: Array = []
	for it in r.items:
		if it.kind != "awning": keep.append(it); continue
		var h: Node3D = it.h
		var gt := h.global_transform
		var back := gt.basis.z.normalized()                       # out of the wall
		var o: Vector3 = gt.origin
		var hits: Array = []
		for sx in [-1.0, 0.0, 1.0]:
			var p: Vector3 = o + gt.basis.x * (1.1 * sx) + back * 0.5
			var q := PhysicsRayQueryParameters3D.create(p, p - back * 1.0)   # 0.5 m behind to 0.5 m in front of... the wall plane
			var hit := ss.intersect_ray(q)
			hits.append(not hit.is_empty() and absf(hit.normal.y) < 0.3)
		var ok: bool = hits[1] and (hits[0] or hits[2])
		if ok:
			kept += 1; keep.append(it)
		else:
			dropped += 1
			h.visible = false
			h.queue_free()
			if _log: print("[vis268] awning dropped at ", o, " hits ", hits)
	r.items = keep
	if _log: print("[vis268] awnings kept ", kept, " dropped ", dropped)

# ---------------------------------------------------------------- Q
func _ships_setup() -> void:
	for k in L.islands: _rects.append(L.islands[k])
	var lists: Array = []
	var named: Array = (get_tree().root.find_children("RouteLife", "Node3D", true, false) + get_tree().root.find_children("Traffic", "Node3D", true, false)) if preload("res://scripts/level/o801/o801.gd").ON \
		else get_tree().root.find_children("*", "Node3D", true, false)      # o801
	for c in named:
		if not (c.name == "RouteLife" or c.name == "Traffic"): continue
		var sc = c.get_script()
		if sc == null: continue
		var p: String = sc.resource_path
		if p.ends_with("routes/route_life.gd"):
			var arr: Array = []
			for sp in c.ships: arr.append(sp[0])
			lists.append(arr)
		elif p.ends_with("panic/traffic.gd"):
			# the exodus ships lift off decks and tower tops on purpose (a story beat) and climb away from the islands:
			# they are never held (no pop-in); the hold below is for cruising paths only
			_traffic = c
	_lists = lists
	if _log: print("[vis268] ship lists ", _lists.map(func(a): return a.size()))

const O775 := preload("res://scripts/level/o775/o775.gd")     # o775: idle work left out
var _far775 := {}          # id of a ship nothing lifts -> where it was measured (x, z) and the metres it may fly before it can come within 70 m of an island
var _no_ships := OS.get_cmdline_user_args().has("--no-vis268-ships")

## still too far out for the islands to matter
func _clear(id: int, gp: Vector3) -> bool:
	if not _far775.has(id): return false
	var m: Vector3 = _far775[id]
	var out := Vector2(gp.x - m.x, gp.z - m.y).length_squared() < m.z * m.z
	if O775.CHECK and out: O775.note("vis268", _dist_h(gp) >= 70.0)
	return out

## how high it has to be held here (0 from 70 m off the islands)
func _need(id: int, gp: Vector3, lift: float) -> float:
	var d := _dist_h(gp)
	if d > 72.0 and lift <= 0.0: _far775[id] = Vector3(gp.x, gp.z, d - 71.0)
	else: _far775.erase(id)
	return 42.0 * (1.0 - smoothstep(40.0, 70.0, d))

func _dist_h(p: Vector3) -> float:
	var d := 1e9
	for r in _rects:
		var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)
		d = minf(d, sqrt(dx * dx + dz * dz))
	return d

func _process(dt: float) -> void:
	if _no_ships: return
	_t -= dt
	var cam := get_viewport().get_camera_3d()
	for lst in _lists:
		for n in lst:
			var nd := n as Node3D
			if nd == null or not is_instance_valid(nd) or not nd.visible: continue
			var id := nd.get_instance_id()     # (soak495: keyed by id, not the ship)
			var gp := nd.global_position
			if O775.ON and not _log and _clear(id, gp): continue
			var lift: float = _lift.get(id, 0.0)
			var need := _need(id, gp, lift)
			# the lift eases (at most 4 m/s) toward what is needed, so entering or leaving a walkway's 40 m never snaps
			var want := maxf(0.0, need - gp.y)
			lift += clampf(want - lift, -4.0 * dt, 4.0 * dt)
			_lift[id] = lift
			if lift > 0.0:
				nd.global_position = Vector3(gp.x, gp.y + lift, gp.z); _raised += 1
			var ly = _last_y.get(id, null)
			if ly != null: _max_step = maxf(_max_step, absf(nd.global_position.y - ly) / maxf(dt, 0.0001))
			_last_y[id] = nd.global_position.y
			if cam != null: _near_min = minf(_near_min, nd.global_position.distance_to(cam.global_position))
	if _log and _t <= 0.0:
		_t = 5.0
		var s := ""
		if cam != null:
			for lst in _lists:
				for n in lst:
					var nd := n as Node3D
					if is_instance_valid(nd) and nd.visible and nd.global_position.distance_to(cam.global_position) < 80.0:
						s += " %s%s" % [nd.name, nd.global_position.snappedf(0.1)]
		print("[vis268] ships raised ", _raised, " nearest-to-camera ", snappedf(_near_min, 0.1), " m; max vertical speed m/s ", snappedf(_max_step, 0.001), "; within 80 m:", s)

func _probe() -> void:
	for r in Game.level.rails:
		var path: Path3D = r.path
		var cv: Curve3D = r.curve
		var len := cv.get_baked_length()
		var d := 0.0
		var hit := false
		while d < len:
			var wp: Vector3 = path.global_transform * cv.sample_baked(d)
			if wp.x > 96.0 and wp.x < 114.5 and wp.z > 26.0 and wp.z < 34.0:
				hit = true; print("[vis268-probe] RAIL ", path.get_path(), " pt ", wp)
				break
			d += 1.0
		if hit: print("[vis268-probe]   from ", path.global_transform * cv.sample_baked(0.0), " to ", path.global_transform * cv.sample_baked(len))
	print("[vis268-probe] done")

## dev: `--vis268-shot=<prefix>` one picture of each react44/react71 vending machine from 2.2 m in front (free camera), then quits
func _shot(pre: String) -> void:
	for i in 20: await get_tree().process_frame
	var cam := Camera3D.new(); add_child(cam); cam.fov = 60.0; cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var k := 0
	for n in get_tree().root.find_children("React_vending", "Node3D", true, false):
		var nd := n as Node3D
		var front := nd.global_basis.z.normalized()
		Game.player.global_position = nd.global_position + Vector3(0, 6, 0)
		cam.global_position = nd.global_position + front * 2.2 + Vector3(0, 1.3, 0)
		cam.look_at(nd.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, k]); k += 1
	get_tree().quit()

## dev: `--vis268-liftoff=<prefix>` launches one exodus ship and saves a picture of it climbing off its deck (free camera)
func _liftoff(pre: String) -> void:
	if _traffic == null: print("[vis268] no traffic"); get_tree().quit(); return
	var s = _traffic.ships[0]
	_traffic.visible = true
	_traffic._launch(s, 0.0)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 60.0; cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var p0: Vector3 = s.p0
	Game.player.global_position = p0 + Vector3(0, 8, 30)
	for k in 3:
		for i in 100: await get_tree().process_frame
		var np: Vector3 = (s.node as Node3D).global_position
		print("[vis268] liftoff u ", snappedf(s.u, 0.01), " ship ", np, " p0 ", p0)
		cam.global_position = np + Vector3(0, -2, 32)
		cam.look_at(np, Vector3.UP)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, k])
	get_tree().quit()
