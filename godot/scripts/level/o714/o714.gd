extends RefCounted
## o714 (`--no-o714` = off): what combat.gd's physics tick costs, cut without changing a shot, a hit, a pickup or an effect.
## The o637 / o696 way: nothing is called that can do nothing this tick, nothing is written that is already so.
##   BOLTS    a bolt, pellet, lance or seed in free flight: one ray with a kept query, then it moves. Only a tick with something in its
##            way (or its last one) goes through the long code, exactly as before. Bombs and drones always do.
##   PICKUPS  the floor ray's query is kept; belt295 is asked only over a running belt or just after one; a drop that is back at
##            its own size is not resized.
##   IDLE     combat24's stars, bramble patches and the shot loops are entered only while there is one.
##   IMPACT   react496: a shot on the world looked for the nearest pipe / shutter / vent (about 170) one by one; those too far to
##            answer are skipped on a kept centre and radius.
## `--o714-check` works out the old answer beside the new one on the same tick and prints "[o714-check] N checks, M differ" every
## 20 s and at the end.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o714")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o714-check")
static var _rows := {}             # part -> [checks, differing]
static var _next := 0

static func note(part: String, same: bool, what := "") -> void:
	if _rows.is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(report)
	var r: Array = _rows.get(part, [0, 0])
	r[0] += 1
	if not same:
		r[1] += 1
		if r[1] <= 3: print("[o714-check] DIFFERS %s %s" % [part, what])
	_rows[part] = r
	var now := Time.get_ticks_msec()
	if now > _next: _next = now + 20000; report()

static func report() -> void:
	var n := 0; var d := 0; var s := ""
	for k in _rows:
		n += _rows[k][0]; d += _rows[k][1]; s += "  %s %d/%d" % [k, _rows[k][1], _rows[k][0]]
	print("[o714-check] %d checks, %d differ |%s" % [n, d, s])

const B295 := preload("res://scripts/level/belt295/belt295.gd")
## does belt295 have anything to do for this drop: a running belt under it, or one it has been on?
static func belted(p: Dictionary, g: Dictionary) -> bool:
	if p.has("_b295"): return true
	if g.is_empty(): return false
	var sb := g.collider as StaticBody3D
	return sb != null and sb.constant_linear_velocity != Vector3.ZERO

# ---------------------------------------------------------------- the check
## a flying bolt the old way: was there something in its way?
static func bolt_was(space: PhysicsDirectSpaceState3D, b: Dictionary, from: Vector3, to: Vector3, player: Node3D) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1 | 4
	var ex: Array = b.get("exclude", [])
	if player: ex = ex + [player.get_rid()]
	q.exclude = ex
	return space.intersect_ray(q)

## one drop's tick the old way, up to where it is collected: [position, velocity, scale, rotation]
static func drop_was(space: PhysicsDirectSpaceState3D, was: Dictionary, at: Vector3, size: Vector3, rot: Vector3, target: Vector3, magnet: float, no_c324: bool, player: Node3D, dt: float) -> Array:
	var p := was.duplicate()
	var pos := at
	p.t += dt
	var d := pos.distance_to(target)
	if p.t > float(p.get("pull", 0.5)) and (d < (10.0 if p.kind == "nut" else 3.5) * magnet or (p.kind == "nut" and p.t > 2.2)):
		var aim: Vector3 = p.get("wp", target) if not no_c324 else target
		p.vel = p.vel.lerp((aim - pos).normalized() * maxf(14.0, 30.0 - d * 1.5), 1.0 - exp(-10.0 * dt))
	else:
		p.vel.y -= 20.0 * dt
	pos += p.vel * dt
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), pos - Vector3(0, 0.12, 0)); q.collision_mask = 1
	if not no_c324 and player: q.exclude = [player.get_rid()]
	var g := space.intersect_ray(q)
	if g and p.vel.y < 0:
		if p.has("pull") and p.vel.y < -3.0: size = Vector3(1.35, 0.6, 1.35)
		pos.y = g.position.y + 0.12; p.vel.y = absf(p.vel.y) * (0.55 if p.has("pull") else 0.4); p.vel.x *= 0.7; p.vel.z *= 0.7
	pos = B295.ride(p, g, pos, dt)
	if p.has("pull"): size = size.lerp(Vector3.ONE, 1.0 - exp(-12.0 * dt))
	return [pos, p.vel, size, rot + p.spin * dt, p.t]

static func drop_same(was: Array, p: Dictionary) -> bool:
	var nd: Node3D = p.node
	return nd.global_position.distance_to(was[0]) < 1e-4 and (p.vel as Vector3).distance_to(was[1]) < 1e-4 \
		and nd.scale.distance_to(was[2]) < 1e-4 and _turned(nd.rotation, was[3]) and p.t == was[4]

## the same turn to 1 mm on a 1 m arm (one turn can be written as different angles)
static func _turned(a: Vector3, b: Vector3) -> bool:
	var x := Basis.from_euler(a); var y := Basis.from_euler(b)
	return x.x.distance_to(y.x) < 1e-3 and x.y.distance_to(y.y) < 1e-3
