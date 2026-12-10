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
	await get_tree().process_frame
	await get_tree().process_frame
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
	await get_tree().create_timer(0.8).timeout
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
