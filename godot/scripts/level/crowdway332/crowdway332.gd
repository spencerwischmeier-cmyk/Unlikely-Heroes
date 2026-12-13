extends Node
## crowdway332 (H133, 2026-12-12): citizens never get in Vesk's way. Measured with crowdway332_log.gd on the arrive248
## walkers (open237 direct/wander, 6 areas) and the et-bot fights; the story playthrough plays nothing like a person (no shots,
## never near people) and logs zeros. Citizens have no colliders (crowd.gd pushes them out of him), so nobody can stop him;
## what showed was people he ran through, people standing in his path, and his shots passing through someone. All of it goes
## through life134's own sidestep (its step list, walk-grid check, cooldowns; ambient people via life77's clear step), so
## no new people and no new clips:
##   walk     life134 only cleared his line above 5 m/s and outside fights. Its scan now also runs from 2 m/s and in fights.
##   path     a crowd person still in his path with no live step (life134's side was off the walk grid, e.g. the gardens
##            planters at -70,36) steps to whichever side is open along the whole step. A walker heading into him (who would
##            press against crowd.gd's push and stand in his way) first yields: a short "look" react, then the step.
##            life134 followers and rail-ride watchers are left alone.
##   fire     people within 18 m ahead and 0.9 m of the line of the shot he just fired step off it, and for 2.5 s after
##            each shot his aim (camera) line is kept clear, since a shot outruns any sidestep.
##   counter  people within 1.4 m of a Gizmart counter spot, or 1 m of a find he hasn't picked up, step back when he is near.
## 8 Hz. `--no-crowdway332` leaves it out.
const WALK_V := 2.0
const FIRE_R := 18.0
const FIRE_LAT := 0.9
var L: Node
var life: Node
var tick := 0.0
var last_bolt: Object = null
var shot_t := 0.0
const AIM_HOLD := 2.5           # s after a shot that his aim line is kept clear
var yield_cd := {}
var close_cd := {}
var stats := { walk = 0, path = 0, yields = 0, close = 0, fire = 0, counter = 0 }
var log_on := OS.get_cmdline_user_args().has("--crowdway332-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-crowdway332")

func _ready() -> void:
	L = get_parent()
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[crowdway332] steps: %s" % str(stats)))

func _process(dt: float) -> void:
	tick -= dt
	if tick > 0.0: return
	tick = 0.125
	if life == null or not is_instance_valid(life): life = L.get_node_or_null("Life134")
	if life == null or not life._crowd_ok() or get_tree().paused or Game.input_locked: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	var hv: Vector3 = life.vel; hv.y = 0.0
	var sp := hv.length()
	var riding: bool = pl.get("riding") == true
	# walk: life134's own scan, at walking pace and in fights too (it covers > 5 m/s outside fights itself)
	if not riding and sp > WALK_V:
		if sp <= life.RUN_V or not life._calm(pl):
			var n0: int = life.stats.steps
			life._scan_steps(pp, hv)
			stats.walk += life.stats.steps - n0
		_clear_path(pp, hv, sp)
	# fire: off the line of his newest bolt
	var bolts = Game.combat.get("bolts") if Game.combat else null
	if bolts is Array and not bolts.is_empty():
		var b = bolts[bolts.size() - 1]
		var bn = b.get("node")
		if is_instance_valid(bn) and bn != last_bolt:
			last_bolt = bn
			var v: Vector3 = b.get("vel", Vector3.ZERO); v.y = 0.0
			if v.length() > 1.0: _clear_line(pp, v.normalized()); shot_t = AIM_HOLD
	# a shot outruns any sidestep, so while he keeps shooting keep his aim line clear for the next ones
	shot_t -= 0.125
	if shot_t > 0.0:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var f := -cam.global_basis.z; f.y = 0.0
			if f.length() > 0.2: _clear_line(pp, f.normalized())
	# counter: the shop counters and the finds he is near
	var gz: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	if gz and gz.get("kiosks") is Array:
		for k in gz.kiosks:
			var f: Vector3 = k.front
			if f.distance_to(pp) < 8.0: _clear_round(f, 1.4, pp)
	var col: Node = Game.main.get_node_or_null("Collectibles") if Game.main else null
	if col and col.get("items") is Array:
		for it in col.items:
			if not (it is Dictionary) or not is_instance_valid(it.get("node")): continue
			var ip: Vector3 = (it.node as Node3D).global_position
			if ip.distance_to(pp) < 8.0 and not Game.is_collected(it.kind, it.id): _clear_round(ip, 1.0, pp)

## people still standing in his path after life134's scan (its side was blocked, or a cooldown held it): an open side
func _clear_path(pp: Vector3, hv: Vector3, sp: float) -> void:
	var dir := hv / sp
	var perp := Vector3(-dir.z, 0, dir.x)
	var ahead: float = Life134.STEP_R + 0.45 * sp
	for r in life._near_people(pp, ahead + 1.0, 2.5):
		if not r.has("p"): continue
		var rel: Vector3 = r.pos - pp; rel.y = 0.0
		var along := rel.dot(dir); var lat := rel.dot(perp)
		if along < 0.2 or along > ahead or absf(lat) > 1.0: continue
		var p: Dictionary = r.p
		if p.state == "cower" or p.state == "queue" or p.state == "board" or _held(p): continue
		# a walker heading into him would press against his push all the way: yield (stop and watch him), then step off his line
		if p.state == "walk" and p.path.size() > p.pi:
			var head: Vector3 = p.path[p.pi] - p.pos; head.y = 0.0
			if head.dot(pp - p.pos) > 0.0 and yield_cd.get(p.node.get_instance_id(), -1.0) < life.t:
				yield_cd[p.node.get_instance_id()] = life.t + 3.0
				if yield_cd.size() > 120: yield_cd.clear()
				life.crowd._react(p, "look", 0.7)
				stats.yields += 1
		var live := false
		for st in life.steps: if is_same(st.p, p): live = true; break
		if live: continue
		var side := signf(lat) if absf(lat) > 0.15 else (1.0 if ((p.node as Node3D).get_instance_id() & 1) == 0 else -1.0)
		var m := Life134.LAT - absf(lat) + 0.15
		# right in front of him (a narrow deck: one side off the grid, he turns, or a walker heads back onto its path):
		# step again after a short wait instead of life134's 2 s cooldown
		if along < 1.6 and absf(lat) < 0.7:
			var id := (p.node as Node3D).get_instance_id()
			if close_cd.get(id, -1.0) < life.t:
				close_cd[id] = life.t + 0.6
				if close_cd.size() > 120: close_cd.clear()
				life._crowd_step(p, _open_side(p, perp * side, m), m)
				stats.close += 1
			continue
		if _step(r, perp * side, m, pp, 3): stats.path += 1

## life134 followers (walking after him on purpose) and rail-ride watchers keep what they are doing
func _held(p: Dictionary) -> bool:
	for f in life.follow: if is_same(f.p, p): return true
	for w in life.watch: if w.has("p") and is_same(w.p, p): return true
	return false

func _clear_line(pp: Vector3, dir: Vector3) -> void:
	var perp := Vector3(-dir.z, 0, dir.x)
	for r in life._near_people(pp, FIRE_R, 3.0):
		var rel: Vector3 = r.pos - pp; rel.y = 0.0
		var along := rel.dot(dir); var lat := rel.dot(perp)
		if along < 0.5 or absf(lat) > FIRE_LAT: continue
		var side := signf(lat) if absf(lat) > 0.1 else 1.0
		if _step(r, perp * side, FIRE_LAT - absf(lat) + 0.5, pp, 1): stats.fire += 1

func _clear_round(c: Vector3, rad: float, pp: Vector3) -> void:
	for r in life._near_people(c, rad, 1.5):
		var away: Vector3 = r.pos - c; away.y = 0.0
		var d := away.length()
		away = away / d if d > 0.05 else Vector3(1, 0, 0)
		if _step(r, away, rad - d + 0.3, pp, 2): stats.counter += 1

## one life134 sidestep (crowd person or ambient person), with its cooldown; false if it is not taken
func _step(r: Dictionary, d: Vector3, m: float, pp: Vector3, kind: int) -> bool:
	if r.has("p"):
		var p: Dictionary = r.p
		if p.state == "queue" or p.state == "board" or _held(p): return false
		if not life._ready_to((p.node as Node3D).get_instance_id(), 2.0, 3): return false
		life._crowd_step(p, _open_side(p, d, m), m)
		return true
	var e: Dictionary = r.e
	if e.kind == "flinch" or e.hold > Life134.Life77.now(): return false
	if not life._ready_to((e.n as Node3D).get_instance_id(), 2.5, 3): return false
	life._amb_step(e, d * m, 1.3)
	return true

## the step's own side if the walk grid takes it, else the other side, else straight on
func _open_side(p: Dictionary, d: Vector3, m: float) -> Vector3:
	var crowd: Node = life.crowd
	var ly: Dictionary = crowd.layers[p.layer]
	for c in [d, -d, Vector3(d.z, 0, -d.x), Vector3(-d.z, 0, d.x)]:
		var ok := true
		for f in [0.35, 0.7, 1.0]:      # life134 stops the step at the first blocked cell, so the whole way must be open
			if crowd._walk_at(ly, crowd._cell(ly, p.pos + c * m * f)) == 0: ok = false; break
		if ok: return c
	return d

const Life134 := preload("res://scripts/level/life134/life134.gd")
