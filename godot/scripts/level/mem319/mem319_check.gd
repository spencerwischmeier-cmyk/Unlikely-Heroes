extends Node
## mem319: `--mem319-faces-check[=secs]` proves mem319.faces() gives exactly Mesh.get_faces() for every mesh in the level
## (same points, same order). It calls get_faces() itself, so a check run keeps the old caches: measure without it.
const M319 := preload("res://scripts/level/mem319/mem319.gd")
var at := 30.0
var t := 0.0
var fired := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mem319-faces-check="): at = float(a.get_slice("=", 1))

func _process(dt: float) -> void:
	t += dt
	if fired or t < at: return
	fired = true
	var seen := {}
	var same := 0
	var bad := 0
	var tris := 0
	var kinds := {}
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (n as MeshInstance3D).mesh
		if m == null or seen.has(m): continue
		seen[m] = true
		var a := M319.faces(m)
		var b := m.get_faces()
		if a == b:
			same += 1; tris += a.size() / 3
		else:
			bad += 1
			if bad <= 4:
				print("[mem319] FACES DIFFER %s %s: %d vs %d points" % [m.get_class(), m.resource_path, a.size(), b.size()])
				for i in mini(6, a.size()): print("   %s  |  %s" % [a[i], b[i] if i < b.size() else "-"])
		kinds[m.get_class()] = int(kinds.get(m.get_class(), 0)) + 1
	print("[mem319] faces check at %.0f s: %d meshes identical (%d triangles), %d differ; kinds %s" % [t, same, tris, bad, kinds])
