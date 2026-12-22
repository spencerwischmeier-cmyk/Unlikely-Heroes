extends RefCounted
## menu533 (2026-12-22): pausing the game (pause menu, Gizmart's shop, the gun level-up show) froze it for 85-160 ms on the cloud box, every
## time. PC, `--no-menu533`.
## Every node that pauses makes the engine reset the motion smoothing (physics interpolation) of everything below it, so Main and the level
## alone went through all 30,000 nodes twice, and every holder inside them again. The end state is that of one reset from the top.
## So the smoothing is switched off at the top while the pause is set (then no node resets anything), switched on again in the next frame,
## and reset once in the one after: three steps of 20-28 ms. Nothing moves meanwhile, and a node drawn without smoothing stands where a
## reset puts it, so the picture is the same.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-menu533") and Device.tier() == "pc" and not OS.has_feature("web")
static var _job: Job

## get_tree().paused = true
static func pause(tree: SceneTree) -> void:
	if not ON or tree.paused or not tree.physics_interpolation: tree.paused = true; return
	if _job != null and is_instance_valid(_job): _job.finish()     # (paused again within two frames)
	_job = Job.new(); _job.name = "Menu533"
	_job.was = tree.root.physics_interpolation_mode
	tree.root.add_child(_job)
	tree.root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tree.paused = true

class Job extends Node:
	var was: int
	var _n := 0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_dt: float) -> void:
		_n += 1
		if _n == 2: get_tree().root.physics_interpolation_mode = was as Node.PhysicsInterpolationMode     # (1 is the frame of the pause itself)
		elif _n >= 3: finish()

	func finish() -> void:
		set_process(false)
		if not is_inside_tree(): return
		var r := get_tree().root
		r.physics_interpolation_mode = was as Node.PhysicsInterpolationMode
		r.reset_physics_interpolation()
		queue_free()
