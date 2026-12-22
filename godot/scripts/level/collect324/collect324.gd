extends Node
## collect324: picking things up. Off with `--no-collect324`; the bot log is collect324_log.gd (`--collect324-log`, report in
## /mnt/project-files/manager/collect324/report.md). Found with bots that walk, run, dash, grind and jump through sprays of sprockets:
##   - A sprocket or cell that came down on Vesk's head or shoulder bounced off his own body (combat.gd's floor ray hit his capsule,
##     layer 1) and hung above him for as long as he stood still, "orbiting"; ~1 in 8 of a spray dropped at his feet. His body is out of the ray now.
##   - At a dash or a rail ride a sprocket flying at him and Vesk flying at it close at 40+ m/s, more than the 0.75 m collect radius a tick,
##     so it passed him and had to be fetched back (every sprocket of a dash spray did). Each tick the path of the sprocket relative to Vesk is
##     now swept against the collect radius (SWEEP_R); a hit is set on him and collected as normal. The same sweep takes Lucky Washers and
##     Pink Slip Pages (systems/collectibles.gd checks a 1.3 m sphere once a frame, which at 24 m/s and 30 fps skips anything 1 m off the line).
##   - Sprockets sprayed at a wall or rail flew straight through it to Vesk. Now a pull whose step crosses a wall or rail hops over it
##     (a hop point p.wp above the top, combat.gd aims at it); a wall too tall to hop holds the sprocket (p.pull parked) until there is a
##     clear line again, and the sprocket glints meanwhile (pickup261). Nothing is lost: wallet313 still returns anything that falls out.
##   - Collect sound: 60 sprockets in half a second started 60 sounds (the pool is 20 voices); combat.gd lets one start every 55 ms (the pitch
##     ladder and the HUD counter still count every one).
const O611 := preload("res://scripts/level/o611/o611.gd")
const O610 := preload("res://scripts/level/o610/o610.gd")
const SWEEP_R := 0.85
const D458 := preload("res://scripts/level/drop458/drop458.gd")   # drop458 (`--no-drop458`)
const HOP_UP := 0.9
const MAX_HOP := 9.0       # a wall taller than this above the sprocket holds it
var ON: bool = not OS.get_cmdline_user_args().has("--no-collect324")
var _prev_pp := Vector3.ZERO
var _have_prev := false
var _coll: Node = null
var _coll_t := 0.0
var _held_t := 0.0
var _finds := O610.Near.new()
var stats := { swept = 0, swept_items = 0, hops = 0, held = 0, freed = 0 }

func _ready() -> void:
	process_priority = 210

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	if Game.player: q.exclude = [Game.player.get_rid()]
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)

## distance from point `c` to the segment a-b
static func seg_dist(a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var k := 0.0 if l2 < 1e-9 else clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * k).distance_to(c)

func _physics_process(dt: float) -> void:
	var cb = Game.combat
	var pl = Game.player
	if not ON or cb == null or pl == null: return
	var pp: Vector3 = pl.global_position + Vector3(0, 0.8, 0)
	var prev := pp if not _have_prev else _prev_pp
	if (pp - prev).length() > 6.0: prev = pp      # a respawn or teleport is no sweep
	_prev_pp = pp; _have_prev = true
	_held_t -= dt
	var check_held := _held_t <= 0.0
	if check_held: _held_t = 0.25
	for p in cb.pickups:
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var pos := n.global_position
		var last: Vector3 = p.get("c324", pos)
		p["c324"] = pos
		# held behind a wall: parked until there is a line to Vesk again
		if p.has("c324_held"):
			if check_held and not _ray(pos + Vector3(0, 0.2, 0), pp):
				p.erase("c324_held"); p.pull = 0.0; p.t = maxf(float(p.t), 0.6); stats.freed += 1
			continue
		# SWEEP: the nut's path relative to Vesk's passes within SWEEP_R this tick
		if float(p.t) > 0.3 and pos.distance_to(pp) < 4.0 + (pp - prev).length():
			var rel0 := last - prev
			var rel1 := pos - pp
			if rel0.distance_to(rel1) > 0.5 and seg_dist(rel0, rel1, Vector3.ZERO) < SWEEP_R and pos.distance_to(pp) >= 0.75:
				n.global_position = pp; pos = pp; stats.swept += 1
				continue
		# WALL: a step that crosses a wall or rail. A spray flying into one bounces back; a pull hops over it
		var v: Vector3 = p.vel
		if float(p.t) <= float(p.get("pull", 0.5)) and pos.distance_to(last) > 0.02 and not p.has("wp"):
			var hb := _ray(last, pos + (pos - last).normalized() * 0.1)
			if hb and absf((hb.normal as Vector3).y) < 0.6:
				var nb: Vector3 = hb.normal
				n.global_position = last + nb * 0.05; p.vel = v.bounce(nb) * 0.4; continue
		if p.has("wp"):
			if pos.distance_to(p.wp) < 0.7 or float(p.t) > 12.0:
				if p.has("wp2") and float(p.t) <= 12.0: p["wp"] = p.wp2; p.erase("wp2")
				else: p.erase("wp"); p.erase("wp2")
			continue
		# drop458: a drop nobody is pulling bounces off a wall like a fresh spray (the hop below is for pulls only)
		if D458.ON and float(p.t) > float(p.get("pull", 0.5)) and not D458.pulled(cb, p, pp):
			if pos.distance_to(last) > 0.02:
				var hf := _ray(last, pos + (pos - last).normalized() * 0.1)
				if hf and absf((hf.normal as Vector3).y) < 0.6:
					var nf: Vector3 = hf.normal
					n.global_position = last + nf * 0.05; p.vel = v.bounce(nf) * 0.4; stats.free_bounce = int(stats.get("free_bounce", 0)) + 1
			continue
		if float(p.t) > float(p.get("pull", 0.5)) and pos.distance_to(last) > 0.02 and v.length() > 3.0:
			var h := _ray(last + Vector3(0, 0.1, 0), pos + (pos - last).normalized() * 0.15)
			if h and absf((h.normal as Vector3).y) < 0.6:
				var dir := (pp - last); dir.y = 0.0; dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
				var over: Vector3 = (h.position as Vector3) + dir * 0.7
				var into: Vector3 = (h.position as Vector3) - (h.normal as Vector3) * 0.05
				var top := _ray(into + Vector3(0, MAX_HOP + 3.0, 0), into - Vector3(0, 1.0, 0))
				n.global_position = last; pos = last
				if top and (top.position as Vector3).y - pos.y < MAX_HOP and (top.position as Vector3).y > pos.y - 0.2:
					var ty: float = (top.position as Vector3).y + HOP_UP
					p["wp"] = Vector3(last.x - dir.x * 0.3, ty, last.z - dir.z * 0.3)   # up first, then over
					p["wp2"] = Vector3(over.x, ty, over.z)
					p.vel = Vector3(0, 9.0, 0) - dir * 0.5; stats.hops += 1
				else:
					p["c324_held"] = true; p.pull = 1e9; p.vel = Vector3.ZERO; stats.held += 1
	# placed finds (Lucky Washers, Pink Slip Pages): the same sweep
	_coll_t -= dt
	if _coll == null or not is_instance_valid(_coll):
		if _coll_t <= 0.0:
			_coll_t = 2.0
			for c in get_tree().root.find_children("*", "", true, false):
				if c.get_script() and String(c.get_script().resource_path).ends_with("systems/collectibles.gd"): _coll = c; break
		return
	if Game.input_locked: return
	if O611.ON:      # o611: they lie still, and a step longer than 6 m is no sweep (above)
		if _finds.stale(pp, _coll.items.size()):
			for i in _coll.items.size(): if is_instance_valid(_coll.items[i].node): _finds.add(i, _coll.items[i].node.global_position, 12.0)
		if O611.CHECK:
			for i in _coll.items.size():
				if not is_instance_valid(_coll.items[i].node): continue
				var hit := seg_dist(prev, pp, _coll.items[i].node.global_position) < float(_coll.RADIUS)
				if hit or i % 16 == 0: O610.count("finds", not hit or _finds.ids.has(i))
		if _finds.ids.is_empty(): return
	var todo: Array = range(_coll.items.size()) if not O611.ON else Array(_finds.ids)
	todo.reverse()      # (from the end: a hit is taken out of the list)
	for i in todo:
		var it: Dictionary = _coll.items[i]
		if not is_instance_valid(it.node): continue
		if seg_dist(prev, pp, it.node.global_position) < float(_coll.RADIUS):
			_coll.items.remove_at(i); _coll._pickup(it); stats.swept_items += 1

func _exit_tree() -> void:
	if OS.get_cmdline_user_args().has("--collect324-stats"): print("[collect324] ", stats)
