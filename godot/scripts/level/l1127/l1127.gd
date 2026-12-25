extends RefCounted
## l1127 (2026-12-25, `--no-l1127` = off, PC only): the dock workers by the Crane Yard (life70, gate island and Container Row) only
## knew the small bots. With those gone they chatted on beside the raging Crane Bot, and waved and hopped at Vesk in the middle of
## the fight as if it were won. And panic/crowd.gd eased walkers over a step, so one who stopped
## on it stayed half sunk. Same people, places and clips:
##   CHEER   a living boss near Vesk counts as a fight, so the cheer waits until it is beaten
##   WATCH   within 60 m of it they stop talking and look at it, within 24 m they duck, turned away from it
##   STEP    who stops on a step finishes it
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1127") and Device.tier() == "pc"
const DUCK := 24.0
const WATCH := 60.0

## life48._process, with its look at the bots (three times a second): the living boss within 80 m of Vesk, or null
static func boss(tree: SceneTree, pp: Vector3) -> Node3D:
	if not ON: return null
	for b in tree.get_nodes_in_group("boss"):
		if b is Node3D and b.is_inside_tree() and b.get("dead") != true and (b as Node3D).global_position.distance_to(pp) < 80.0: return b
	return null

## life48._person_step: what somebody at `at` does about it, "" = nothing. A step more to stop ducking than to start
static func does(b: Node3D, at: Vector3, clip: String) -> String:
	var d := Vector2(b.global_position.x - at.x, b.global_position.z - at.z).length()
	if d < DUCK + (4.0 if clip == "cower" else 0.0): return "cower"
	return "look" if d < WATCH else ""

## crowd._follow, stopped at the end of a path: remember the floor there if they are still on their way up or down to it
static func stop(C: Node, p: Dictionary) -> void:
	p.erase("l1127")
	if not ON: return
	var y: float = C._floor_y(C.layers[p.layer], p.pos)
	if absf(y - p.pos.y) > 0.02 and absf(y - p.pos.y) < 0.5: p.l1127 = Vector3(p.pos.x, y, p.pos.z)

## crowd._step, standing there (a nudge aside: forget it)
static func settle(p: Dictionary, dt: float) -> void:
	var at: Vector3 = p.l1127
	if Vector2(at.x - p.pos.x, at.z - p.pos.z).length() > 0.3: p.erase("l1127"); return
	p.pos.y = lerpf(p.pos.y, at.y, 1.0 - exp(-12.0 * dt))
	if absf(p.pos.y - at.y) < 0.01: p.pos.y = at.y; p.erase("l1127")
