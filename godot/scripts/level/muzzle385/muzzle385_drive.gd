extends Node
## muzzle385 driver (`--muzzle385-drive`, with --liberate=all --no-bots --at=pz_busker): for every level 1 weapon, three
## scenes of 4 s each, firing held: "turn" (standing, the camera swings 340 deg/s), "run" (strafing at full speed while
## firing) and "wall" (Vesk 0.35 m from the nearest wall, facing it). Sets muzzle385_log.tag, then quits.
const LOG := preload("res://scripts/level/muzzle385/muzzle385_log.gd")
const SCENES := ["turn", "run", "wall"]
var step := -1
var t := 0.0
var started := false
var home := Vector3.ZERO

func _ready() -> void:
	process_priority = -100
	_go.call_deferred()

func _go() -> void:
	var gt := 0.0
	while gt < 40.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		gt += get_process_delta_time()
	var c = Game.combat
	for id in c.ORDER: Game.data.unlocked[id] = true
	c._load_weapons()
	home = Game.player.global_position
	started = true
	print("[muzzle385] drive start at %s" % home)

func _physics_process(dt: float) -> void:
	if not started: return
	var c = Game.combat
	var pl = Game.player
	c.invuln = 99.0; c.hull = c.max_hull
	t += dt
	if step < 0 or t >= 4.0:
		_release()
		step += 1; t = 0.0
		if step >= c.ORDER.size() * SCENES.size():
			print("[muzzle385] drive done")
			get_tree().quit(); return
		var id: String = c.ORDER[step / SCENES.size()]
		var sc: String = SCENES[step % SCENES.size()]
		c.equip(id); c.heat = 0.0; c.overheated = false; c.cool = 0.0
		if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)
		pl.global_position = home; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		if sc == "wall": _to_wall(pl)
		LOG.tag = "%s\t%s" % [sc, id]
		return
	var sc2: String = SCENES[step % SCENES.size()]
	if t < 0.4: return      # settle
	var id2: String = c.ORDER[step / SCENES.size()]
	if c.uses_ammo(id2): c.wdata[id2].ammo = c.max_ammo(id2)
	if c.current == "arc_lancer" and t > 3.0: Input.action_release("fire"); return      # (the last second: the coil cools)
	Input.action_press("fire")
	match sc2:
		"turn": Game.cam.yaw += deg_to_rad(340.0) * dt
		"run":
			Input.action_press("move_right" if fmod(t, 2.0) < 1.0 else "move_left")

func _release() -> void:
	for a in ["fire", "move_left", "move_right"]: Input.action_release(a)

## the nearest wall within 12 m at chest height: stand 0.35 m off it, facing it
func _to_wall(pl) -> void:
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	var best := 99.0; var bp := Vector3.ZERO; var bn := Vector3.ZERO
	for i in 24:
		var a := TAU * i / 24.0
		var d := Vector3(sin(a), 0, cos(a))
		var o: Vector3 = home + Vector3(0, 1.2, 0)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 12.0, 1, [(pl as CollisionObject3D).get_rid()]))
		if h.is_empty() or absf((h.normal as Vector3).y) > 0.3: continue
		var dd := o.distance_to(h.position)
		if dd < best: best = dd; bp = h.position; bn = h.normal
	if best > 50.0: return
	var n := Vector3(bn.x, 0, bn.z).normalized()
	pl.global_position = Vector3(bp.x, home.y, bp.z) + n * 0.35
	pl.reset_physics_interpolation()
	Game.cam.yaw = atan2(-n.x, -n.z)
	pl.face_yaw = Game.cam.yaw
