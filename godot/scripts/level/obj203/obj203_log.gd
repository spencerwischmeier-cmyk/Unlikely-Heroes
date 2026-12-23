extends Node
## obj203 dev log (`--obj203-log`, run with --story-auto --no-cutscenes): for every objective the story sets it prints the HUD text,
## where the HUD marker / beacon points (Wayfinding.target(), 2 m above the goal), the distance and height from Vesk, whether a
## ray from Vesk's eye reaches the goal (walls in the way), and on zone entry whether the goal is in line of sight on arrival.
## Pure logging: changes nothing.

func _ready() -> void:
	Game.objective_set.connect(_on_obj)
	Game.zone_entered.connect(_on_enter)

func _wf() -> Node:
	return Game.main.get_node_or_null("Wayfinding") if Game.main else null

func _los(from: Vector3, to: Vector3) -> String:
	var sp: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.7, 0), to, 1)
	var h := sp.intersect_ray(q)
	if h.is_empty() or (h.position as Vector3).distance_to(to) < 1.5: return "clear"
	return "BLOCKED by %s at %s" % [str(h.collider.name), str((h.position as Vector3).snapped(Vector3(0.1, 0.1, 0.1)))]

func _on_obj(id: String, text: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var st = Game.story
	var wf := _wf()
	var t = Game.hud._objective_world() if Game.hud else null
	var p: Vector3 = Game.player.global_position
	var s := "[obj203] OBJ %-14s cur=%s \"%s\"" % [id, st.current_id() if st else "?", text]
	if t == null: s += "  marker=none (active=%s)" % str(st.active if st else "?")
	else:
		var g: Vector3 = (t as Vector3) - Vector3(0, 2, 0)
		s += "  marker=%s dist=%.0f dy=%.1f los=%s" % [str(g.snapped(Vector3(0.1, 0.1, 0.1))), p.distance_to(g), g.y - p.y, _los(p, g + Vector3(0, 1.2, 0))]
	print(s)

func _on_enter(id: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.8): return
	var st = Game.story
	if st == null: return
	var z: Dictionary = st.zones[st.index] if st.index >= 0 and st.index < st.zones.size() else {}
	var p: Vector3 = Game.player.global_position
	var s := "[obj203] ENTER %-14s at %s kind=%s" % [id, str(p.snapped(Vector3(0.1, 0.1, 0.1))), z.get("kind", "fight")]
	var goals: Array = []
	for sw in st.switches: if is_instance_valid(sw) and not sw.dead: goals.append(sw.global_position)
	for g: Vector3 in goals: s += "\n      switch %s dist=%.0f los=%s" % [str(g.snapped(Vector3(0.1, 0.1, 0.1))), p.distance_to(g), _los(p, g + Vector3(0, 1.2, 0))]
	s += "  alive=%d" % (st.alive.size() if "alive" in st else -1)
	print(s)

## `--obj203-ray=x1,y1,z1,x2,y2,z2` (repeatable, with --obj203-log): after the level has settled, prints what the ray hits, then quits.
func _process(_d: float) -> void:
	_f += 1
	if OS.get_cmdline_user_args().has("--obj203-test"):
		if _f >= 150 and Game.story and Game.story.zones.size() > 0 and Game.player: _test(); set_process(false)
		elif _f > 3000: print("[obj203-test] FAIL story never came up"); get_tree().quit(1)
		return
	if _f != 150: return
	var n := 0
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--obj203-ray="): continue
		n += 1
		var v := a.substr(13).split_floats(",")
		var A := Vector3(v[0], v[1], v[2]); var B := Vector3(v[3], v[4], v[5])
		var sp: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(A, B, 1))
		if h.is_empty(): print("[obj203] ray %s -> %s: clear" % [str(A), str(B)]); continue
		var c: Node = h.collider
		var chain := []
		var q: Node = c
		for i in 5:
			if q == null: break
			chain.append(q.name); q = q.get_parent()
		print("[obj203] ray %s -> %s: hit %s at %s chain %s" % [str(A), str(B), c.get_class(), str(h.position), str(chain)])
	if n > 0: get_tree().quit()

var _f := 0

## `--obj203-test` (headless, run as --no-title --no-cutscenes --story-from=yard_gate, without --no-bots): with the dish aligned (story at yard_gate), the marker must stand on the
## dish-deck rail start while Vesk is on the deck ~10 m off, and switch to the gate once he is on the rail or has dropped another way.
func _test() -> void:
	var st = Game.story; var wf := _wf()
	var gi := -1
	for i in st.zones.size(): if st.zones[i].id == "yard_gate": gi = i
	var fails := 0
	if gi < 0 or wf == null: print("[obj203-test] FAIL no yard_gate zone / wayfinding gi=%d wf=%s zones=%d" % [gi, str(wf), st.zones.size()]); get_tree().quit(1); return
	st.index = gi; st.active = false
	var rail := Vector3(20.0, 20.5, -50.6)
	var gate: Vector3 = wf._zone_goal(st.zones[gi])
	var cases := [["on deck 10 m from rail start", Vector3(20, 20.5, -40.6), rail], ["on the rail (mid ride)", Vector3(12.5, 12.6, -71), gate],
		["dropped down another way", Vector3(30, 0.5, -75), gate], ["at the gate", Vector3(0, 0.1, -100), gate]]
	for c in cases:
		wf.via_i = 0
		Game.player.global_position = c[1]
		var t = Game.hud._objective_world()
		var want: Vector3 = (c[2] as Vector3) + Vector3(0, 2, 0)
		var ok: bool = t != null and (t as Vector3).distance_to(want) < 0.2
		if not ok: fails += 1
		print("[obj203-test] %s %s: marker %s want %s" % ["PASS" if ok else "FAIL", c[0], str(t), str(want)])
	# one walk: deck, then onto the rail, without resetting: it must not go back to the deck
	wf.via_i = 0
	Game.player.global_position = Vector3(20, 20.5, -40.6); wf.target()
	Game.player.global_position = Vector3(12.5, 12.6, -71); var t2 = wf.target()
	Game.player.global_position = Vector3(20, 20.5, -40.6); var t3 = wf.target()
	var ok2: bool = t2 != null and (t2 as Vector3).distance_to(gate + Vector3(0, 2, 0)) < 0.2 and t3 != null and (t3 as Vector3).distance_to(gate + Vector3(0, 2, 0)) < 0.2
	if not ok2: fails += 1
	print("[obj203-test] %s sequential walk stays on the gate once past the rail" % ["PASS" if ok2 else "FAIL"])
	print("[obj203-test] %s (%d fails)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
