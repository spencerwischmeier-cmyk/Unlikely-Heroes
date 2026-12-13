extends Node
## knock318 probe (`--knock318-probe[=hit|crew|shock]`, add `--no-knock318` for the "before" numbers): walks the rim of every
## island rect in 3 m steps, stands Vesk 0.3 m inside a real edge (floor under him, no floor within 3 m just outside) and
## hits him from the inland side with the push the game would use (hit 6 m/s, crew 4 m/s + hop, shock 6 m/s + 3.5 up), stick at
## rest. Counts a knock-off when he ends up 3+ m below where he stood. Prints "[knock318-probe]" rows and a per-island total.
## SHORT MODE (fix343; the full walk takes more than 900 s, the beta battery's limit):
##   `--knock318-quick`        tests every 5th rim point of each island (offset 0, so each island still has points) and stops
##                             with the totals so far after 420 s of real time. Finishes well under 900 s.
##   `--knock318-sample=N`     tests every Nth rim point instead (N=1 is the full walk; the quick mode is N=5).
##   `--knock318-budget=SECS`  stop after SECS of real time (prints the totals so far, marked "partial").
## Example: `godot --headless --path . -- --no-title --no-cutscenes --no-bots --save=k318 --knock318-probe --knock318-quick`
const K := preload("res://scripts/level/knock318/knock318.gd")
const FRAMES := 50

func _ready() -> void:
	Engine.time_scale = 4.0
	_go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null or not Game.level.is_inside_tree(): await get_tree().physics_frame
	for i in 240: await get_tree().physics_frame
	var L = Game.level
	var pl: CharacterBody3D = Game.player
	var kinds := ["hit", "crew", "shock"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--knock318-probe="): kinds = [a.substr(17)]
	var ss := pl.get_world_3d().direct_space_state
	var only := Vector2.INF
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--knock318-pt="):
			var f := a.substr(14).split_floats(","); only = Vector2(f[0], f[1])
	var tot := {}; var n_all := 0; var off_all := 0
	var every := 1; var budget := 0.0; var t0 := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a == "--knock318-quick": every = 5; budget = 420.0
		if a.begins_with("--knock318-sample="): every = maxi(1, int(a.substr(18)))
		if a.begins_with("--knock318-budget="): budget = float(a.substr(18))
	var rim_i := 0; var partial := false
	Game.input_locked = false
	for nm in L.islands:
		var r: Rect2 = L.islands[nm]; var y: float = L.heights.get(nm, 0.0)
		if nm.begins_with("yard_bg") or r.size.x < 3.0 or r.size.y < 3.0: continue
		var sides := [[Vector2(r.position.x, r.position.y), Vector2(1, 0), Vector2(0, 1), r.size.x],
			[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1), r.size.x],
			[Vector2(r.position.x, r.position.y), Vector2(0, 1), Vector2(1, 0), r.size.y],
			[Vector2(r.end.x, r.position.y), Vector2(0, 1), Vector2(-1, 0), r.size.y]]
		if not tot.is_empty() and tot.size() % 1 == 0: _flush(tot)
		if partial: break
		rim_i = 0
		for sd in sides:
			var s := 0.5
			while s < sd[3]:
				var edge: Vector2 = sd[0] + sd[1] * s
				s += 4.0
				var inn: Vector2 = sd[2]
				# find the real edge along the inward normal: first inward point 0.3 m with floor, out point with none
				var found := false; var pos := Vector3.ZERO
				for d: float in [0.0, 0.4, 0.8, 1.2, 1.6, 2.0]:
					var p2 := edge + inn * (d - 0.2)
					var q := PhysicsRayQueryParameters3D.create(Vector3(p2.x, y + 2.5, p2.y), Vector3(p2.x, y - 3.0, p2.y)); q.collision_mask = 1
					var h := ss.intersect_ray(q)
					if h.is_empty() or absf(h.position.y - y) > 1.0: continue
					# floor here: is the point 0.7 m outward a drop?
					var o := p2 - inn * 0.7
					var q2 := PhysicsRayQueryParameters3D.create(Vector3(o.x, h.position.y + 0.6, o.y), Vector3(o.x, h.position.y - 3.2, o.y)); q2.collision_mask = 1
					var q3 := PhysicsRayQueryParameters3D.create(Vector3(p2.x, h.position.y + 0.5, p2.y), Vector3(o.x, h.position.y + 0.5, o.y)); q3.collision_mask = 1 | K.ZONE_LAYER
					if ss.intersect_ray(q2).is_empty():
						# a wall or guard on the way out holds him already; count those apart
						pos = Vector3(p2.x + inn.x * 0.3, h.position.y + 0.05, p2.y + inn.y * 0.3); found = true
					break
				if not found: continue
				rim_i += 1
				if every > 1 and (rim_i - 1) % every != 0: continue
				if budget > 0.0 and (Time.get_ticks_msec() - t0) / 1000.0 > budget: partial = true; break
				if only != Vector2.INF and Vector2(pos.x, pos.z).distance_to(only) > 2.0: continue
				for kind in kinds:
					var res := await _try(pl, pos, Vector3(inn.x, 0, inn.y), kind)
					if res < 0: continue
					n_all += 1
					if not tot.has(nm): tot[nm] = [0, 0]
					tot[nm][0] += 1
					if res == 1: tot[nm][1] += 1; off_all += 1
					if res == 1 or OS.get_cmdline_user_args().has("--knock318-all"): print("[knock318-probe] %s %s at %s %s" % [nm, kind, pos, "KNOCKED OFF" if res == 1 else "held"])
	_flush(tot)
	print("[knock318-probe-sum] ALL on=%s tests=%d knocked-off=%d%s sample=1/%d in %.0f s" % [K.on(), n_all, off_all, " (partial: budget reached)" if partial else "", every, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()

func _try(pl: CharacterBody3D, pos: Vector3, inn: Vector3, kind: String) -> int:
	pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	for i in 6: await get_tree().physics_frame
	var y0 := pl.global_position.y
	if not pl.is_on_floor() or y0 < pos.y - 0.3: return -1     # not a standable spot (slid off while settling)
	Game.combat.invuln = 0.0; Game.combat.hull = Game.combat.max_hull
	var from := pl.global_position + inn * 1.5
	if kind == "hit": Game.combat.hurt_player(1, from, true)
	else:
		var out := -inn
		var k := out * 4.0 + Vector3(0, 2.5, 0) if kind == "crew" else out * 6.0 + Vector3(0, 3.5, 0)
		pl.velocity += K.push(pl, k, kind)
	var off := false
	for i in FRAMES:
		await get_tree().physics_frame
		if pl.global_position.y < y0 - 3.0: off = true; break
	Game.combat.hull = Game.combat.max_hull
	return 1 if off else 0

var _printed := {}
func _flush(tot: Dictionary) -> void:
	for nm in tot:
		if _printed.get(nm, "") != str(tot[nm]): _printed[nm] = str(tot[nm]); print("[knock318-probe-sum] %s tests=%d knocked-off=%d" % [nm, tot[nm][0], tot[nm][1]])
