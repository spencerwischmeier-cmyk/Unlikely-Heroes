extends Node
## blob262: dump each Node3D under the level (cleaned path, class, mesh, global position) plus multimesh instance
## positions (live transforms, or the xforms/xfs meta under headless) to a text file, then quit.
var out := ""
var at := 6.0
var _f: FileAccess

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--b262-at="): at = float(a.substr(10))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, at): return
	for o in [out, out + ".2"]:   # a second dump 3 s later marks what moves by itself (life, traffic, anims)
		_f = FileAccess.open(o, FileAccess.WRITE)
		_walk(get_parent(), "L")
		_f.close()
		print("[blob262] dumped to ", o)
		if (o == out) and not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	get_tree().quit()

static func _clean(s: String) -> String:
	if not s.begins_with("@"): return s
	var r := RegEx.new(); r.compile("[0-9]+")
	return r.sub(s, "#", true)

func _walk(n: Node, path: String) -> void:
	if n is CharacterBody3D or n == self: return
	if n is Node3D:
		var n3 := n as Node3D
		var p := n3.global_position
		var extra := ""
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			extra = (n as MeshInstance3D).mesh.resource_path.get_file() + ":" + (n as MeshInstance3D).mesh.resource_name
		_f.store_line("N\t%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%d" % [path, n.get_class(), extra, p.x, p.y, p.z, int(n3.is_visible_in_tree())])
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			var xs = n.get_meta("xforms") if n.has_meta("xforms") else (n.get_meta("xfs") if n.has_meta("xfs") else null)
			var c := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in c:
				var t: Transform3D = mm.get_instance_transform(i)
				if DisplayServer.get_name() == "headless" and xs != null and i < xs.size(): t = xs[i]
				var q := n3.global_transform * t
				_f.store_line("I\t%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f" % [path, (mm.mesh.resource_path.get_file() + ":" + mm.mesh.resource_name) if mm.mesh else "", str(i), q.origin.x, q.origin.y, q.origin.z, q.basis.get_scale().x])
	var ix := 0
	for c in n.get_children():
		_walk(c, path + "/" + _clean(c.name))
		ix += 1
