extends Node
## collect324 real-level log (`--collect324-log` together with --story-auto / --enemy-test): per story zone, for every combat pickup:
## collected / lost (vanished more than 2.2 m from Vesk) / orbit (pulled more than 1.5 s within 6 m of him and still not in) / stall
## (not moving more than 0.05 m for 1 s while it is meant to be pulled and is within 12 m) / wallcross (its step crossed a wall or rail).
## Orbit and stall events print a few samples of position, velocity and distance. Table every 90 s and at exit.
var _t := 0.0
var _rec := {}
var _zones := {}
var _rep := 90.0
var _samples := 0

func _ready() -> void:
	process_priority = 400

func _zone() -> String:
	var s = Game.story
	if s and s.get("zones") is Array and int(s.index) >= 0 and int(s.index) < (s.zones as Array).size():
		return str((s.zones as Array)[int(s.index)].get("id", "z"))
	return "free"

func _physics_process(dt: float) -> void:
	var cb = Game.combat
	if cb == null or Game.player == null: return
	_t += dt
	_rep -= dt
	if _rep <= 0.0: _rep = 90.0; _print()
	var tp: Vector3 = Game.player.global_position + Vector3(0, 0.8, 0)
	var now := {}
	for p in cb.pickups:
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id(); now[id] = true
		var pos := n.global_position
		var r: Dictionary = _rec.get(id, {})
		if r.is_empty():
			r = { z = _zone(), prev = pos, near_t = 0.0, still_t = 0.0, orbit = false, stall = false, cross = false, kind = p.kind, hist = [] }
			_rec[id] = r
		var d := pos.distance_to(tp)
		var eligible: bool = float(p.t) > float(p.get("pull", 0.5)) and not p.has("c324_held")
		if eligible and d < 6.0: r.near_t += dt
		elif d >= 6.0: r.near_t = 0.0
		if eligible and d < 12.0 and d > 1.0 and pos.distance_to(r.prev) < 0.05 * (dt / 0.0167): r.still_t += dt
		else: r.still_t = 0.0
		if (pos - r.prev).length() > 0.02:
			var q := PhysicsRayQueryParameters3D.create(r.prev, pos); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
			var h := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
			if h and absf((h.normal as Vector3).y) < 0.6: r.cross = true
		(r.hist as Array).append([snappedf(_t, 0.1), pos, p.vel, d])
		if (r.hist as Array).size() > 40: (r.hist as Array).pop_front()
		if r.near_t > 1.5 and not r.orbit: r.orbit = true; _dump("ORBIT", r)
		if r.still_t > 1.0 and not r.stall: r.stall = true; _dump("STALL", r)
		r.prev = pos; r.last_d = d
	for id in _rec.keys():
		if now.has(id): continue
		var r: Dictionary = _rec[id]; _rec.erase(id)
		var z: Dictionary = _zones.get(r.z, { n = 0, coll = 0, lost = 0, orbit = 0, stall = 0, cross = 0 })
		z.n += 1
		if float(r.get("last_d", 0.0)) < 2.2: z.coll += 1
		else: z.lost += 1
		if r.orbit: z.orbit += 1
		if r.stall: z.stall += 1
		if r.cross: z.cross += 1
		_zones[r.z] = z

func _dump(what: String, r: Dictionary) -> void:
	_samples += 1
	if _samples > 12: return
	var h: Array = r.hist
	var out := "[collect324-real] %s %s %s samples (t, pos, vel, dist):" % [what, r.z, r.kind]
	for i in range(0, h.size(), 6): out += " (%.1f %s %s %.1f)" % [h[i][0], _v(h[i][1]), _v(h[i][2]), h[i][3]]
	print(out)

func _v(v: Vector3) -> String: return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z]

func _print() -> void:
	print("[collect324-real] TABLE zone: n collected lost orbit stall wallcross")
	for k in _zones.keys():
		var z: Dictionary = _zones[k]
		print("[collect324-real] ROW %s: %d %d %d %d %d %d" % [k, z.n, z.coll, z.lost, z.orbit, z.stall, z.cross])

func _exit_tree() -> void: _print()
