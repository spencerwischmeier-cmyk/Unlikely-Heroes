extends Node
## pickup261: sprockets, repair cells and ammo canisters (combat.pickups) land where Vesk can reach them, show up on busy floors and
## leave tidily. Off with `--no-pickup261`; `--pickup261-log` prints every drop's life (spawn, rest spot, outcome) and a per-fight table.
## Found with the log over story-auto and --et-bot fights (see /mnt/project-files/manager/pickup261/report.md):
##   - combat.gd moves a drop by gravity and only looks 0.42 m down for a floor, so a drop falling faster than ~25 m/s (a high spawn, a
##     toss off a crane) steps through a thin deck or crate top between frames.
##   - a drop spawned or flung inside / under a prop (bot dying against a crate, bot on a ledge) rested with its floor ABOVE it.
##   - a drop that landed off the edge of the deck (nothing under it, below the deck it came from) fell to -40 and vanished.
##   - a lying cell or canister sat dull on dark or grassy floor with nothing to find it by.
## Now (all after combat.gd's own step; combat.gd is untouched):
##   SWEEP   each frame a ray from last position to this one; a floor crossed in between puts the drop on it (bounce kept).
##   LIFT    a drop that is born, or comes to rest, inside a solid body (a point query; one resting under a low deck is left alone) is lifted onto that surface.
##   EDGE    a drop that has dropped more than 3 m below its spawn height with no floor under it, or is about to cross -30,
##           is set down beside Vesk (cell / canister) or let to stream to him (sprocket: it already homes in after 2.2 s).
##   GLINT   a cell or canister lying still more than 1.2 s swells and shrinks slowly (x1.0-1.4) and winks a few gold-white sparks every 1.6-2.4 s (cheap, no lights), so it is
##           found on busy floor; a lying sprocket glints at the same pace once it is more than 4 m from Vesk (outside the pull).
##   MAGNET  combat.gd's pull is already smooth (a 10/s velocity lerp, biggest step 1.8 m/s a frame in the check); a drop that has been
##           flying toward Vesk more than 3 s without arriving (orbiting) is sent straight in.
## Cost: a ray per moving drop per physics frame (drops live ~2 s), a few float ops per lying drop.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pickup261")
static var LOG: bool = OS.get_cmdline_user_args().has("--pickup261-log")

var _seen := {}            # node id -> record
var _fights := {}          # label -> counts
var _t := 0.0
var _hist: Array = []      # player positions every 0.25 s: [t, pos]
var _hist_t := 0.0
var _rep := 90.0
var _fix := { sweep = 0, lift = 0, edge = 0, glint = 0, eased = 0 }
var _all := { spawned = 0, collected = 0, lost = 0, sunk = 0, tunnel = 0, edge = 0, orbit = 0, jolt = 0 }

func _ready() -> void:
	process_priority = 200
	if LOG: print("[pickup261] log on, fixes ", "ON" if ON else "OFF")

func _label() -> String:
	var s = Game.story
	if s and s.get("zones") is Array and int(s.index) >= 0 and int(s.index) < (s.zones as Array).size():
		return str((s.zones as Array)[int(s.index)].get("id", "z%d" % int(s.index)))
	return "free"

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	if Game.player: q.exclude = [Game.player.get_rid()]   # collect324: Vesk's own body is no floor
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)

func _physics_process(dt: float) -> void:
	var cb = Game.combat
	if cb == null or Game.player == null: return
	_t += dt
	var pp: Vector3 = Game.player.global_position
	if LOG: _rep -= dt; if _rep <= 0.0: _rep = 90.0; _report()
	_hist_t -= dt
	if _hist_t <= 0.0:
		_hist_t = 0.25; _hist.append([_t, pp])
		while _hist.size() > 0 and _t - float(_hist[0][0]) > 40.0: _hist.pop_front()
	var now := {}
	for p in cb.pickups:
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id()
		now[id] = true
		var pos := n.global_position
		var r: Dictionary = _seen.get(id, {})
		if r.is_empty():
			r = { kind = p.kind, spawn = pos, prev = pos, t0 = _t, label = _label(), mind = INF, rest = false, flags = {}, glint = randf_range(0.6, 1.6),
				  homing_t = 0.0, last_pp = pp }
			_seen[id] = r; _all.spawned += 1
			if LOG: print("[pickup261] spawn %s %s at %s v=%s" % [p.kind, r.label, _v(pos), _v(p.vel)])
		var prev: Vector3 = r.prev
		var homing := _homing(p, pos, pp)
		# SWEEP: a floor between last frame and now
		if ON and not homing and (p.vel as Vector3).y <= 0.0 and prev.y > pos.y + 0.05:
			var h := _ray(prev + Vector3(0, 0.25, 0), pos - Vector3(0, 0.1, 0))
			if h and (h.normal as Vector3).y > 0.3 and pos.y < (h.position as Vector3).y + 0.06:
				pos.y = (h.position as Vector3).y + 0.12
				p.vel.y = absf(p.vel.y) * 0.4 if absf(p.vel.y) > 2.0 else 0.0
				p.vel.x *= 0.7; p.vel.z *= 0.7
				n.global_position = pos; _fix.sweep += 1
				if not r.flags.has("tunnel"): r.flags.tunnel = true; _all.tunnel += 1
		# after combat's own bounce a very fast fall is what tunnelled; record the raw fall for the log
		var v: Vector3 = p.vel
		var resting: bool = Vector2(v.x, v.z).length() < 0.6 and absf(v.y) < 2.0 and float(p.t) > 0.8 and not homing
		r.rest = resting
		# LIFT: inside / under a thin prop
		if resting or float(p.t) < 0.05:
			var inside := _inside(pos)
			if inside:
				var up := _ray(pos + Vector3(0, 3.0, 0), pos)
				if not r.flags.has("sunk"): r.flags.sunk = true; _all.sunk += 1; if LOG: print("[pickup261] sunk %s %s at %s" % [p.kind, r.label, _v(pos)])
				if ON and up and (up.position as Vector3).y > pos.y:
					pos.y = (up.position as Vector3).y + 0.12; n.global_position = pos; p.vel = Vector3.ZERO; _fix.lift += 1
		# EDGE: fell well below where it came from with nothing under it
		if not homing and pos.y < float(r.spawn.y) - 3.0 and pos.y < pp.y - 6.0 and (p.vel as Vector3).y < -6.0 and not r.flags.has("edge"):
			var g := _ray(pos + Vector3(0, 0.3, 0), pos - Vector3(0, 4.0, 0))
			if not g:
				r.flags.edge = true; _all.edge += 1
				if LOG: print("[pickup261] edge %s %s at %s (spawn %s)" % [p.kind, r.label, _v(pos), _v(r.spawn)])
				if ON:
					_fix.edge += 1
					var a := randf() * TAU
					var land := _floor_near(pp + Vector3(sin(a), 0, cos(a)) * randf_range(1.4, 2.2), pp)
					if p.kind != "nut":   # a sprocket already streams in to Vesk after 2.2 s
						n.global_position = land + Vector3(0, 0.5, 0); p.vel = Vector3.ZERO; pos = n.global_position
		# MAGNET: no orbit
		if homing:
			r.homing_t = float(r.homing_t) + dt
			var d := pos.distance_to(pp + Vector3(0, 0.8, 0))
			if ON:
				# orbiting: more than 3 s of homing and still not within 2 m
				if float(r.homing_t) > 3.0 and d > 0.75:
					p.vel = (pp + Vector3(0, 0.8, 0) - pos).normalized() * 16.0; if not r.flags.has("orbit"): r.flags.orbit = true; _all.orbit += 1; _fix.eased += 1
			else:
				if float(r.homing_t) > 3.0 and d > 0.75 and not r.flags.has("orbit"): r.flags.orbit = true; _all.orbit += 1
		else:
			r.homing_t = 0.0
		# GLINT: lying still: a wink so it can be found, and a slow swell (cells / canisters, 1.0 -> 1.4) so they read on a busy floor
		if ON and resting and p.kind != "nut" and float(p.t) > 1.0 and float(p.t) < 23.4:
			n.scale = Vector3.ONE * (1.2 + 0.2 * sin(_t * 4.0 + float(r.glint) * 9.0))
		if ON and resting and float(p.t) > 1.2 and (p.kind != "nut" or pos.distance_to(pp) > 4.0) and pos.y > -30.0:
			r.glint = float(r.glint) - dt
			if float(r.glint) <= 0.0:
				r.glint = randf_range(1.6, 2.4)
				if pos.distance_to(pp) < 55.0:
					FX.sparks(pos + Vector3(0, 0.15, 0), Color(1.0, 0.95, 0.7) if p.kind == "nut" else (Color(0.6, 1.0, 0.8) if p.kind == "cell" else Color(1.0, 0.75, 0.4)), 3, 1.6)
					_fix.glint += 1
		r.mind = minf(float(r.mind), pos.distance_to(pp + Vector3(0, 0.8, 0)))
		r.prev = n.global_position
		r.last_pos = n.global_position; r.last_pp = pp; r.last_t = float(p.t)
		if r.rest and not r.has("rest_pos"): r.rest_pos = r.last_pos; r.rest_t = _t
	# anything that disappeared
	for id in _seen.keys():
		if now.has(id): continue
		var r: Dictionary = _seen[id]
		_seen.erase(id)
		var near := (r.last_pos as Vector3).distance_to((r.last_pp as Vector3) + Vector3(0, 0.8, 0)) < 2.2
		var out := "collected" if near else ("fell" if (r.last_pos as Vector3).y < -35.0 else "expired")
		var f: Dictionary = _fights.get(r.label, { spawned = 0, collected = 0, lost = 0, fell = 0, sunk = 0, edge = 0, tunnel = 0, rest_far = 0 })
		f.spawned += 1
		if out == "collected": f.collected += 1; _all.collected += 1
		else:
			f.lost += 1; _all.lost += 1
			if out == "fell": f.fell += 1
			if LOG: print("[pickup261] LOST %s %s %s rest=%s mind=%.1f life=%.1f spawn=%s" % [r.kind, r.label, out, _v(r.get("rest_pos", r.last_pos)), r.mind, float(r.last_t), _v(r.spawn)])
		for k in ["sunk", "edge", "tunnel"]: if r.flags.has(k): f[k] += 1
		_fights[r.label] = f
		if LOG: print("[pickup261] end %s %s %s mind=%.1f flags=%s" % [r.kind, r.label, out, r.mind, r.flags.keys()])

## is this pickup in combat.gd's homing branch right now (same test as combat.gd)
func _homing(p: Dictionary, pos: Vector3, pp: Vector3) -> bool:
	var d := pos.distance_to(pp + Vector3(0, 0.8, 0))
	var mg: float = Game.combat.magnet
	return float(p.t) > float(p.get("pull", 0.5)) and (d < (10.0 if p.kind == "nut" else 3.5) * mg or (p.kind == "nut" and float(p.t) > 2.2))

## is this point inside a solid body (layer 1)? A drop lying under a low deck or bench is not, and is left alone.
func _inside(at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new(); q.position = at; q.collision_mask = 1; q.collide_with_bodies = true
	if Game.player: q.exclude = [Game.player.get_rid()]
	return not get_viewport().get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()

func _floor_near(at: Vector3, pp: Vector3) -> Vector3:
	var h := _ray(Vector3(at.x, pp.y + 1.5, at.z), Vector3(at.x, pp.y - 2.5, at.z))
	return (h.position as Vector3) if h else pp

func _v(v: Vector3) -> String: return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z]

func _exit_tree() -> void:
	if LOG: _report()

func _report() -> void:
	print("[pickup261] RESULT ", _all, " fixes ", _fix)
	for k in _fights.keys(): print("[pickup261] FIGHT %s %s" % [k, _fights[k]])
