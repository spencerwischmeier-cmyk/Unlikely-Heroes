extends Node
## i657 dev probe (`--i657-probe`, a real renderer: headless can't read batches back). Every place in level 1 where he could
## land (1 m apart, every storey, room to stand): what is drawn there, and the dust kick216 throws. One row per look and dust.
## `--i657-step=<m>`, `--i657-rows=<file>` (every row, tab separated).
const D := preload("res://scripts/level/i657/i657_drawn.gd")
const S204 := preload("res://scripts/level/step204/step204.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
var L: Node
var rows := {}
var miss := {}
var score := { all = 0, old = 0, now = 0, spoilt = 0 }
var bus := 0
var bw := 0

func _ready() -> void:
	L = Game.level if Game.level else get_parent()
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d

func _run() -> void:
	for i in 700: if not await F265.frame(self): return
	var t0 := Time.get_ticks_msec()
	var d := D.new()
	for gi in L.find_children("*", "GeometryInstance3D", true, false): d.add(gi)
	print("[i657-probe] %d drawn pieces in %d ms" % [d.ids.size(), Time.get_ticks_msec() - t0])
	var K: Node = L.get_node_or_null("Kick216"); var W = preload("res://scripts/level/water351/water351.gd")
	var pl = Game.player; pl.set_physics_process(false); Game.input_locked = true; pl.riding = false
	var step := float(_arg("--i657-step", "1"))
	var sp: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var seen := {}; var n := 0
	var body := PhysicsShapeQueryParameters3D.new(); body.shape = CapsuleShape3D.new(); body.collision_mask = 1; body.exclude = [pl.get_rid()]
	body.shape.radius = 0.3; body.shape.height = 1.7
	var isl: Dictionary = L.islands
	for k: String in isl:
		var r: Rect2 = (isl[k] as Rect2).grow(4.0); var top := float(L.heights.get(k, 0.0)) + 14.0
		var x := snappedf(r.position.x, step) + 0.13
		while x < r.end.x:
			var z := snappedf(r.position.y, step) + 0.17
			while z < r.end.y:
				var y := top
				for storey in 12:
					var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, top - 24.0, z), 1, [pl.get_rid()]))
					if h.is_empty(): break
					var p: Vector3 = h.position; y = p.y - 0.3
					var c := Vector3i(roundi(x * 10), roundi(p.y * 5), roundi(z * 10))
					if seen.has(c) or (h.normal as Vector3).y < 0.7: continue
					seen[c] = true
					if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.1, 0), p + Vector3(0, 1.7, 0), 1, [pl.get_rid()])).is_empty(): continue
					body.transform.origin = p + Vector3(0, 1.0, 0)
					if not sp.intersect_shape(body, 1).is_empty(): continue          # no room for him there
					pl.global_position = p + Vector3(0, 0.02, 0); Snd.director.cur_island = k if (isl[k] as Rect2).has_point(Vector2(x, z)) else ""
					if W.inst: W.inst._wet_f = -1
					var dust: String = K._surface()        # run with --no-i657: the old answer
					var u := d.feet(p); n += 1
					_row(k, p, dust, u, h.collider)
					var tb := Time.get_ticks_usec(); var bx := d.boxed(p); tb = Time.get_ticks_usec() - tb; bus += tb; bw = maxi(bw, tb)
					if u.is_empty() or u.kind == "" or dust == "water": continue
					var nw: String = dust if bx.is_empty() or not K.LOOK.has(bx.kind) else bx.kind
					score.all += 1; score.old += int(dust == u.kind); score.now += int(nw == u.kind); score.spoilt += int(dust == u.kind and nw != u.kind)
					if nw != u.kind:
						var bn: String = "-" if bx.is_empty() else "%s flat %s %s size %s" % [S204._key(D.material(bx.node, bx.node.mesh if bx.node is MeshInstance3D else bx.node.multimesh.mesh, 0)), bx.flat, _nm(bx.node), d.boxes[bx.k].size.snappedf(0.5)]
						var key := "drawn %s, says %s (old %s)\t%s\t%s" % [u.kind, nw, dust, _nm(u.node), bn]
						if not miss.has(key): miss[key] = [0, p.snappedf(0.1)]
						miss[key][0] += 1
				z += step
			x += step
		if not await F265.frame(self): return
	print("[i657-probe] %d places in %d ms" % [n, Time.get_ticks_msec() - t0])
	print("[i657-probe] against the triangles: ", score, " boxes mean %.0f us worst %d us" % [float(bus) / n, bw])
	var mk := miss.keys(); mk.sort_custom(func(a, b): return miss[a][0] > miss[b][0])
	for q in mk.slice(0, 60): print("[i657-miss] %d %s %s" % [miss[q][0], q, miss[q][1]])
	print("[i657-probe] slowest triangle list ", D.worst)
	var ks := rows.keys(); ks.sort_custom(func(a, b): return rows[a][0] > rows[b][0])
	var f := FileAccess.open(_arg("--i657-rows", "user://i657_rows.tsv"), FileAccess.WRITE)
	for k in ks: f.store_line("%d\t%s\t%s" % [rows[k][0], k, "\t".join(rows[k][1])])
	f.close()
	get_tree().quit()

func _row(isle: String, p: Vector3, dust: String, u: Dictionary, col: Object) -> void:
	var kd := "?none" if u.is_empty() else ("?" if u.kind == "" else String(u.kind)); var look := "nothing"; var nm := ""; var lk := ""
	if not u.is_empty():
		var m: Material = u.mat
		look = S204._key(m) if m else "nomat"
		if m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("wood") != null: look += " wood=%.1f" % float((m as ShaderMaterial).get_shader_parameter("wood"))
		var c := preload("res://scripts/level/surf221/surf221.gd").colour_of(null, m)
		if m is BaseMaterial3D: lk = "#%s met %.2f rough %.2f vc %s a %.1f" % [(m as BaseMaterial3D).albedo_color.to_html(false), (m as BaseMaterial3D).metallic, (m as BaseMaterial3D).roughness, (m as BaseMaterial3D).vertex_color_use_as_albedo, (m as BaseMaterial3D).albedo_color.a]
		elif c.a >= 0.0: lk = "#" + c.to_html(false)
		nm = _nm(u.node) + ":" + String((u.mesh as Mesh).resource_name) + ":" + (u.mesh as Mesh).resource_path.get_file()
		if m is ShaderMaterial and look == "shader:inline": lk += str((m as ShaderMaterial).shader.get_shader_uniform_list().slice(0, 6).map(func(q): return q.name))
	var k := "%s\t%s\t%s\t%s\t%s" % [dust, kd, look, nm, lk]
	if not rows.has(k): rows[k] = [0, []]
	rows[k][0] += 1
	if (rows[k][1] as Array).size() < 3: rows[k][1].append("%s %s %s" % [isle, p.snappedf(0.1), _path(col)])

func _nm(n: Node) -> String:
	var o := []
	while n != null and n != L and o.size() < 4:
		var s := String(n.name)
		o.append("@" if s.begins_with("@") else s.rstrip("0123456789")); n = n.get_parent()
	return "<".join(o)

func _path(o: Object) -> String:
	return _nm(o as Node)
