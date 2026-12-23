extends Node
## stuck496 (2026-12-22): the pocket behind the topiary roller in the Roof Gardens' south-east corner. The gap past its east side
## is 0.9 m wide, wider than Vesk, and behind it hedge, corner and topiary leave a space he only just fits: he ran in, got pinned
## between the three and had to hop out (11 of the 40 snags of 16 runs over the four areas' floors). The space behind the topiary is
## filled now, on snag320's layer (only Vesk's body meets it), as high as
## the edge guard that already stands on that hedge (at hedge height he could jump up and stand on nothing). `--no-stuck496` leaves it out.
const S := preload("res://scripts/level/snag320/snag320.gd")
const AT := Vector3(-52.6, 8.8, 1.6)                    # the topiary's middle (final level coordinates)
const FILL := AABB(Vector3(-53.2, 8.8, 2.1), Vector3(2.35, 3.0, 1.05))
var _f := 0
var _topiary := []            # o772: found under the title, null in it when there is none
func find_topiary() -> void:
	var here: Node = null
	for t in get_parent().find_children("Topiary*", "StaticBody3D", true, false):
		if (t as Node3D).global_position.distance_to(AT) < 0.4: here = t
	_topiary = [here]

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f < 8: return
	set_physics_process(false)
	if _topiary.is_empty(): find_topiary()
	var here: bool = is_instance_valid(_topiary[0])
	if here:
		var b := StaticBody3D.new(); b.name = "Stuck496Fill"; b.collision_layer = S.SLOT_LAYER; b.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = FILL.size; cs.shape = sh
		b.add_child(cs); get_parent().add_child(b); b.global_position = FILL.get_center()
	if " --stuck496-" in " " + " ".join(OS.get_cmdline_user_args()): print("[stuck496] topiary pocket filled: ", here)
