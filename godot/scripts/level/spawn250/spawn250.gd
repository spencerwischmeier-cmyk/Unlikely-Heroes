extends RefCounted
## spawn250: no bot pops into view. Every bot already arrives by its drop-in (main.spawn_bot: a warning ring and the
## spawn sound on its mark, the bot falls from 6 m (rollers) or 12 m (hornets, crews)). The probe (spawn250_probe.gd)
## showed a 6 m start is often inside the picture, so the roller appeared in mid-air out of nothing. Now, when the start
## point is in view with a clear line from the lens, the same drop starts higher, just above the top of the picture
## (2 m steps, at most +24 m, and never through a roof over the mark), so it falls into view instead of appearing.
## Nothing else changes: same mark, same ring and sound, same bot; it lands ~0.5-1 s later. `--no-spawn250` = off.
const Probe := preload("res://scripts/level/spawn250/spawn250_probe.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spawn250")
static var lifted := 0

## call right after the bot's start position is set
static func lift(b: Node3D) -> void:
	if not ON or b == null or not b.is_inside_tree(): return
	var cam: Camera3D = Game.cam.camera if Game.cam and "camera" in Game.cam else b.get_viewport().get_camera_3d()
	if cam == null: return
	var p := b.global_position
	if not _seen(cam, b, p): return
	var space := b.get_world_3d().direct_space_state
	var skip: Array = [b.get_rid()] if b is CollisionObject3D else []
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 26, 0), 1, skip))
	var top: float = (float(roof.position.y) - 1.0) if not roof.is_empty() else p.y + 24.0
	var y := p.y
	while y + 2.0 <= top:
		y += 2.0
		if not _seen(cam, b, Vector3(p.x, y, p.z)):
			b.global_position = Vector3(p.x, y, p.z)
			b.set_meta("spawn250_entry", "drop+%d" % int(y - p.y))
			lifted += 1
			return
	b.set_meta("spawn250_entry", "drop (no room above)")

static func _seen(cam: Camera3D, b: Node3D, p: Vector3) -> bool:
	if not Probe.in_view(cam, p) or cam.global_position.distance_to(p) > 90.0: return false
	var skip: Array = [b.get_rid()] if b is CollisionObject3D else []
	if Game.player is CollisionObject3D: skip.append(Game.player.get_rid())
	return b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p, 1, skip)).is_empty()
