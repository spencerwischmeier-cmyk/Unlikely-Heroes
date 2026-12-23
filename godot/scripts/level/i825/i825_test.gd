extends "res://scripts/level/i656/i656_test.gd"
## i825 (`--i825-test`, with --no-title --no-bots --no-cutscenes --no-capture --save=<x>): an enemy's shot, fired the game's own way, past the
## middle of up to three of every kind without a collider in the way, from four sides. It must move the prop, fly on, and end exactly where a shot ends
## with the prop taken off the list. Then the cost of a shot in the busiest place.   `--no-i825`: the same table, nothing asked.
const I825 := preload("res://scripts/level/i825/i825.gd")

func _test() -> void:
	var cb: Node = Game.combat; var moved := {}; var open := {}; var ends := 0; var bad := 0
	for k in _names():
		if R.LINE.has(k): continue
		var n := 0
		for e in R.things:
			if e.name != k or n >= 3: continue
			n += 1
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var ct: Vector3 = (e.inv as Transform3D).affine_inverse() * (e.boxes[0] as AABB).get_center(); var from := ct + d * 3.0 + Vector3(0, 0.4, 0); var to := ct - d * 3.0 - Vector3(0, 0.4, 0)
				if not _clear(from, ct): continue      # (a wall or its own collider stops the shot first)
				open[k] = int(open.get(k, 0)) + 1
				await _go(from + d.cross(Vector3.UP) * 6.0)      # (well off the line)
				var a0 := int(R.kicked.get(k, 0)); var end1: Vector3 = await _fire(cb, from, to); _why1 = _why
				if int(R.kicked.get(k, 0)) > a0: moved[k] = int(moved.get(k, 0)) + 1
				var keep: Array = R.near; R.near = []; R._near_t = 9.0; var end2: Vector3 = await _fire(cb, from, to); R.near = keep; R._near_t = 0.0
				ends += 1
				if end1.distance_to(end2) > 0.01: bad += 1; print("[i825] %s at %s: ended %s, with the prop off the list %s; %s | %s" % [k, ct, end1, end2, _why1, _why])
				break
	for k in open: print("[i825] %s: %d of %d moved" % [k, int(moved.get(k, 0)), open[k]])
	_check("an enemy's shot moves what it flies through (%d kinds)" % open.size(), not I825.on() or (open.size() > 8 and open.keys().all(func(k): return int(moved.get(k, 0)) == open[k])))
	_check("it flies on and ends where it did (%d shots)" % ends, bad == 0)
	print("[i881] %d of these threw their own chips" % int(load("res://scripts/level/i881/i881.gd").stats.through))
	# the cost: the place with the most things near
	var best = null; var most := 0
	for e in R.things:
		var m: int = R.things.filter(func(o): return (o.at as Vector3).distance_squared_to(e.at) < 900.0).size()
		if m > most: most = m; best = e
	await _go(best.at)
	var s := { node = Node3D.new(), vel = Vector3(17, 0, 0), life = 3.0 }; L.add_child(s.node); s.node.global_position = best.at
	var t0 := Time.get_ticks_usec()
	for i in 200: I825._plan(R, s, 0.016)
	print("[i825] %d things near: %.0f us once a shot" % [R.near.size(), (Time.get_ticks_usec() - t0) / 200.0])
	s.i825 = []; s.i825_t = 0.0; t0 = Time.get_ticks_usec()
	for i in 1000: I825.fly(R, s, 0.016)
	print("[i825] then %.2f us a tick" % ((Time.get_ticks_usec() - t0) / 1000.0)); s.node.queue_free()
	print("[i825] %s" % ("ALL PASS" if _fails == 0 else "FAILED: %d" % _fails))

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.hit_from_inside = true
	return get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty()

var _why := ""; var _why1 := ""
## fired as a bot does; where it was last seen
func _fire(cb: Node, from: Vector3, to: Vector3) -> Vector3:
	for e in R.things: e.cd = 0.0
	cb.enemy_shot(from, to)
	var s: Dictionary = cb.shots[-1]; s.life = 0.6; var p := from; var n: Node3D = s.node
	var steps := 0; var t0 := Engine.get_physics_frames(); var slow := 1.0
	while is_instance_valid(n) and not n.is_queued_for_deletion() and cb.shots.has(s):
		p = n.global_position; steps += 1; slow = minf(slow, Engine.time_scale)
		if not await F.frame(self, true): break
	var q := PhysicsRayQueryParameters3D.create(p, p + (s.vel as Vector3) * 0.02); q.collision_mask = 1; var hw := get_viewport().world_3d.direct_space_state.intersect_ray(q)      # what stopped it
	_why = "on %s, %d steps, %d ticks, slowest %.2f, life %.3f, Vesk %s" % [hw.collider.get_path() if hw else "nothing", steps, Engine.get_physics_frames() - t0, slow, s.life, Game.player.global_position.snapped(Vector3.ONE * 0.01)]
	return p
