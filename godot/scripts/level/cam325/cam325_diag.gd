extends "res://scripts/level/cam293/cam293_cases.gd"
## cam325 diagnosis (`--cam325-diag[=secs]`, a live fight under xvfb like `--cam293-live`): on every judged blocked frame it also says
## what cam187 made of the blocking piece: the unit holding it (cam220 multimesh / mesh unit, cam146 block, awning, sign, or NONE),
## the unit's box, whether cam187 has it hidden, and the rays cam187 itself would count (its reach).
const C220 := preload("res://scripts/level/cam220/cam220.gd")

func _run() -> void:
	await get_tree().create_timer(5.0).timeout
	if OS.get_cmdline_user_args().has("--cam325-units"):
		await get_tree().create_timer(10.0).timeout
		var by := {}
		for u in C220._units:
			if not String(u.name).begins_with("c220mm:"): continue
			var nm := String(u.name)
			if not by.has(nm): by[nm] = []
			by[nm].append("%d bales box %s at %s" % [u.mm.size(), (u.box as AABB).size.snapped(Vector3.ONE * 0.1), (u.box as AABB).get_center().snapped(Vector3.ONE * 0.1)])
		for nm in by:
			print("[cam325-units] %s: %d units" % [nm, by[nm].size()])
			for l in by[nm]: print("[cam325-units]    ", l)
		for n in Game.level.find_children("*", "MultiMeshInstance3D", true, false):
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm and String(n.name).contains("ale"):
				print("[cam325-units] multimesh %s instances %d path %s layers %d" % [n.name, mm.instance_count, Game.level.get_path_to(n), (n as VisualInstance3D).layers])
				for i in mini(mm.instance_count, 24):
					var g: Transform3D = (n as Node3D).global_transform * mm.get_instance_transform(i)
					print("[cam325-units]      #%d at %s box %s" % [i, g.origin.snapped(Vector3.ONE * 0.1), (g * mm.mesh.get_aabb()).size.snapped(Vector3.ONE * 0.1)])
		print("[cam325-units] cam220 rects %s" % [C220._rects(Game.level)])
		const C325 := preload("res://scripts/level/cam325/cam325.gd")
		for sh in C325._aw:
			var bx := AABB(); var first := true
			for m in C325._aw[sh].meshes:
				var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				bx = b if first else bx.merge(b); first = false
			print("[cam325-units] awning %s: %d merged meshes, %d source pieces, box %s .. %s" % [sh, C325._aw[sh].meshes.size(), C325._aw[sh].src.size(), bx.position.snapped(Vector3.ONE * 0.1), bx.end.snapped(Vector3.ONE * 0.1)])
		C325._arena_back(Game.level)
		for u in C325._back: print("[cam325-units] back %s %d bales box %s at %s" % [u.name, u.mm.size(), (u.box as AABB).size.snapped(Vector3.ONE * 0.1), (u.box as AABB).get_center().snapped(Vector3.ONE * 0.1)])
		var life: Node3D = Game.level.get_node_or_null("Spread_yard/YardLife")
		if life: print("[cam325-units] YardLife global %s" % life.global_transform.origin)
		var c187: Node = Game.level.get_node_or_null("Cam187")
		if c187:
			c187._refresh()
			var nn := 0
			for u in c187._units: if String(u.name).ends_with("325") or String(u.name).contains("325:"): nn += 1
			print("[cam325-units] cam187 lists %d cam325 units near Vesk now" % nn)
		get_tree().quit(); return
	var secs := 60.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam325-diag="): secs = float(a.substr(14))
	_refresh()
	var gt := 0.0; var f := 0; var rt := 0.0; var n := 0; var bl := 0
	var c187: Node = Game.level.get_node_or_null("Cam187")
	while gt < secs:
		await get_tree().process_frame
		gt += get_process_delta_time(); f += 1
		if f % 4 != 0: continue
		if gt - rt > 5.0: rt = gt; _refresh()
		var r := _judge(); n += 1
		if r.hits < 5 and r.inside == "": continue
		bl += 1
		var key: String = ("inside " + r.inside) if r.inside != "" else _top(r.names)
		print("[cam325-diag] t %.1f rays %d %s lens %s vesk %s" % [gt + 5.0, r.hits, key, (r.lens as Vector3).snapped(Vector3.ONE * 0.1), Game.player.global_position.snapped(Vector3.ONE * 0.1)])
		print("[cam325-diag]     %s" % _who(c187, key))
	print("[cam325-diag] RESULT blocked %d/%d judged frames" % [bl, n])
	get_tree().quit()

func _who(c187: Node, key: String) -> String:
	if c187 == null: return "cam187 off"
	var path := key.split(" [")[0].replace("inside ", "")
	var idx := -1
	if path.contains("#"): idx = int(path.get_slice("#", 1)); path = path.get_slice("#", 0)
	var node: Node = Game.level.get_node_or_null(path)
	if node == null: node = get_tree().root.get_node_or_null(path)
	if node == null: return "node not found " + path
	var units: Array = c187._units
	for u in units:
		var hit := false
		for e in u.get("mm", []): if e.n == node and (idx < 0 or e.i == idx): hit = true
		for m in u.ms: if m == node: hit = true
		if not hit: continue
		var k: int = c187._key(u)
		return "unit %s box %s pieces %d hidden %s (cam187 hides %d of max %d)" % [u.name, (u.box as AABB).size.snapped(Vector3.ONE * 0.1), u.ms.size() + u.get("mm", []).size(), c187.hid.has(k), c187.hid.size(), c187.MAX_HID]
	# not in cam187's list this 2 s: is it in cam220's built list at all?
	var built := 0
	for u in C220._units:
		for e in u.get("mm", []): if e.n == node and (idx < 0 or e.i == idx): built += 1
		for m in u.ms: if m == node: built += 1
	var mm := ""
	if node is MultiMeshInstance3D: mm = " multimesh %d instances" % (node as MultiMeshInstance3D).multimesh.instance_count
	return "NOT A UNIT now (cam220 built list has it %d times, %d units listed now, cam220 built %s done %s)%s class %s layers %d meta %s" % [built, units.size(), C220._built, C220._done, mm, node.get_class(), (node as VisualInstance3D).layers if node is VisualInstance3D else -1, node.get_meta_list()]
