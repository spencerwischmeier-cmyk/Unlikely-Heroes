extends Node
## open237 dev scan (`--open237-scan`, headless with --no-title --no-bots --no-cutscenes --no-capture): a 1 m floor
## height map of the junkyard's first climb (control start to the scrap pile top) and the collider under each step
## up of more than 0.6 m, then quits. Area: --o237-area=x0,z0,x1,z1 (default -20,110,8,140).
func _ready() -> void:
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var a := [-20.0, 110.0, 8.0, 140.0]
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--o237-area="):
			var p := s.substr(12).split(","); for i in 4: a[i] = float(p[i])
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--o237-at="):
			for pt in s.substr(10).split(";"):
				var c := pt.split(",")
				var at := Vector3(float(c[0]), float(c[1]), float(c[2]))
				var sq := PhysicsShapeQueryParameters3D.new(); var sph := SphereShape3D.new(); sph.radius = 0.3
				sq.shape = sph; sq.transform = Transform3D(Basis(), at); sq.collision_mask = 1
				for r in space.intersect_shape(sq, 16):
					var n: Node = r.collider
					var path := ""
					var k: Node = n
					for i in 4:
						if k == null: break
						path = String(k.name) + ("/" + path if path != "" else ""); k = k.get_parent()
					var info := ""
					for ch in n.get_children():
						if ch is CollisionShape3D and (ch as CollisionShape3D).shape:
							var sh: Shape3D = (ch as CollisionShape3D).shape
							info += " %s%s @%s" % [sh.get_class(), ((" " + str((sh as BoxShape3D).size.snapped(Vector3.ONE * 0.01))) if sh is BoxShape3D else ""), (ch as Node3D).global_position.snapped(Vector3.ONE * 0.01)]
					var meshes := ""
					for m in n.get_parent().get_children():
						if m is MeshInstance3D: meshes += String(m.name) + " "
					print("[o237-scan] at %s: %s%s meta %s | sibling meshes %s" % [at, path, info, n.get_meta_list(), meshes.left(120)])
			get_tree().quit(); return
	var ex: Array = [Game.player.get_rid()] if Game.player else []
	var hm := {}
	var names := {}
	var z: float = a[1]
	while z <= a[3]:
		var row := "%6.0f " % z
		var x: float = a[0]
		while x <= a[2]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 14, z), Vector3(x, -4, z)); q.exclude = ex
			var r := space.intersect_ray(q)
			var h: float = (r.position as Vector3).y if r else -9.0
			hm[Vector2(x, z)] = h
			if r: names[Vector2(x, z)] = str((r.collider as Node).name) if r.collider is Node else "?"
			row += ("%4.1f" % h) if h > -8.0 else "  . "
			x += 1.0
		print(row)
		z += 1.0
	var hdr := "       "
	var xx: float = a[0]
	while xx <= a[2]: hdr += "%4.0f" % xx; xx += 1.0
	print(hdr)
	for k in hm:
		for d in [Vector2(1, 0), Vector2(0, 1)]:
			if hm.has(k + d) and absf(hm[k + d] - hm[k]) > 0.6 and absf(hm[k + d] - hm[k]) < 6.0:
				var hi: Vector2 = k + d if hm[k + d] > hm[k] else k
				print("[o237-scan] step %.1f m at %s (%s)" % [absf(hm[k + d] - hm[k]), hi, names.get(hi, "")])
	if Game.player: print("[o237-scan] vesk at ", Game.player.global_position)
	get_tree().quit()
