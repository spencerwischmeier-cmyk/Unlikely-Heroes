extends SceneTree
## g645 (dev only): writes the bots' bodies as the PC draws them (seam501's mended meshes) to raw files for art/enemies/g645.py.
##   godot --headless --path godot -s res://scripts/level/g645/g645_dump.gd -- <out folder>
func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	load("res://scripts/level/seam501/seam501.gd").warm()
	for k: String in ["roller", "crew_roller", "hornet", "crane_base", "crane_cab", "crane_magnet"]:     # g753: the Crane Bot
		var n: Node = load("res://models/%s%s.glb" % ["chars/" if k.begins_with("crane_") else "", k]).instantiate(); var i := 0
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var a := mi.mesh.surface_get_arrays(0)
			var parts := {v = a[Mesh.ARRAY_VERTEX], n = a[Mesh.ARRAY_NORMAL], t = a[Mesh.ARRAY_TANGENT], uv = a[Mesh.ARRAY_TEX_UV], i = a[Mesh.ARRAY_INDEX]}
			for p: String in parts: FileAccess.open("%s/%s%d_%s.bin" % [dir, k, i, p], FileAccess.WRITE).store_buffer(parts[p].to_byte_array())
			print(k, " ", i, " ", mi.name, " ", a[Mesh.ARRAY_VERTEX].size(), " points ", mi.mesh.get_aabb()); i += 1
		n.free()
	quit()
