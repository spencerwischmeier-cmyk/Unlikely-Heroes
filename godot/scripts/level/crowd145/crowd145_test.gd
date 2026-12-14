extends Node
## `--crowd145-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the corner cutting on the real crowd.
##   - paths were cut (corners found, most cut) and no cut point sits on unwalkable ground
##   - people still arrive: walkers keep walking, nobody stalls (path never empty while walking)
##   - travelling ambient citizens (if any near) have their clip speed matched to ground speed
var D: Node
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[crowd145-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

## `--crowd145-secs=<s>` (default 30): watch the walkers longer, e.g. 200 to span the end of clip231's sliced grid
## build (~80 s in on the cloud box), when the grid's blocked cells change under the walkers
static func _secs() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowd145-secs="): return float(a.substr(16))
	return 30.0

func _init() -> void:
	process_priority = 200

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 3000:
		if Game.player != null and D.crowd != null and D.crowd.get("ready_") == true and D.crowd.people.size() > 10: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if D.crowd == null: D.crowd = D.get_parent().get_node_or_null("Panic/Crowd")
	_check("crowd found", D.crowd != null and D.crowd.get("ready_") == true)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	var bad := 0
	var checked := 0
	var el := 0.0
	var hop := 0.0
	var moved := {}
	var first := {}
	while el < _secs():
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt: float = minf(get_process_delta_time(), 0.05)
		el += dt; hop -= dt
		if hop <= 0.0:
			hop = 4.0
			var pick: Array = []
			for p in D.crowd.people:
				if p.state == "walk": pick.append(p)
			# (people far from Vesk stand still in their opening "react" and only wake within range: with nobody walking yet,
			# which depends on where Vesk stood when the crowd came up, go to someone so they start; no longer a start-state gamble)
			if pick.is_empty(): pick = D.crowd.people.filter(func(q): return q.state != "gone")
			if not pick.is_empty():
				pl.global_position = (pick[randi() % pick.size()].node as Node3D).global_position + Vector3(0, 0.1, 6.0)
		for p in D.crowd.people:
			# (want_path: clip231 re-blocked cells, this path is dropped next frame; u371_last: use371's last stretch off the
			# grid onto a prop spot, checked clear of the prop by use371's own room checks)
			if p.has("c145") and p.state == "walk" and p.c145 == p.path and not p.want_path and not p.get("u371_last", false):
				var ly: Dictionary = D.crowd.layers[p.layer]
				for k in range(p.pi, p.path.size()):
					checked += 1
					if D.crowd._walk_at(ly, D.crowd._cell(ly, p.path[k])) == 0: bad += 1
			var id: int = p.node.get_instance_id()
			if not first.has(id): first[id] = p.pos
			elif p.pos.distance_to(first[id]) > 3.0: moved[id] = true
	# ambient travellers: visit each ambient citizen (they move only when Vesk is near enough to build them) and watch for movers
	var worst_slide := 0.0
	var seen := 0
	var l43: Node = D.get_parent().get_node_or_null("Life43")
	var list: Array = []
	if l43 != null:
		for g in l43.groups:
			if String(g.d.k) in ["sweep", "kids", "ferry"]: list.append(g)
	for g in list:
		seen += 1
		pl.global_position = (g.at as Vector3) + Vector3(0, 0.3, 4.0)
		for i in 90:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		print("[crowd145-test] spot %s root %s failed %s amb %d" % [g.d.k, g.root != null, g.failed, D.amb.size()])
		for i in 25:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		for r in D.amb:
			if is_instance_valid(r.n) and is_instance_valid(r.ap) and (r.n as Node3D).visible and r.v > 0.1 and not D.Life77.held(r.it) and D.REFS.has(r.ap.current_animation):
				var want: float = r.v / (D.REFS[r.ap.current_animation] * maxf((r.n as Node3D).scale.x, 0.6))
				worst_slide = maxf(worst_slide, absf(r.ap.speed_scale - clampf(want, 0.2, 2.0)))
	print("[crowd145-test] ambient visited %d of %d, travellers now %d, worst clip-speed error %.2f" % [seen, list.size(), D.stats.travellers, worst_slide])
	print("[crowd145-test] stats ", D.stats)
	_check("paths smoothed (%d paths, %d corners, %d cut)" % [D.stats.paths, D.stats.corners, D.stats.corners_cut], D.stats.paths >= 5 and D.stats.corners_cut >= 3)
	_check("corner turn eased (worst corner %.2f -> %.2f rad)" % [D.stats.worst_turn_before, D.stats.worst_turn_after], D.stats.worst_turn_after < D.stats.worst_turn_before - 0.1 or D.stats.corners_cut < 3)
	_check("every path point is on walkable ground (%d of %d bad)" % [bad, checked], bad == 0)
	_check("people keep walking (%d moved more than 3 m)" % moved.size(), moved.size() >= 5)
	_check("travelling ambient clip speed matches (switched %d, matched frames %d, worst err %.2f)" % [D.stats.switched, D.stats.matched, worst_slide], worst_slide < 0.6)
	print("[crowd145-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
