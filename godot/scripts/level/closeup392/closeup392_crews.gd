extends Node
## closeup392 (beta 56): the cleared-zone chat crews (life70 / life102 `_crew` pairs, shown once their zone is won) never
## stand inside a solid. Their spot test (life48 _clear / _floor) casts rays OUT from the spot, and a ray that starts inside
## a box or cylinder never hits it, so a spot inside a junk shack or a scrap pile passed: in the junkyard both crews at
## (-3.5, 145) and (-40, 141) stood inside one (and Vesk walking up to them was shoved out of it). Here each crew person is
## tested with a small upright capsule; a pair with one inside is moved, together and keeping its spacing, to the nearest
## spot where both stand clear (0.45 m) on the same floor. Runs once each crew is built (no RNG used, so every other spot
## the life passes pick stays the same). `--closeup392-log` prints the moves.

const R_IN := 0.2           # "inside": an upright capsule this thick at the body
const R_CLEAR := 0.45       # a new spot: this much room around each of the pair
var done := {}            # person node id -> checked
var t := 0.0
var tries := 0
var log_on := OS.get_cmdline_user_args().has("--closeup392-log")

func _process(dt: float) -> void:
	t += dt
	if t < 1.0: return
	t = 0.0
	tries += 1
	if tries > 60: set_process(false); return     # every crew is built within the first seconds
	var L := get_parent()
	for nm in ["Life70", "Life102"]:
		var lv = L.get_node_or_null(nm)
		if lv == null or not "gated" in lv: continue
		var by := {}            # crews come in pairs built one after the other: group by spawn order
		var arr: Array = lv.gated
		for i in arr.size():
			var it: Dictionary = arr[i]
			if not is_instance_valid(it.get("n")) or done.has((it.n as Object).get_instance_id()): continue
			by[i] = it
		var i := 0
		while i < arr.size():
			if by.has(i):
				var pair: Array = [arr[i]]
				if i + 1 < arr.size() and by.has(i + 1) and (arr[i + 1].pos as Vector3).distance_to(arr[i].pos) < 1.6: pair.append(arr[i + 1]); i += 1
				_check(pair)
				for it in pair: done[(it.n as Object).get_instance_id()] = true
			i += 1

func _space() -> PhysicsDirectSpaceState3D:
	return (get_parent() as Node3D).get_world_3d().direct_space_state

func _hit(p: Vector3, r: float) -> bool:
	var cap := CapsuleShape3D.new(); cap.radius = r; cap.height = maxf(1.0, r * 2.0 + 0.1)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap; q.collision_mask = 1
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))      # clear of the floor (feet up to ~1.45 m)
	if Game.player is CollisionObject3D: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	return not _space().intersect_shape(q, 1).is_empty()

func _floor_at(p: Vector3, y: float):
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.6, p.z), Vector3(p.x, y - 0.6, p.z)); q.collision_mask = 1
	var h := _space().intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.92 or absf(h.position.y - y) > 0.3: return null
	return h.position

func _check(pair: Array) -> void:
	var bad := false
	for it in pair: if _hit(it.pos, R_IN): bad = true
	if not bad: return
	var p0: Vector3 = pair[0].pos
	var offs: Array = []
	for it in pair: offs.append((it.pos as Vector3) - p0)
	for ring in range(1, 13):
		var rr := ring * 0.5
		for k in 16:
			var a := k * TAU / 16.0
			var c := p0 + Vector3(cos(a), 0, sin(a)) * rr
			var ok := true
			var spots: Array = []
			for o in offs:
				var f = _floor_at(c + o, p0.y)
				if f == null or _hit(f, R_CLEAR): ok = false; break
				spots.append(f)
			if not ok: continue
			for j in pair.size():
				var it: Dictionary = pair[j]
				it.pos = spots[j]
				(it.n as Node3D).global_position = spots[j]
			if log_on: print("[closeup392] crew moved %.1f m out of a solid: %s -> %s" % [rr, p0, spots[0]])
			return
	if log_on: print("[closeup392] crew at %s is inside a solid and found no clear spot" % p0)
