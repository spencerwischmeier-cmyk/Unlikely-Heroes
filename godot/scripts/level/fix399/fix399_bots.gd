extends Node
## fix399b: bots that come within BOT_R m of the lens get the near dither (fix399.bot_near). Ten checks a second.
const F := preload("res://scripts/level/fix399/fix399.gd")
var _t := 0.0

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.1
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and not b.has_meta("f399b") and (b as Node3D).global_position.distance_to(c) < F.BOT_R:
			F.bot_near(b)
