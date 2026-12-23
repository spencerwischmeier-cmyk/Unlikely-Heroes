extends Node
## debris236 dev probe (`--debris236-probe`, best with --no-title --story-auto --no-cutscenes): watches what fights leave behind.
## 8 times a second: dropped pickups (combat.pickups: sprockets, repair cells, ammo), scrap-burst pieces (chars/scrap_burst.gd) and
## scorch marks (fx59 decals, weapon_feel marks). Counts, per kind:
##   float    resting (slow) more than 0.2 m above the floor under it
##   sunk     a floor found above it (it fell through)
##   jitter   resting, yet its height keeps changing by > 1.5 cm a sample (micro-bounces)
##   pop      gone at full size while visible and Vesk was not picking it up (expired with no fade), or a scorch mark reused
##            from the pool while still dark (it jumps across the floor)
## and at each finished zone (Game.objective_done) the leftovers within 40 m of where it ended: right away, after 30 s and after 90 s.
## Prints "[debris236-probe]" lines and a RESULT line every 60 s and at the end.

const SB := preload("res://scripts/chars/scrap_burst.gd")
const X59 := preload("res://scripts/systems/fx59.gd")
var t := 0.0
var _st := 0.0
var c := { float = 0, sunk = 0, jitter = 0, pop = 0, scrap_float = 0, scrap_sunk = 0, scorch_pop = 0, samples = 0 }
var seen_pk := {}             # node id -> { y, pos, rest_n, last_s, vis }
var seen_dec := {}            # node id -> [transform, transparency, visible]
var marks: Array = []         # { t, pos, id }
var _res_t := 60.0
var feel: Node

func _ready() -> void:
	process_priority = 400
	print("[debris236-probe] on")
	Game.objective_done.connect(func(id: String):
		if Game.player: marks.append({ t = t, pos = Game.player.global_position, id = id, done = 0 }))

func _ray_down(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 1
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)

func _process(dt: float) -> void:
	t += dt
	_st -= dt
	if _st <= 0.0:
		_st = 0.125
		c.samples += 1
		_pickups()
		_scrap()
		_scorch()
	for m in marks:
		for k in [[0, 0.5], [1, 30.0], [2, 90.0]]:
			if int(m.done) == int(k[0]) and t - float(m.t) >= float(k[1]):
				m.done = int(k[0]) + 1
				print("[debris236-probe] zone %s +%ds: %s" % [m.id, int(k[1]), _left(m.pos)])
	_res_t -= dt
	if _res_t <= 0.0: _res_t = 60.0; print("[debris236-probe] RESULT ", c)

func _exit_tree() -> void:
	print("[debris236-probe] RESULT ", c)

func _left(at: Vector3) -> String:
	var n := { nut = 0, cell = 0, ammo = 0, scrap = 0, scorch = 0 }
	var cb = Game.combat
	if cb:
		for p in cb.pickups:
			if is_instance_valid(p.node) and (p.node as Node3D).global_position.distance_to(at) < 40.0: n[p.kind] = int(n.get(p.kind, 0)) + 1
	for s in get_tree().root.find_children("*", "Node3D", true, false):
		if s.get_script() == SB and (s as Node3D).global_position.distance_to(at) < 40.0: n.scrap += 1
	for d in _decals():
		if d.node.visible and (d.node as Node3D).global_position.distance_to(at) < 40.0: n.scorch += 1
	return str(n)

func _decals() -> Array:
	var out: Array = []
	if X59.I and is_instance_valid(X59.I): out.append_array(X59.I.decals)
	if Game.combat and Game.combat.get("feel") != null and is_instance_valid(Game.combat.feel): out.append_array(Game.combat.feel.marks)
	return out

func _pickups() -> void:
	var cb = Game.combat
	if cb == null: return
	var now := {}
	var pp: Vector3 = Game.player.global_position if Game.player else Vector3.INF
	for p in cb.pickups:
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id()
		var pos := n.global_position
		now[id] = true
		var e: Dictionary = seen_pk.get(id, { y = pos.y, rest_n = 0, flags = {} })
		e.pos = pos; e.vis = n.is_visible_in_tree() and n.scale.x > 0.5; e.kind = p.kind
		e.pulled = p.kind == "nut" and p.t > float(p.get("pull", 0.5)) or (p.vel as Vector3).length() > 8.0
		var v: Vector3 = p.vel
		var resting: bool = Vector2(v.x, v.z).length() < 0.6 and absf(v.y) < 2.0 and p.t > 1.0 and not (p.kind == "nut" and p.t > float(p.get("pull", 0.5)))
		if resting:
			var h := _ray_down(pos + Vector3(0, 0.3, 0), pos + Vector3(0, -3.0, 0))
			if h and pos.y - (h.position as Vector3).y > 0.32 and not e.flags.has("float"): e.flags.float = true; c.float += 1
			var up := _ray_down(pos + Vector3(0, 2.0, 0), pos + Vector3(0, 0.02, 0))
			if up and (up.position as Vector3).y > pos.y + 0.05 and not e.flags.has("sunk"):
				e.flags.sunk = true; c.sunk += 1
				print("[debris236-probe] sunk %s at %s (floor %.2f above)" % [p.kind, pos.snapped(Vector3(.1, .1, .1)), (up.position as Vector3).y - pos.y])
			if absf(pos.y - float(e.y)) > 0.015: e.rest_n += 1
			else: e.rest_n = maxi(0, int(e.rest_n) - 1)
			if int(e.rest_n) >= 6 and not e.flags.has("jitter"): e.flags.jitter = true; c.jitter += 1
		e.y = pos.y
		seen_pk[id] = e
	for id in seen_pk.keys():
		if now.has(id): continue
		var e: Dictionary = seen_pk[id]
		seen_pk.erase(id)
		if e.vis and not e.pulled and (e.pos as Vector3).distance_to(pp) > 2.5:
			c.pop += 1
			print("[debris236-probe] pop %s at %s (%.0f m from Vesk)" % [e.kind, (e.pos as Vector3).snapped(Vector3(.1, .1, .1)), (e.pos as Vector3).distance_to(pp)])

var _sb_flag := {}
func _scrap() -> void:
	for s in get_tree().root.find_children("*", "Node3D", true, false):
		if s.get_script() != SB: continue
		for p in s.pieces:
			var n: Node3D = p.node
			if not is_instance_valid(n) or not n.visible or float(p.life) < 0.3: continue
			var v: Vector3 = p.vel
			if absf(v.y) > 0.001 or Vector2(v.x, v.z).length() > 0.8: continue     # landed (scrap_burst zeroes v.y on a slow landing)
			var id := n.get_instance_id()
			if _sb_flag.has(id): continue
			var pos := n.global_position; pos.y = preload("res://scripts/level/g908/g908.gd").base(p, n) + 0.04     # g908: its lowest point
			var h := _ray_down(pos + Vector3(0, 0.3, 0), pos + Vector3(0, -3.0, 0))
			if not h or pos.y - (h.position as Vector3).y > 0.3:
				_sb_flag[id] = true; c.scrap_float += 1
				print("[debris236-probe] scrap float at %s floor %s g236 %s ground %s name %s" % [pos.snapped(Vector3(.01, .01, .01)), (h.position as Vector3).y if h else "none", p.get("g236", "-"), s.ground, n.name])
				continue
			# sunk: inside something, i.e. a surface just above it that it would have had to pass through (not a bench top
			# well over it): within 0.25 m above
			var up := _ray_down(pos + Vector3(0, 0.25, 0), pos + Vector3(0, 0.02, 0))
			if up and (up.position as Vector3).y > pos.y + 0.03:
				_sb_flag[id] = true; c.scrap_sunk += 1
				print("[debris236-probe] scrap sunk at %s surface %.2f above g236 %s" % [pos.snapped(Vector3(.01, .01, .01)), (up.position as Vector3).y - pos.y, p.get("g236", "-")])

func _scorch() -> void:
	for d in _decals():
		var n: Node3D = d.node
		var id := n.get_instance_id()
		var was: Array = seen_dec.get(id, [])
		var vis := n.visible
		var tr: float = (n as GeometryInstance3D).transparency
		var big: bool = n.scale.x >= 0.6 * float(d.get("size", 0.0))
		if was.size() == 4 and bool(was[2]) and bool(was[3]) and float(was[1]) < 0.5 and vis and (was[0] as Transform3D).origin.distance_to(n.global_transform.origin) > 0.3:
			c.scorch_pop += 1
		seen_dec[id] = [n.global_transform, tr, vis, big]
