extends SceneTree
## g644 (dev only): writes each citizen's body as the PC draws it (close499's joined normals) to raw files for art/citizens/g644.py.
##   godot --headless --path godot -s res://scripts/level/g644/g644_dump.gd -- <out folder>
const C499 := preload("res://scripts/level/close499/close499.gd")
func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	for k: String in C499.KINDS:
		var n: Node = load("res://models/citizens/%s.glb" % k).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null: continue
			if not C499._swap(mi.mesh, load(C499.DIR % k)): push_error("g644: no joined normals for " + k)
			var a := mi.mesh.surface_get_arrays(0)
			for part in {v = Mesh.ARRAY_VERTEX, n = Mesh.ARRAY_NORMAL, t = Mesh.ARRAY_TANGENT, uv = Mesh.ARRAY_TEX_UV, i = Mesh.ARRAY_INDEX}:
				var arr = a[{v = Mesh.ARRAY_VERTEX, n = Mesh.ARRAY_NORMAL, t = Mesh.ARRAY_TANGENT, uv = Mesh.ARRAY_TEX_UV, i = Mesh.ARRAY_INDEX}[part]]
				FileAccess.open("%s/%s_%s.bin" % [dir, k, part], FileAccess.WRITE).store_buffer(arr.to_byte_array())
			print(k, " ", a[Mesh.ARRAY_VERTEX].size(), " points ", mi.mesh.get_aabb())
			break
		n.free()
	quit()
