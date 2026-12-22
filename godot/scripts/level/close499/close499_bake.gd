extends SceneTree
## Bakes close499's joined normals: godot --headless --path . -s res://scripts/level/close499/close499_bake.gd
## Run it again if a citizen .glb changes.
const C := preload("res://scripts/level/close499/close499.gd")
const S := preload("res://scripts/level/close499/smooth499.gd")
func _initialize() -> void:
	for k: String in C.KINDS:
		var n: Node = (load("res://models/citizens/%s.glb" % k) as PackedScene).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null: continue
			var arr: Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)
			var r := Resource.new(); r.set_meta("print", C.print_of(arr))
			S.arrays(arr)
			r.set_meta("normal", arr[Mesh.ARRAY_NORMAL]); r.set_meta("tangent", arr[Mesh.ARRAY_TANGENT])
			print(k, " ", error_string(ResourceSaver.save(r, C.DIR % k, ResourceSaver.FLAG_COMPRESS)))
		n.free()
	quit()
