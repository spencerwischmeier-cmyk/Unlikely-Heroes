extends Node3D
## The little of the level that row_look52.gd and yard_kit.gd's container() ask for (stills only).
var islands := { yard_row = Rect2(-58, -100, 28, 38) }

func box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat; mi.position = pos; add_child(mi)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; sb.add_child(cs); mi.add_child(sb)
	return mi
