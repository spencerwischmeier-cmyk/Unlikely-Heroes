extends "res://scripts/level/surf221/surf221_probe.gd"
## a671 probe (`--a671-probe[=metres]`, with --no-title --no-bots --no-cutscenes --no-capture): what every KIND of thing Vesk can stand on
## sounds like. surf221's probe looks at a 3 m grid from above; this one goes down through every storey on a 1 m grid and groups the
## spots by thing (the collider's name path without its numbers), so one row is one kind of prop or floor (the first line counts the props a671.gd names; run it with --no-a671 too):
##   [a671] THING path | seen (nearest visible top, decals left out) -> set  xN  tops above the island floor lo..hi  size e.g. spot (why)
## `--a671-all` prints the rows whose look and set agree too.

func _run() -> void:
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	while not F.A671.ready_for(L):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	print("[a671] %d prop boxes" % F.A671.count)
	S.styles()
	Game.player.set_physics_process(false)
	_build_grid(L)
	for k in grid: grid[k] = grid[k].filter(func(e): return not _decal(e[1]))
	var step := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a671-probe="): step = float(a.substr(13))
	var out := {}
	var n := 0; var named := 0; var right := 0
	var d = Snd.director
	var pl: CharacterBody3D = Game.player
	pl.riding = false
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var isls: Array = L.islands.keys(); isls.sort()
	for isl in isls:
		var r: Rect2 = L.islands[isl]
		var h: float = float(L.heights.get(isl, 0.0))
		d.cur_island = isl
		var x := r.position.x + 0.37
		while x < r.end.x:
			var z := r.position.y + 0.37
			while z < r.end.y:
				var from := Vector3(x, h + 14.0, z)
				for storey in 6:
					var q := PhysicsRayQueryParameters3D.create(from, Vector3(x, h - 2.0, z), 1, [pl.get_rid()])
					var hit := space.intersect_ray(q)
					if hit.is_empty(): break
					from = hit.position - Vector3(0, 0.3, 0)
					if hit.normal.y < 0.7: continue
					var p: Vector3 = hit.position
					var hq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.05, 0), p + Vector3(0, 1.7, 0), 1, [pl.get_rid()])
					if not space.intersect_ray(hq).is_empty(): continue      # no room to stand
					pl.global_position = p + Vector3(0, 0.05, 0)
					var fq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.45, 0), p - Vector3(0, 1.15, 0), 1, [pl.get_rid()])
					var foot := space.intersect_ray(fq)
					if foot.is_empty() or foot.collider != hit.collider: continue     # (inside a low thing: he can't be here)
					var set: String = d.surface()
					var vis := _seen(p)
					if p.y - h > 0.25 or vis[1] == "": vis = _piece(p, vis)
					n += 1
					if vis.size() > 2 and vis[2] != "" and p.y - h > 0.3 and F.slab_at(p) == "":
						named += 1; right += int(vis[2] == set)
					var key := "%s | %s | %s -> %s" % [_kind(hit.collider), S.look_of(hit.collider).split("@")[0], vis[0], set]
					var o: Array = out.get_or_add(key, [0, INF, -INF, {}, p, vis[1], set, F.last_why])
					o[0] += 1; o[1] = minf(o[1], p.y - h); o[2] = maxf(o[2], p.y - h); o[3][isl] = true
				z += step
			x += step
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	print("[a671] %d spots; %d up on a named prop, %d of them with its own sound" % [n, named, right])
	var all := OS.get_cmdline_user_args().has("--a671-all")
	var ks := out.keys(); ks.sort()
	for k in ks:
		var o: Array = out[k]
		if o[5] == o[6] and not all: continue
		print("[a671] THING %s  x%d  %.1f..%.1f  %s e.g. %s (%s)" % [k, o[0], o[1], o[2], ",".join(o[3].keys().slice(0, 4)), (o[4] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), o[7]])
	get_tree().quit()

## every visible mesh or multimesh copy, whatever its size, by world box: [box, label, set, name]
var pieces := {}
func _build_pieces(L: Node) -> void:
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		if not (gi as Node3D).is_visible_in_tree() or gi is Label3D: continue
		var m: Material = (gi as GeometryInstance3D).material_override
		var gx := (gi as Node3D).global_transform
		var boxes := []
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D: continue
			if m == null and mm.mesh.get_surface_count() > 0: m = mm.mesh.surface_get_material(0)
			for i in mini(mm.instance_count, 400): boxes.append(gx * mm.get_instance_transform(i) * mm.mesh.get_aabb())
		elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			m = S._mat(gi); boxes.append(gx * (gi as MeshInstance3D).mesh.get_aabb())
		var lab: String = S._key(m) if m else "none"
		if _decal(lab) and lab != "?": continue
		if m and (m.get("transparency") == 1 or m.get("transparency") == 4): continue
		for b: AABB in boxes:
			if b.size.x > 30.0 or b.size.z > 30.0 or b.size.x * b.size.z < 0.12: continue
			var e := [b, lab, S.EXPECT.get(lab, ""), _path(gi), F.A671.kind_of(gi, L)]
			for x in range(floori(b.position.x / 8.0), floori(b.end.x / 8.0) + 1):
				for z in range(floori(b.position.z / 8.0), floori(b.end.z / 8.0) + 1):
					(pieces.get_or_add(Vector2i(x, z), []) as Array).append(e)

## the piece he stands on: the one whose box holds the point and ends nearest above it, the smallest on ties
func _piece(p: Vector3, vis: Array) -> Array:
	if pieces.is_empty(): _build_pieces(Game.level)
	var best := vis; var bs := INF
	for e in pieces.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []):
		var b: AABB = e[0]
		if p.x < b.position.x or p.x > b.end.x or p.z < b.position.z or p.z > b.end.z: continue
		if b.end.y < p.y - 0.15 or b.position.y > p.y - 0.02: continue
		var s := absf(b.end.y - p.y) * 4.0 + b.get_volume() * 0.1
		if s < bs: bs = s; best = ["%s {%s}" % [e[1], _strip(e[3])], e[2], e[4]]
	return best

static func _strip(p: String) -> String:
	var o := []
	for s in p.split("/"):
		if not s.begins_with("@") and not s.begins_with("Spread_"): o.append(s.rstrip("0123456789"))
	return "/".join(o.slice(0, 2))

static func _decal(lab: String) -> bool:
	return lab.contains("_blot") or lab.contains("_slab") or lab.contains("_crack") or lab.begins_with("shader:heat") or lab == "?"

func _kind(n: Node) -> String:
	var s := []
	for i in 4:
		if n == null or n == Game.level: break
		var nm := String(n.name)
		if not nm.begins_with("@") and not nm.begins_with("StaticBody") and not nm.begins_with("Spread_"): s.append(nm.rstrip("0123456789"))
		elif i == 0 and n.has_meta("prop"): s.append(str(n.get_meta("prop")))
		n = n.get_parent()
	return "/".join(s) if s.size() > 0 else "(bare)"
