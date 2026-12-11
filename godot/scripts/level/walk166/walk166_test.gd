extends Node
## walk166 checks (`--walk166-test`, with --no-title --no-cutscenes --no-capture --no-bots --save=<name>):
##  - the guard stands over the Wash Nook's north lip (zone layer);
##  - a capsule running north off the nook floor, with jumps and double jumps, never gets past the lip below the guard top;
##  - a bounce-pad launch (16 m/s) straight up from the pad clears the guard and the lip, and the nook still has its floor.
var _fails := 0
func _check(n: String, ok: bool) -> void:
	print("[walk166-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 420:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L: Node = Game.level
	if L.get_node_or_null("Walk166") == null: print("[walk166-test] director off"); get_tree().quit(); return
	await get_tree().physics_frame; await get_tree().physics_frame
	var r: Rect2 = load("res://scripts/level/walk166/walk166.gd").nook_rect()
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var zone := 1 << 10
	var q := PhysicsRayQueryParameters3D.create(Vector3(r.position.x + 5, -1.0, r.position.y - 1.0), Vector3(r.position.x + 5, -1.0, r.position.y + 1.0)); q.collision_mask = zone
	_check("guard stands over the north lip", not sp.intersect_ray(q).is_empty())
	var fq := PhysicsRayQueryParameters3D.create(Vector3(r.position.x + 5, 0.0, r.position.y + 2.0), Vector3(r.position.x + 5, -6.0, r.position.y + 2.0)); fq.collision_mask = 1
	var fh := sp.intersect_ray(fq)
	_check("nook floor at y -3.2", not fh.is_empty() and absf((fh.position as Vector3).y + 3.2) < 0.05)
	var probe := CharacterBody3D.new()
	var pcs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.38; cap.height = 1.7
	pcs.shape = cap; pcs.position = Vector3(0, 0.85, 0); probe.add_child(pcs); probe.collision_mask = 1 | zone; probe.collision_layer = 0
	L.add_child(probe)
	var dt := get_physics_process_delta_time()
	var tries := 0; var out := 0
	for xo in [1.5, 5.0, 8.5]:
		for dv in [0.0, 0.1, 0.2, 0.3, 0.45]:
			tries += 1
			probe.global_position = Vector3(r.position.x + xo, -3.1, r.position.y + 2.5); probe.velocity = Vector3.ZERO
			var minz := 1e9
			for f in 150:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
				probe.velocity.y -= 26.0 * dt
				probe.velocity.z = -8.3
				if f == 10: probe.velocity.y = 9.2
				elif dv > 0.0 and f == 10 + int(dv * 120): probe.velocity.y = 7.5
				probe.move_and_slide()
				if probe.global_position.y < -0.3: minz = minf(minz, probe.global_position.z)
			if minz < r.position.y - 0.4: out += 1
	_check("%d jump and double-jump runs at the north lip, none gets past below the guard top" % tries, out == 0)
	probe.global_position = Vector3(r.position.x + 5, -3.1, r.position.y + 2.6); probe.velocity = Vector3(0, 16.0, -3.0)
	var peak := -9.0; var zmin := 1e9
	for f in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		probe.velocity.y -= 26.0 * dt; probe.move_and_slide()
		peak = maxf(peak, probe.global_position.y); zmin = minf(zmin, probe.global_position.z)
	_check("a bounce launch rises clear (peak y %.2f)" % peak, peak > 0.0)
	print("[walk166-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
