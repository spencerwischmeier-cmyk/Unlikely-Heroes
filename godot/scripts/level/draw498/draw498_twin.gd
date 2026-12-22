extends MeshInstance3D
## draw498: put on a pop222 shadow stand-in once its triangles are in a merged shadow batch. It draws nothing itself
## (mesh taken off) but stays under its piece, so it hears the piece move, hide, show or leave, and tells draw498.
var own: Node               # draw498.gd
var idx := -1               # its row there

func _notification(what: int) -> void:
	if idx < 0: return
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE:
		if is_instance_valid(own): own.stir(idx)
