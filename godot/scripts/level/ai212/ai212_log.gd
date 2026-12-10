extends Node
## ai212 snag logger (`--ai212-log`, best with `--enemy-test=zone --story-from=<zone> --et-bot --no-title`).
## Watches every live bot four times a second and prints each snag once per episode:
##   stuck    a ground bot that got nowhere (< 1 m in 4 s) while more than 4.5 m from Vesk and not stunned / lowering in
##   jitter   moved > 3 m in 2 s but ended < 0.6 m from where it started (grinding a wall, flipping back and forth)
##   fall     dropped > 2.5 m below its fight deck (or below -15) without being knocked by Vesk
##   reach    standing more than 2.5 m above / below the fight deck, or > 3 m outside its zone, for 5 s
##   inside   its body overlaps the level's solid geometry
## At the end (the scene leaves the tree) prints "[ai212] summary" with counts per kind and bot type.
const DT := 0.25
var acc := 0.0
var track := {}       # instance id -> { hist: [[t, pos]], flags: {kind: until}, kind, reach_t }
var t := 0.0
var counts := {}
var by_type := {}
var _ball := SphereShape3D.new()

var idle_end := -1.0     # --ai212-idle=<s>: Vesk stands still; after that long, where is every bot? then quit
var seen := {}           # instance id -> closest it got to Vesk

func _ready() -> void:
	_ball.radius = 0.28
	tree_exiting.connect(_summary)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--ai212-idle="): idle_end = float(a.substr(13))

func _physics_process(dt: float) -> void:
	t += dt; acc += dt
	if acc < DT: return
	acc = 0.0
	var pl: Node3D = Game.player
	if pl == null: return
	var deck_y := _deck_y()
	var live := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or not is_instance_valid(b) or b.get("dead") or not b.is_inside_tree(): continue
		var id := b.get_instance_id()
		live[id] = true
		if not track.has(id): track[id] = { hist = [], flags = {}, kind = _kind(b), reach_t = 0.0, born = t }
		var tr: Dictionary = track[id]
		var p: Vector3 = b.global_position
		(tr.hist as Array).append([t, p])
		while (tr.hist as Array).size() > 0 and t - float(tr.hist[0][0]) > 4.05: (tr.hist as Array).pop_front()
		if not seen.has(id): seen[id] = [INF, tr.kind, b.global_position]
		if t - float(tr.born) < 3.0 or (b.get("cable") != null and is_instance_valid(b.get("cable")) and (b.get("cable") as Node3D).visible and not b.is_on_floor()): seen[id][2] = b.global_position; continue     # (dropping in on a cable / just spawned)
		var flier: bool = b.get("flier") == true
		if tr.kind == "enemy_chief": continue     # (it stomps about at 6.5 m by design)
		# a Work Crew roller goes where its crew sends it (and stands / shuffles behind its barricade): only a goal it
		# can't get to counts
		var crew_idle: bool = b.get("has_goal") != null and (not b.has_goal or (Vector3(b.goal.x, p.y, b.goal.z) - p).length() < 1.5)
		var busy: bool = float(b.get("stun") if b.get("stun") != null else 0.0) > 0.0
		var d_pl := p.distance_to(pl.global_position)
		seen[id] = [minf(float(seen.get(id, [INF])[0]), d_pl), tr.kind, p]
		# stuck: 4 s of history, got nowhere, not next to Vesk
		var h: Array = tr.hist
		if not flier and not busy and not crew_idle and h.size() >= 16 and d_pl > 4.5 and (h[0][1] as Vector3).distance_to(p) < 1.0:
			_hit(b, tr, "stuck", "%.1f m from Vesk, wall %s" % [d_pl, b.is_on_wall()])
		# jitter: last 2 s path long, net short
		var path := 0.0
		var j0 := maxi(0, h.size() - 9)
		for i in range(j0 + 1, h.size()): path += (h[i][1] as Vector3).distance_to(h[i - 1][1])
		if not flier and not crew_idle and h.size() >= 9 and path > 3.0 and (h[j0][1] as Vector3).distance_to(p) < 0.6 and d_pl > 3.0:
			_hit(b, tr, "jitter", "path %.1f m net %.2f m, wall %s" % [path, (h[j0][1] as Vector3).distance_to(p), b.is_on_wall()])
		# fall
		if not flier and (p.y < deck_y - 2.5 or p.y < -15.0) and float(b.get("knocked_t") if b.get("knocked_t") != null else 0.0) <= 0.0:
			_hit(b, tr, "fall", "y %.1f deck %.1f" % [p.y, deck_y])
		# out of reach
		var out := false
		var r: Rect2 = b.get("zone") if b.get("zone") is Rect2 else Rect2()
		if r.size != Vector2.ZERO and not r.grow(3.0).has_point(Vector2(p.x, p.z)): out = true
		if not flier and b.is_on_floor() and absf(p.y - deck_y) > 2.5: out = true
		tr.reach_t = float(tr.reach_t) + DT if out else 0.0
		if float(tr.reach_t) > 5.0 and not flier: _hit(b, tr, "reach", "y %.1f deck %.1f in zone %s" % [p.y, deck_y, r.grow(3.0).has_point(Vector2(p.x, p.z)) if r.size != Vector2.ZERO else "-"])
		# inside solid geometry
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 1; q.exclude = [b.get_rid(), pl.get_rid()]
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.55, 0))
		var hits := get_viewport().get_world_3d().direct_space_state.intersect_shape(q, 2)
		if not hits.is_empty():
			var c = hits[0].collider
			_hit(b, tr, "inside", "in %s" % (_where(c) if c is Node else str(c)))
	for id in track.keys(): if not live.has(id): track.erase(id)
	if idle_end > 0.0 and t > idle_end:
		idle_end = -1.0
		var far: Array = []
		for id in live:
			var sd: Array = seen.get(id, [INF, "?", Vector3.ZERO])
			if str(sd[1]) != "enemy_chief" and float(sd[0]) > (14.0 if str(sd[1]) == "enemy_hornet" else 6.0): far.append("%s closest %.1f m now at %s" % [sd[1], sd[0], (sd[2] as Vector3).snapped(Vector3(0.1, 0.1, 0.1))])
		for b in get_tree().get_nodes_in_group("bots"):
			if b.get("state") != null:
				for hy in [0.2, 0.5, 1.0]:
					var rq := PhysicsRayQueryParameters3D.create(b.global_position + Vector3(0, hy, 0), pl.global_position + Vector3(0, hy, 0)); rq.collision_mask = b.collision_mask; rq.exclude = [b.get_rid(), pl.get_rid()]
					var rh := get_viewport().get_world_3d().direct_space_state.intersect_ray(rq)
					print("[ai212]   ray at %.1f: %s" % [hy, ("%s at %s normal %s layer %d" % [_where(rh.collider), (rh.position as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), (rh.normal as Vector3).snapped(Vector3(0.01, 0.01, 0.01)), rh.collider.collision_layer]) if not rh.is_empty() else "clear"])
				print("[ai212]   mask %d vel %s on_wall %s" % [b.collision_mask, b.velocity.snapped(Vector3(0.1, 0.1, 0.1)), b.is_on_wall()])
				print("[ai212]   %s state %s committed %s backoff %s at %s, Vesk at %s floor %s" % [_kind(b), b.get("state"), b.get("committed"), b.get("backoff"), b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), pl.get("grounded")])
		print("[ai212] idle %.0f s: %d bots up, %d never got within 6 m of Vesk: %s" % [t, live.size(), far.size(), far])
		get_tree().quit()

func _hit(b: Node3D, tr: Dictionary, kind: String, why: String) -> void:
	var fl: Dictionary = tr.flags
	if float(fl.get(kind, -1.0)) > t: fl[kind] = t + 4.0; return     # (same episode: just extend it)
	fl[kind] = t + 4.0
	counts[kind] = int(counts.get(kind, 0)) + 1
	var key := "%s %s" % [kind, tr.kind]
	by_type[key] = int(by_type.get(key, 0)) + 1
	print("[ai212] %s %s at %s  %s  state %s  (t %.1f)" % [kind, tr.kind, b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), why, b.get("state"), t])

func _kind(b: Node) -> String:
	var s: Script = b.get_script()
	return s.resource_path.get_file().get_basename() if s else b.name

func _deck_y() -> float:
	var st: Node = Game.story
	if st and st.index >= 0 and st.index < st.zones.size(): return float(st.zones[st.index].get("y", 0.0))
	return 0.0

func _summary() -> void:
	var zid := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zid = a.substr(13)
	print("[ai212] summary zone %s t %.0f: %s  by type %s" % [zid, t, counts, by_type])

func _where(c: Node) -> String:
	var parts: Array = []
	var n := c
	for i in 4:
		if n == null: break
		parts.push_front(String(n.name)); n = n.get_parent()
	var cs := ""
	for k in c.get_children(): if k is CollisionShape3D and k.shape: cs = k.shape.get_class() + (" %s" % k.shape.size if "size" in k.shape else ""); break
	return "/".join(parts) + " " + cs
