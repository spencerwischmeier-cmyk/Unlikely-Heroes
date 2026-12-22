extends Node
## walk162 checks (`--walk162-test`, with --no-title --no-cutscenes --no-capture --no-bots --save=<name>):
##  - Vesk's capsule dropped on each former fall spot on the Scrapline viaduct lands on the deck (feet at y 0) and stands there;
##  - launched at each side rail (running, jumping, double jumping) it never gets past the rail: always up guard (rails31's zone layer);
##  - the viaduct's collapsed gap is still open (a drop there still falls: nothing was filled in);
##  - the off-world sign: lettering unshaded, bulb above the board's top edge.
var _fails := 0
func _check(n: String, ok: bool) -> void:
	print("[walk162-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 420:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L: Node = Game.level
	var d: Node = L.get_node_or_null("Walk162")
	if d == null: print("[walk162-test] director off"); get_tree().quit(); return
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var zone := 1 << 10
	# the guards take a moment to be built (rails31 scans a few bodies per frame)
	var up := false
	for i in 900:
		var q := PhysicsRayQueryParameters3D.create(Vector3(-5.0, 2.2, 62.0), Vector3(-3.0, 2.2, 62.0)); q.collision_mask = zone
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(5.0, 2.2, 80.0), Vector3(3.0, 2.2, 80.0)); q2.collision_mask = zone
		if not sp.intersect_ray(q).is_empty() and not sp.intersect_ray(q2).is_empty(): up = true; break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check("guards stand over both viaduct side rails (zone layer)", up)
	var probe := CharacterBody3D.new()
	var pcs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.38; cap.height = 1.7
	pcs.shape = cap; pcs.position = Vector3(0, 0.85, 0); probe.add_child(pcs); probe.collision_mask = 1 | zone; probe.collision_layer = 0
	L.add_child(probe)
	var dt := get_physics_process_delta_time()
	for spot in [Vector3(-2.6, 0.0, 52.9), Vector3(-3.4, 0.0, 54.2), Vector3(3.2, 0.0, 76.0)]:
		probe.global_position = spot + Vector3(0, 0.6, 0); probe.velocity = Vector3.ZERO
		for f in 90:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			probe.velocity.y -= 26.0 * dt; probe.move_and_slide()
		var p := probe.global_position
		_check("stands on the viaduct at %s (y %.2f)" % [spot, p.y], probe.is_on_floor() and absf(p.y) < 0.1 and absf(p.x - spot.x) < 0.5)
	# launch at each rail: west rail from the west half of the south span, east rail from the north span
	for t in [[Vector3(-2.0, 0.0, 62.0), -1.0], [Vector3(-2.0, 0.0, 49.5), -1.0], [Vector3(2.0, 0.0, 80.0), 1.0]]:
		var tries := 0; var out := 0
		for jv in [9.2]:
			for dv in [0.0, 0.1, 0.2, 0.3, 0.45, 0.6]:
				tries += 1
				probe.global_position = t[0]; probe.velocity = Vector3.ZERO
				var worst := 0.0
				for f in 150:
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
					probe.velocity.y -= 26.0 * dt
					probe.velocity.x = float(t[1]) * 8.3
					if f == 10: probe.velocity.y = jv                                  # jump (the game's: 9.2)
					elif dv > 0.0 and f == 10 + int(dv * 120): probe.velocity.y = 7.5     # then the double jump (7.5)
					probe.move_and_slide()
					worst = maxf(worst, absf(probe.global_position.x))
				if worst > 4.25: out += 1
		_check("side %s (z %.0f): %d jump and double-jump launches at the rail, none gets past it" % ["west" if t[1] < 0 else "east", t[0].z, tries], out == 0)
	# the Pigeon Park hop-back (traversal case plaza_park_back) is still open over the west rail at z 53..58
	var oq := PhysicsRayQueryParameters3D.create(Vector3(-5.0, 2.2, 55.5), Vector3(-3.0, 2.2, 55.5)); oq.collision_mask = zone
	_check("the west rail's park hop-back (z 55.5) has no guard", sp.intersect_ray(oq).is_empty())
	# the collapsed gap (z 67..72) is still open: a ray down finds nothing
	var gq := PhysicsRayQueryParameters3D.create(Vector3(0.0, 3.0, 69.5), Vector3(0.0, -8.0, 69.5)); gq.collision_mask = 1
	_check("the collapsed gap (z 69.5) is still open", sp.intersect_ray(gq).is_empty())
	# the sign
	var sign_ok := false; var bulb_ok := false
	for l in L.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		if lb.text.begins_with("OFF-WORLD"):
			sign_ok = not lb.shaded
			for m in L.find_children("*", "MeshInstance3D", false, false):
				var mi := m as MeshInstance3D
				if (mi.mesh is SphereMesh or mi.has_meta("bulb531")) and absf(mi.global_position.x - lb.global_position.x) < 0.2 and mi.global_position.y > lb.global_position.y + 0.9: bulb_ok = true
	_check("off-world sign: lettering unshaded", sign_ok)
	_check("off-world sign: bulb raised clear of the board", bulb_ok)
	print("[walk162-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
