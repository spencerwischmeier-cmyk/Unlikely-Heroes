extends RefCounted
## contact445 (level 1, PC): contact cues on decks, on moving lifts/decks and for landing birds. Follows contact434
## (report: /mnt/project-files/manager/contact445/report.md). `--no-contact445` turns all of this off.
##   ride   the level's movers (lifts, moving decks: AnimatableBody3D, moved on the physics tick) are drawn with physics
##          interpolation, between two ticks, while a ray hits their collider where it is at the last tick. A contact dot
##          put at the ray hit sat up to one tick off the drawn deck (ahead of it: on a rising lift it sank into the deck,
##          on a falling one it hovered), and contact434's dots kept their floor height for a frame in between rays.
##          Now a hit on anything that moves is kept in that body's own space and put back each frame through the
##          body's interpolated transform, so the dot rides the deck as drawn. The dots are drawn without interpolation
##          (they are placed every frame from interpolated positions), and the flyer itself is read interpolated.
##          Used by contact434's flyer dots and by jumpcue275's dot under Vesk (one line there).
##   birds  birds377's birds (taking off, flying, landing) get a small, faint dot under them while they are within about
##          5 m of the floor and 25 m of the lens: on the way down to a perch on the ground, or just after take-off.
##          Resting birds sit on their perch (no dot); high flocks are far above (none).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-contact445")
const BIRD_NEAR := 25.0
const Birds := preload("res://scripts/level/birds377/birds377.gd")

## the point a ray hit, as drawn this frame (a moving body's interpolated transform), else the hit itself
static func hit_drawn(hit: Dictionary) -> Vector3:
	var p: Vector3 = hit.position
	if not ON: return p
	var c = hit.get("collider")
	if c is AnimatableBody3D or c is CharacterBody3D or c is RigidBody3D:
		var b := c as Node3D
		var y: float = (b.get_global_transform_interpolated() * (_space_xf(b).affine_inverse() * p)).y
		return Vector3(p.x, y, p.z)     # straight below whatever the ray came down from: only the height rides
	return p

## where the ray saw the body: its collider as the physics space has it. A sync_to_physics AnimatableBody3D set on
## the tick moves its collider only at the next step, so global_transform is a tick ahead of what the ray hit.
static func _space_xf(b: Node3D) -> Transform3D:
	if b is CollisionObject3D:
		var x = PhysicsServer3D.body_get_state((b as CollisionObject3D).get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		if x is Transform3D: return x
	return b.global_transform

## keep a hit on a moving body in its own space (contact434 caches the floor between rays)
static func keep(d: Node, hit: Dictionary) -> void:
	var c = hit.get("collider")
	if ON and (c is AnimatableBody3D or c is CharacterBody3D or c is RigidBody3D):
		d.set_meta(&"rb", c)
		d.set_meta(&"rl", _space_xf(c as Node3D).affine_inverse() * (hit.position as Vector3))
	elif d.has_meta(&"rb"):
		d.remove_meta(&"rb"); d.remove_meta(&"rl")

## the cached floor point, ridden with its body as drawn this frame
static func floor_now(d: Node, fallback: Vector3) -> Vector3:
	if not ON or not d.has_meta(&"rb"): return fallback
	var b = d.get_meta(&"rb")
	if not is_instance_valid(b): return fallback
	var lp: Vector3 = d.get_meta(&"rl")
	return (b as Node3D).get_global_transform_interpolated() * lp

## where a flyer is drawn this frame
static func at(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin if ON else n.global_position

## dots placed every frame from interpolated positions are not interpolated again
static func dot_setup(d: Node3D) -> void:
	if ON: d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## birds377's moving birds near the lens: [node, "bird"]
static func birds(cam: Camera3D) -> Array:
	var out: Array = []
	if not ON: return out
	var inst = Birds.inst
	if inst == null or not is_instance_valid(inst): return out
	for b in inst.birds:
		if int(b.st) == 0: continue          # REST: on its perch
		var n = b.n
		if not is_instance_valid(n) or not (n is Node3D) or not (n as Node3D).is_visible_in_tree(): continue
		if (n as Node3D).global_position.distance_to(cam.global_position) > BIRD_NEAR: continue
		out.append([n, "bird"])
	return out
