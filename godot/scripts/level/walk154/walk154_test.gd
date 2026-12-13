extends Node
## walk154 checks (`--walk154-test`, with --no-title --no-cutscenes --no-capture --no-bots --save=<name>): drops a body with Vesk's capsule (the real player's ledge assist would carry a sample off) 1.2 m above the
## top of every level the director gave a body (a sample of 40 piles, each level of each pile) and checks he lands ON it (feet within
## 0.2 m of the top, on the floor) instead of falling through. Also checks the director recorded something.
var _fails := 0
func _check(n: String, ok: bool) -> void:
	print("[walk154-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 420:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var d: Node = Game.level.get_node_or_null("Walk154")
	if d == null: print("[walk154-test] director off"); get_tree().quit(); return
	while not d.done:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	print("[walk154-test] piles ", d.fixed, " tops ", d.tops.size())
	_check("crate piles were given bodies", d.fixed > 10)
	var pl: CharacterBody3D = Game.player
	var probe := CharacterBody3D.new()       # (a body with Vesk's capsule, so no controller state - ledge grabs, hooks - can carry the sample off)
	var pcs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.38; cap.height = 1.7
	pcs.shape = cap; pcs.position = Vector3(0, 0.85, 0); probe.add_child(pcs); probe.collision_mask = 1; probe.collision_layer = 0
	Game.level.add_child(probe)
	var step := 3          # (the centre of every level; the two rim points of each are only for the pile's edge, where an island rim may cut the pile)
	var ok := 0; var bad := 0; var covered := 0
	var i := 0
	while i < d.tops.size():
		var e: Dictionary = d.tops[i]; i += step
		var top: Vector3 = e.p
		var rq := PhysicsRayQueryParameters3D.create(top + Vector3(0, 2.5, 0), top + Vector3(0, -1.0, 0)); rq.collision_mask = 1
		var rh := pl.get_world_3d().direct_space_state.intersect_ray(rq)
		if rh.is_empty() or absf((rh.position as Vector3).y - top.y) > 0.12:
			covered += 1; continue          # (a higher step of the same pile is over this spot, or the pile moved)
		var gq := PhysicsRayQueryParameters3D.create(top - Vector3(0, 0.05, 0), top - Vector3(0, 30.0, 0)); gq.collision_mask = 1; gq.exclude = [rh.rid]
		if pl.get_world_3d().direct_space_state.intersect_ray(gq).is_empty():
			covered += 1; continue          # (the pile hangs over an island edge here: nothing under it)
		var oq := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.3, 0), top + Vector3(0, 2.4, 0)); oq.collision_mask = 1
		if not pl.get_world_3d().direct_space_state.intersect_ray(oq).is_empty():
			covered += 1; continue          # (something low hangs over this spot: no room to drop him)
		var pq := PhysicsPointQueryParameters3D.new(); pq.position = top + Vector3(0, 0.3, 0); pq.collision_mask = 1
		if not pl.get_world_3d().direct_space_state.intersect_point(pq, 1).is_empty():
			covered += 1; continue          # (the pile is sealed inside something solid, e.g. the plaza block at (-20, 2.3, 41.8): rays from inside miss it, and the drop's push-out depends on body order)
		probe.global_position = top + Vector3(0, 1.2, 0)
		probe.velocity = Vector3.ZERO
		var landed := false
		var f := 0
		while f < 60 and not landed:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			f += 1
			probe.velocity.y -= 26.0 * get_physics_process_delta_time()
			probe.move_and_slide()
			var fy := probe.global_position.y - top.y
			if probe.is_on_floor() and fy > -0.2 and fy < 0.15: landed = true
		var dy := probe.global_position.y - top.y
		if not landed and probe.is_on_floor() and dy > 0.15:
			covered += 1; continue          # (the capsule caught on something that hangs over the spot, which the ray missed)
		if landed: ok += 1      # (dy above 0: he landed on a higher step of the same pile)
		else:
			bad += 1
			print("[walk154-test] no landing at ", top.snapped(Vector3(.1, .1, .1)), " feet dy ", snappedf(dy, 0.01), " ", String(e.name).right(50))
	_check("Vesk lands on %d of %d sampled tops (%d missed, %d spots under a higher step skipped)" % [ok, ok + bad, bad, covered], bad == 0 and ok > 10)
	print("[walk154-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
