extends Node
## debris236 checks. `--debris236-test` (with --no-title --no-cutscenes --no-bots --save=<name>): Vesk stands in the Dock Plaza;
## 12 repair cells are dropped 9 m away (a long brawl's pile), then a scrap burst on top of a crate stack's edge.
## Checks: the cap starts fading the extras (at most 8 lie about at full size), every cell shrinks before it is freed (none
## vanishes at full size), a finished zone starts the fade of what is left within 15 s, and scrap bits that land rest on the floor
## under them (not above, not below). Prints "[debris236-test] ALL PASS" or the failures, then quits.
const SB := preload("res://scripts/chars/scrap_burst.gd")
var fails := 0

func _ready() -> void:
	_run.call_deferred()

func _ok(c: bool, what: String) -> void:
	print("[debris236-test] ", "PASS " if c else "FAIL ", what)
	if not c: fails += 1

func _wait(s: float) -> void:
	var e := 0.0
	while e < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		e += get_process_delta_time()

func _run() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--debris236-shots="): await _shots(a.substr(18)); _end(); return
	var D: Node = Game.level.get_node_or_null("Debris236")
	var cb = Game.combat
	if D == null or cb == null:
		_ok(false, "Debris236 and combat present"); _end(); return
	var pl = Game.player
	pl.global_position = Vector3(0, 0.1, 22); pl.velocity = Vector3.ZERO
	await _wait(2.0)
	pl.global_position = Vector3(0, 0.1, 22); pl.velocity = Vector3.ZERO
	# a pile of cells
	for i in 12: cb.drop_cell(Vector3(-9.0 + (i % 4) * 0.8, 1.0, 30.0 + (i / 4) * 0.8))
	var cells: Array = cb.pickups.filter(func(p): return p.kind == "cell")
	# every one shrinks before it goes (watched from the drop on)
	var smallest: Array = []
	for p in cells: smallest.append(9.0)
	var popped := 0
	var t := 0.0
	var capped := false
	var gone_t: Array = []
	for p in cells: gone_t.append(-1.0)
	while t < 31.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		t += get_process_delta_time()
		if t >= 3.0 and not capped:
			capped = true
			var full := 0
			for p in cells: if is_instance_valid(p.node) and float(p.t) < 25.0 - 1.5: full += 1
			_ok(full <= 8, "cap: at most 8 cells lying at full life (%d)" % full)
		for i in cells.size():
			if is_instance_valid(cells[i].node): smallest[i] = minf(float(smallest[i]), (cells[i].node as Node3D).scale.x)
			elif gone_t[i] < 0.0: gone_t[i] = t; print("[debris236-test] cell %d freed at +%.2f s, age %.2f, pos %s, d %.1f" % [i, t, float(cells[i].t), cells[i].node, 0.0])
	for i in cells.size():
		if is_instance_valid(cells[i].node): continue
		if float(smallest[i]) > 0.3: popped += 1; print("[debris236-test] cell %d gone, smallest scale %.2f" % [i, smallest[i]])
	_ok(popped == 0, "every cell shrank before it was freed (%d vanished at size)" % popped)
	# a finished zone: what lies near starts fading within 15 s
	cells.clear()
	for i in 3: cb.drop_cell(Vector3(-9.0 + i, 1.0, 30.0))
	cells = cb.pickups.filter(func(p): return p.kind == "cell")
	Game.objective_done.emit("debris236_test")
	await _wait(17.5)
	var fading := 0
	for p in cells: if is_instance_valid(p.node) and float(p.t) >= 25.0 - 1.5: fading += 1
	for p in cells: if not is_instance_valid(p.node): fading += 1
	_ok(fading == cells.size(), "after a finished zone the leftovers start fading by 15 s (%d of %d)" % [fading, cells.size()])
	# scrap bits rest on the floor under them
	var b: Node3D = SB.burst(Game.level, Vector3(-6.0, 1.2, 26.0), 1.0, [], 14)
	var bad := 0; var landed := 0
	var seen := {}       # node -> true
	var e := 0.0
	while e < 1.8 and is_instance_valid(b):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		e += get_process_delta_time()
		if not is_instance_valid(b): break
		for p in b.pieces:
			var n: Node3D = p.node
			if not is_instance_valid(n) or seen.has(n) or absf((p.vel as Vector3).y) > 0.001 or float(p.life) < 0.3: continue
			seen[n] = true; landed += 1
			var q := PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, 0.3, 0), n.global_position + Vector3(0, -3, 0)); q.collision_mask = 1
			var h := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
			if not h or absf(preload("res://scripts/level/g908/g908.gd").base(p, n) + 0.04 - (h.position as Vector3).y) > 0.2:
				bad += 1
				print("[debris236-test] bit off at %s floor %s g236 %s" % [n.global_position.snapped(Vector3(.01, .01, .01)), (h.position as Vector3).y if h else "none", p.get("g236", "-")])
	_ok(landed == 0 or bad == 0, "scrap bits that landed rest on the floor under them (%d of %d off)" % [bad, landed])
	print("[debris236-test] stats ", D.stats)
	_end()

## a fight's aftermath by the crates and benches near the fountain, from a fixed camera: +1 s, +30 s, +90 s
func _shots(prefix: String) -> void:
	var pl = Game.player
	pl.global_position = Vector3(6, 0.1, 40); pl.velocity = Vector3.ZERO
	var cam := Camera3D.new(); cam.fov = 60.0
	Game.level.add_child(cam)
	cam.global_position = Vector3(-2.0, 3.2, 33.0)
	cam.look_at(Vector3(-7.0, 0.4, 26.0))
	cam.current = true
	if Game.hud: Game.hud.visible = false
	await _wait(3.0)
	var cb = Game.combat
	for i in 5: cb.drop_cell(Vector3(-9.0 + i * 0.9, 1.0, 27.0))
	for i in 3: cb.drop_ammo(Vector3(-6.0 + i * 0.9, 1.0, 25.0))
	for k in 6:
		SB.burst(Game.level, Vector3(-9.0 + k * 1.2, 1.0 + (k % 2) * 0.6, 24.5 + (k % 3)), 1.0, [], 14)
		FX.death_burst(Vector3(-9.0 + k * 1.2, 1.0, 24.5 + (k % 3)), 1.0)
		await _wait(0.15)
	Game.objective_done.emit("debris236_shots")
	for e in [[0.6, "a"], [30.0, "b"], [90.0, "c"]]:
		await _wait(float(e[0]) - (0.0 if e[1] == "a" else (0.6 if e[1] == "b" else 30.0)))
		Game.level.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, e[1]])
		print("[debris236-test] shot %s" % e[1])

func _end() -> void:
	print("[debris236-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit()
