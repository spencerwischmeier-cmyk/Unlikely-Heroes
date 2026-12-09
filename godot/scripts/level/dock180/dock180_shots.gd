extends Node
## dock180 dev stills (`--dock180-shots=<prefix>`, `--dock180-cams=name:px,py,pz,tx,ty,tz;name2:...` in world
## coordinates, optional `--dock180-wait=<frames>` extra settle frames per view): puts the player at each look-at
## point, a free camera at the eye point, saves <prefix>_<name>.png and quits. Report-only tool.
var prefix := ""
var cams: Array = []
var wait := 0
var _i := -1
var _f := 0
var _cam: Camera3D
var dump := Rect2()
var _dumped := false
var dump_only := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dock180-shots="): prefix = a.substr(16)
		elif a.begins_with("--dock180-wait="): wait = int(a.substr(15))
		elif a == "--dock180-dump-decals": dump_only = true
		elif a.begins_with("--dock180-dump="):
			var d := a.substr(15).split(",")
			dump = Rect2(float(d[0]), float(d[1]), float(d[2]) - float(d[0]), float(d[3]) - float(d[1]))
		elif a.begins_with("--dock180-cams="):
			for c in a.substr(15).split(";", false):
				var kv := c.split(":")
				var n := kv[1].split(",")
				if n[0].begins_with("@"):   # name:@NodeName#index,ox,oy,oz : eye = that node + offset, looking at the node
					cams.append([kv[0], n[0], Vector3(float(n[1]), float(n[2]), float(n[3]))])
				else:
					cams.append([kv[0], Vector3(float(n[0]), float(n[1]), float(n[2])), Vector3(float(n[3]), float(n[4]), float(n[5]))])

func _dump() -> void:
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var n3 := n as Node3D
		if n3 == null or not n3.is_inside_tree(): continue
		var p := n3.global_position
		if not dump.has_point(Vector2(p.x, p.z)): continue
		if dump_only and not n3 is Decal: continue
		if n3 is MeshInstance3D or n3 is MultiMeshInstance3D or n3 is GPUParticles3D or n3 is OmniLight3D or n3 is CollisionShape3D or n3 is Label3D or n3 is Decal:
			if n3 is MeshInstance3D and (n3.get_parent() is MeshInstance3D): continue
			var pa := n3.get_parent()
			if n3 is Decal:
				print("[dock180-dump] Decal %s yaw %.2f size %s (%.1f,%.1f,%.1f)" % [(n3 as Decal).texture_albedo.resource_path.get_file() if (n3 as Decal).texture_albedo else "-", n3.global_rotation.y, (n3 as Decal).size, p.x, p.y, p.z])
				continue
			print("[dock180-dump] %s %s <%s/%s> (%.1f,%.1f,%.1f)%s" % [n3.get_class(), n3.name, pa.name if pa else "", pa.get_parent().name if pa and pa.get_parent() else "", p.x, p.y, p.z, "" if n3.is_visible_in_tree() else " HIDDEN"])

func _process(_dt: float) -> void:
	if dump.size != Vector2.ZERO and not _dumped and Engine.get_process_frames() > 140:
		_dumped = true; _dump()
		if prefix == "": get_tree().quit()
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _f > 36 + wait:
		_i += 1; _f = 0
		if _i >= cams.size(): get_tree().quit(); return
		var c: Array = cams[_i].duplicate()
		if c[1] is String:
			var local := (c[1] as String).begins_with("@@")   # @@Name#i: the offset is in the node's own frame
			var q: PackedStringArray = (c[1] as String).substr(2 if local else 1).split("#")
			var nodes := get_tree().root.find_children(q[0], "Node3D", true, false)
			var nd: Node3D = nodes[int(q[1]) if q.size() > 1 and int(q[1]) < nodes.size() else 0] if not nodes.is_empty() else null
			var at: Vector3 = nd.global_position + Vector3(0, 1.0, 0) if nd else Vector3(100, 1, 18)
			print("[dock180-shots] ", c[0], " node ", nd.get_path() if nd else "none", " at ", at, " yaw ", nd.global_rotation.y if nd else 0.0)
			c = [c[0], (nd.global_transform * (c[2] + Vector3(0, -1.0, 0)) if local and nd else at + c[2]), at]
		game.player.global_position = c[2] + Vector3(0, 1, 0); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 65.0; _cam.current = true
		_cam.global_position = c[1]
		_cam.look_at(c[2])
		return
	if _f == 30 + wait and _i >= 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, cams[_i][0]])
		print("[dock180-shots] ", cams[_i][0])
