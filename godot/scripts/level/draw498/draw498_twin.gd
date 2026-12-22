extends Node3D
## draw498: under a piece whose shadow is in a merged batch: hears the piece move, hide, show or leave, and tells draw498.
## Put on pop222's shadow stand-in (a MeshInstance3D), or on a plain Node3D for a piece that cast for itself.
var own: Node               # draw498.gd
var idx := -1               # its row there

func _notification(what: int) -> void:
	if idx < 0: return
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE:
		if is_instance_valid(own): own.stir(idx)
