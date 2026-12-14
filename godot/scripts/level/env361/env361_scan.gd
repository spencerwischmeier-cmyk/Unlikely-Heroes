extends Node
## env361 dev scan (headless is fine): `--env361-scan=<out prefix>` finds big flat upright collision faces (candidate blank
## walls) by casting horizontal rays over every island, writes <prefix>_walls.tsv (one face per row: area, centre, normal,
## width, height, floor y, clear distance in front) and <prefix>_views.txt (a camera for each, for env361_shots.gd).
const STEP := 2.0
const DIRS := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const HEIGHTS := [1.2, 2.7, 4.2, 5.7, 7.2, 8.7, 10.2, 11.7]
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	var prefix := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--env361-scan="): prefix = a.substr(14)
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var cols := {}     # "dir|plane" -> {along_idx: span_count}
	var rays := 0
	var t0 := Time.get_ticks_msec()
	for k in L.islands:
		var r: Rect2 = L.islands[k]
		var y0: float = L.heights.get(k, 0.0)
		print("[env361] scanning ", k, " rays so far ", rays, " ms ", Time.get_ticks_msec() - t0)
		# origins: every 2 m inside the island (rays go out to the walls), and every 2 m along a line 2.5 m outside each side
		# (rays go inward, to the outward faces of buildings at the island's rim)
		var origins: Array = []
		var x := r.position.x + 0.5
		while x < r.end.x:
			var z := r.position.y + 0.5
			while z < r.end.y:
				origins.append(Vector3(x, 0, z)); z += STEP
			x += STEP
		x = r.position.x + 0.5
		while x < r.end.x:
			origins.append(Vector3(x, 0, r.position.y - 2.5)); origins.append(Vector3(x, 0, r.end.y + 2.5)); x += STEP
		var zz := r.position.y + 0.5
		while zz < r.end.y:
			origins.append(Vector3(r.position.x - 2.5, 0, zz)); origins.append(Vector3(r.end.x + 2.5, 0, zz)); zz += STEP
		for og in origins:
			var x0: float = og.x; var z0: float = og.z
			for di in 4:
				var d: Vector3 = DIRS[di]
				var span := 0
				var plane := INF
				for hi in HEIGHTS.size():
					var o := Vector3(x0, y0 + HEIGHTS[hi], z0)
					var q := PhysicsRayQueryParameters3D.create(o, o + d * 9.0); q.collision_mask = 0xFFFFF
					var h := sp.intersect_ray(q); rays += 1
					if h.is_empty() or absf((h.normal as Vector3).y) > 0.12 or absf((h.normal as Vector3).dot(-d)) < 0.97: break
					var pl: float = (h.position.x if absf(d.x) > 0.5 else h.position.z)
					if plane == INF: plane = pl
					elif absf(pl - plane) > 0.12: break
					span += 1
				if span >= 3 and plane != INF:
					var key := "%d|%.1f" % [di, snappedf(plane, 0.25)]
					if not cols.has(key): cols[key] = []
					cols[key].append([(z0 if absf(d.x) > 0.5 else x0), span, y0, plane, k, x0, z0])
	print("[env361] scan rays ", rays)
	var rows := PackedStringArray(); var views := PackedStringArray()
	for key in cols:
		var arr: Array = cols[key]
		arr.sort_custom(func(a, b): return a[0] < b[0])
		var di := int(key.split("|")[0])
		var d: Vector3 = DIRS[di]
		var i := 0
		while i < arr.size():
			var j := i
			while j + 1 < arr.size() and arr[j + 1][0] - arr[j][0] <= STEP + 0.01 and absf(arr[j + 1][2] - arr[i][2]) < 0.3: j += 1
			var w: float = arr[j][0] - arr[i][0] + STEP
			var mn := 99
			for t in range(i, j + 1): mn = mini(mn, int(arr[t][1]))
			var avg := 0.0
			for t in range(i, j + 1): avg += float(arr[t][1])
			avg /= (j - i + 1)
			var hgt: float = (mn - 1) * 1.5 + 1.8
			if w >= 5.0 and hgt >= 3.0:
				var mid: float = (arr[i][0] + arr[j][0]) * 0.5
				var plane: float = arr[i][3]
				var c := Vector3(plane, arr[i][2] + hgt * 0.5, mid) if absf(d.x) > 0.5 else Vector3(mid, arr[i][2] + hgt * 0.5, plane)
				var outn := -d
				# how far is the air in front of the face clear (at mid height)?
				var q := PhysicsRayQueryParameters3D.create(c + outn * 0.3, c + outn * 14.0); q.collision_mask = 0xFFFFF
				var h := sp.intersect_ray(q)
				var clear := 14.0 if h.is_empty() else (h.position as Vector3).distance_to(c)
				var area: String = str(arr[i][4])
				rows.append("%s\t%s\tc=%.1f,%.1f,%.1f\tn=%.0f,%.0f\tw=%.0f h=%.1f\tfloor=%.1f\tclear=%.1f\tw*h=%.0f" % [area, key, c.x, c.y, c.z, outn.x, outn.z, w, hgt, arr[i][2], clear, w * hgt])
				var dist := clampf(clear - 0.6, 3.0, 11.0)
				var cam := c + outn * dist + Vector3(0, minf(1.5, hgt * 0.1) - hgt * 0.5 + 1.6, 0)
				views.append("w%d_%s %.1f %.1f %.1f %.1f %.1f %.1f 60" % [views.size(), area, cam.x, cam.y, cam.z, c.x, c.y, c.z])
			i = j + 1
	rows.sort()
	if prefix != "":
		var f := FileAccess.open(prefix + "_walls.tsv", FileAccess.WRITE); f.store_string("\n".join(rows)); f.close()
		var g := FileAccess.open(prefix + "_views.txt", FileAccess.WRITE); g.store_string("\n".join(views)); g.close()
	print("[env361] scan faces: ", rows.size())
	get_tree().quit()
