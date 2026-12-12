extends RefCounted
## belt295: conveyor decks (StaticBody3D with a constant_linear_velocity: Depot Line 1 and Line 2, the Crane Yard
## bridge belt). Measured with belt295_probe.gd (`--belt295-probe`): Vesk, enemies and Line 1's crates already ride at
## the belt's speed (98-104%), the belt textures scroll at it, and a jump keeps it (ride276). The beta pass's "51%" was
## the old ride276 probe standing Vesk 2 s on the 15 m Line 2 ramp at 9 m/s: he reached the bottom after ~1 s.
## What did not ride (`--no-belt295` puts both back):
##   PICKUPS   Repair cells, ammo and sprockets (combat.gd pickups) bounce and rest by a ray, not physics, so on a belt
##             they sat still while it ran under them. A pickup resting on a belt now moves with it.
##   CITIZENS  The crowd's walk grid (panic/crowd.gd) took the belts for floor (the whole Yard belt, 48 cells, and the
##             foot of Line 2), so a citizen could path over or stand on a running belt without moving with it. Belt
##             tops are now left out of the grid: people walk round them.

static var off: bool = OS.get_cmdline_user_args().has("--no-belt295")

## the belt under a ray hit, or null
static func belt(collider: Object) -> StaticBody3D:
	if off or collider == null or not (collider is StaticBody3D): return null
	var sb := collider as StaticBody3D
	return sb if sb.constant_linear_velocity.length_squared() > 0.01 else null

## A pickup's position this tick on or off a belt. `g` is its ground ray (may be empty), `pos` where it is after its
## own velocity. Its ray only just reaches the floor when it rests, and on Line 2's slope the rest sits right at the ray's
## end, so it hopped on and off the belt. A pickup that has settled on a belt (falling slower than 2 m/s) is seated on
## the belt top and moves with it; it keeps riding for a moment after its last touch.
const GRACE := 0.15
const REST := 0.12      # combat.gd's rest height over the floor
static func ride(p: Dictionary, g: Dictionary, pos: Vector3, dt: float) -> Vector3:
	if off: return pos
	var sb := belt(g.get("collider")) if not g.is_empty() else null
	if sb: p["_b295"] = sb; p["_b295_t"] = GRACE
	elif not g.is_empty(): p["_b295_t"] = 0.0     # on still floor: stops at once
	else: p["_b295_t"] = float(p.get("_b295_t", 0.0)) - dt
	var b = p.get("_b295")
	if float(p.get("_b295_t", 0.0)) <= 0.0 or b == null or not is_instance_valid(b): return pos
	var bb := b as StaticBody3D
	pos += bb.constant_linear_velocity * dt
	var v: Vector3 = p.get("vel", Vector3.ZERO)
	if Vector2(v.x, v.z).length() > 6.0: return pos     # a sprocket streaming in to Vesk
	if absf(v.y) < 2.0:
		var n := bb.global_transform.basis.y.normalized()
		var top := _top(bb)
		# height over the belt's top plane, measured straight down
		var over := (pos - top).dot(n) / maxf(0.2, n.y)
		if over < REST + 0.25:
			pos.y -= over - REST
			v.y = 0.0; p["vel"] = v
	return pos

static func _top(bb: StaticBody3D) -> Vector3:
	for c in bb.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var cs := c as CollisionShape3D
			return bb.global_transform * (cs.position + Vector3(0, (cs.shape as BoxShape3D).size.y * 0.5, 0))
	return bb.global_position

## crowd grid: a cell whose floor is a belt is not walkable
static func walkable(hit: Dictionary) -> bool:
	return off or hit.is_empty() or belt(hit.get("collider")) == null
