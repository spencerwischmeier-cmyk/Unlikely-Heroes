extends Node
## visual495 dev: `--visual495-spikes` (xvfb GL, --no-bots: headless has no multimesh transforms): looks up from the top of every hanging rock
## spike (Below84/UnderSpikes) and prints the ones with nothing drawn within 2.5 m above them, i.e. hanging in the air.
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	get_viewport().disable_3d = true
	for i in 1100:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var parts: Array = []       # [world box, mesh, transform, name]
	for g in Game.level.find_children("*", "GeometryInstance3D", true, false):
		var n := g as GeometryInstance3D
		if not n.is_visible_in_tree() or n.name == &"UnderSpikes" or n is GPUParticles3D or n is CPUParticles3D: continue
		if n is MeshInstance3D and n.mesh: _add(parts, n.mesh, n.global_transform, n)
		elif n is CSGShape3D and n.is_root_shape():          # the level's floors are CSG: without them almost every spike reads as floating
			var gm: Array = n.get_meshes()
			if gm.size() > 1 and gm[1]: _add(parts, gm[1], n.global_transform * (gm[0] as Transform3D), n)
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for i in n.multimesh.instance_count: _add(parts, n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(i), n)
	var tot := 0; var air := 0
	for m in Game.level.find_children("UnderSpikes*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = m.multimesh
		for i in mm.instance_count:
			var xf: Transform3D = m.global_transform * mm.get_instance_transform(i)
			var b: AABB = xf * mm.mesh.get_aabb()
			if b.size.y < 0.05: continue
			tot += 1
			var c := b.get_center()
			var near := INF; var who := ""
			for off in [Vector2.ZERO, Vector2(0.25, 0), Vector2(-0.25, 0), Vector2(0, 0.25), Vector2(0, -0.25)]:
				var o := Vector3(c.x + off.x * b.size.x, b.end.y - minf(0.6, b.size.y * 0.3), c.z + off.y * b.size.z)
				for p in parts:
					var pb: AABB = p[0]
					if o.x < pb.position.x or o.x > pb.end.x or o.z < pb.position.z or o.z > pb.end.z or pb.end.y < o.y or pb.position.y > o.y + 3.5: continue
					var f: PackedVector3Array = (p[1] as Mesh).get_faces(); var x2: Transform3D = p[2]
					for k in range(0, f.size() - 2, 3):
						var h = Geometry3D.ray_intersects_triangle(o, Vector3.UP, x2 * f[k], x2 * f[k + 1], x2 * f[k + 2])
						if h != null and h.y - o.y < near: near = h.y - o.y; who = p[3]
				if near < 0.7: break
			if near > 2.5 + minf(0.6, b.size.y * 0.3):
				air += 1
				print("[spikes] in the air: top %s size %s dist to Vesk's start %.0f" % [Vector3(c.x, b.end.y, c.z).snapped(Vector3.ONE * 0.1), b.size.snapped(Vector3.ONE * 0.1), c.distance_to(Vector3(0, 0, 136))])
	print("[spikes] %d spikes, %d with nothing above them" % [tot, air])
	get_tree().quit()

func _add(parts: Array, mesh: Mesh, xf: Transform3D, n: Node) -> void:
	var b: AABB = xf * mesh.get_aabb()
	if b.size.x > 300.0 and not (n is CSGShape3D): return
	parts.append([b, mesh, xf, String(n.name)])
