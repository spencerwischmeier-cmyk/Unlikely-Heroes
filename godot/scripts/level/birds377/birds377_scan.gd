extends Node
## birds377 perch scan (dev: `--birds377-scan=<file>`, with --no-title --no-bots --no-cutscenes --no-capture --no-batch
## --no-birds377; writes <file> and quits). Over every island of level 1, a 1 m grid of down-rays (layer 1) finds raised
## tops (over 0.9 m above the island floor, flat, a still StaticBody3D, not a belt, lift or crane) whose drawn surface
## (the logger's triangle check: every visible mesh near it) is within 3 cm of the collider, with nothing drawn or solid in
## the 1.2 m over it, and an edge (the top ends within 45 cm on some side): where a bird would sit. Prints one line per
## perch: area, position, the yaw facing off the edge. birds377_spots.gd is picked from it (tools/pick_spots.py).
const LOG := "res://scripts/level/birds377/birds377_log.gd"   # mem616: a dev script, loaded only when its flag is given
var out := ""
var t := 0.0
var done := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--birds377-scan="): out = a.substr(16)
	if out == "": queue_free()

func _process(dt: float) -> void:
	t += dt
	if done or t < 45.0: return
	done = true
	_scan()
	get_tree().quit()

func _scan() -> void:
	var L = Game.level
	var lib = Game.main.get_node_or_null("Liberation")
	var lg = load(LOG).new()
	lg.views = []
	var space: PhysicsDirectSpaceState3D = (L as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1
	var f := FileAccess.open(out, FileAccess.WRITE)
	var n := 0
	var seen := {}
	for isl in L.islands:
		var r: Rect2 = L.islands[isl]
		var fh: float = float(L.heights.get(isl, 0.0))
		var x := r.position.x + 0.5
		while x < r.end.x:
			var z := r.position.y + 0.5
			while z < r.end.y:
				var key := Vector2i(floori(x), floori(z))
				if seen.has(key): z += 1.0; continue
				seen[key] = true
				q.from = Vector3(x, fh + 22.0, z); q.to = Vector3(x, fh - 1.0, z)
				var h := space.intersect_ray(q)
				z += 1.0
				if h.is_empty(): continue
				var hp: Vector3 = h.position
				if hp.y < fh + 0.9 or (h.normal as Vector3).y < 0.95: continue
				var col = h.collider
				if not (col is StaticBody3D): continue
				var nm := String((col as Node).name).to_lower() + String((col as Node).get_parent().name).to_lower()
				if ["belt", "conveyor", "lift", "crane", "jib", "hook", "elevator", "platform", "door", "gate"].any(func(w): return nm.contains(w)): continue
				# drawn surface there
				var top: float = lg.vis_top(hp + Vector3(0, 0.02, 0), 0.25, 0.4)
				if top == -INF or absf(top - hp.y) > 0.03: continue
				# nothing over it (drawn or solid)
				if lg.vis_top(hp + Vector3(0, 1.25, 0), 0.0, 1.17) != -INF: continue
				q.from = hp + Vector3(0, 0.05, 0); q.to = hp + Vector3(0, 1.3, 0)
				if not space.intersect_ray(q).is_empty(): continue
				# an edge: some side drops away within 45 cm
				var edge := Vector3.ZERO
				for dv in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
					q.from = hp + dv * 0.45 + Vector3(0, 0.3, 0); q.to = hp + dv * 0.45 + Vector3(0, -0.8, 0)
					if space.intersect_ray(q).is_empty(): edge = dv; break
				if edge == Vector3.ZERO: continue
				var area: String = lib.area_at(hp) if lib else ""
				f.store_line("%s\t%.2f\t%.3f\t%.2f\t%.2f\t%.1f\t%s" % [area, hp.x, hp.y, hp.z, atan2(-edge.x, -edge.z), hp.y - fh, nm.substr(0, 40)])
				n += 1
			x += 1.0
	f.close()
	print("[birds377-scan] perches ", n, " -> ", out)
