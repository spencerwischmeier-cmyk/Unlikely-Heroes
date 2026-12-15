extends Node
## craft452 stills (dev, xvfb): `--craft452-shots=<dir>` [`--craft452-spots=<json>` reuses the spots of an earlier run,
## so a `--no-craft452` run films the same places]. Three strips of 6 frames from a fixed camera:
##   ship   the next take-off ship to leave, from beside its pad (start + climb)
##   car    the sky-car lane spot craft452 lifted most (where the lane ran through a building)
##   evac   the evacuation shuttle coming in to the dock
## Writes <dir>/<subject>_<n>.png and <dir>/spots.json; tools/strips.py builds the sheets.

const F := preload("res://scripts/level/flake265/flake265.gd")
var L: Node3D
var out := ""
var spots_in := ""
var only := ""      # `--craft452-only=car,ship,evac`
var cam: Camera3D
var spots := {}
var track: Callable    # returns the point the fixed camera turns to follow (or Vector3.INF)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--craft452-shots="): out = a.get_slice("=", 1)
		if a.begins_with("--craft452-spots="): spots_in = a.get_slice("=", 1)
		if a.begins_with("--craft452-only="): only = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _gw(sec: float) -> bool:
	var t := 0.0
	while t < sec:
		if not await F.frame(self): return false
		if cam:
			cam.current = true
			if track.is_valid():
				var at: Vector3 = track.call()
				if at != Vector3.INF and at.distance_to(cam.global_position) > 1.0: cam.look_at(at, Vector3.UP)
		t += get_process_delta_time()
	return true

func _shot(name_: String) -> void:
	cam.current = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("[craft452shots] ", name_)

func _look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.current = true

func _strip(subj: String, n: int, gap: float) -> bool:
	for i in n:
		await _shot("%s_%d" % [subj, i])
		if not await _gw(gap): return false
	return true

func _run() -> void:
	if not await _gw(20.0): return
	var P := L.find_child("Panic", false, false)
	var traffic: Node = P.get_node_or_null("Traffic") if P else null
	var evac: Node = P.get_node_or_null("Evac") if P else null
	var C := L.get_node_or_null("Craft452")
	# wait for the lifts (sky208 boxes) and their rise-in
	if not await _gw(12.0): return
	cam = Camera3D.new(); cam.name = "Craft452Cam"; cam.fov = 60.0; cam.far = 3000.0; L.add_child(cam)
	if spots_in != "":
		spots = JSON.parse_string(FileAccess.get_file_as_string(spots_in))
	elif C:
		spots = _spots_from(C)
	var f := FileAccess.open(out + "/spots.json", FileAccess.WRITE); f.store_string(JSON.stringify(spots, "  ")); f.close()
	# car lane
	if spots.has("car") and _want("car"):
		var at := _v(spots.car.at); var side := _v(spots.car.side)
		var lf := float(spots.car.get("lift", 0.0))
		var mid := at + Vector3(0, lf * 0.5, 0)
		_look(mid + side * (70.0 + lf) + Vector3(0, 6, 0), mid)
		# the next car to come within 25 m of the spot (lane height there, lifted or not)
		var waited := 0.0
		var near_car := func() -> Vector3:
			if traffic == null: return Vector3.INF
			var best := Vector3.INF
			for c in traffic.get("cars"):
				if String(c.mode) != "lane": continue
				var q: Vector3 = traffic._lane_xf(c).origin
				if Vector2(q.x - at.x, q.z - at.z).length() < 25.0 and (best == Vector3.INF or q.distance_to(at) < best.distance_to(at)): best = q
			return best
		while waited < 120.0 and near_car.call() == Vector3.INF:
			if not await _gw(0.1): return
			waited += 0.1
		if not await _strip("car", 6, 0.25): return
	# take-off ship: the next relaunch
	if traffic and _want("ship"):
		var ships: Array = traffic.get("ships")
		var u := {}
		for i in ships.size(): u[i] = float(ships[i].u)
		var waited := 0.0
		var got := -1
		while waited < 200.0 and got < 0:
			if not await F.frame(self): return
			waited += get_process_delta_time()
			for i in ships.size():
				if float(ships[i].u) < float(u[i]) - 0.3: got = i; break
				u[i] = float(ships[i].u)
		if got >= 0:
			var s: Dictionary = ships[got]
			var p0: Vector3 = s.p0
			var away := (Vector3((s.p2 as Vector3).x, 0, (s.p2 as Vector3).z) - Vector3(p0.x, 0, p0.z)).normalized()
			var side := away.cross(Vector3.UP).normalized()
			_look(p0 + side * 60.0 - away * 25.0 + Vector3(0, 15, 0), p0 + Vector3(0, 8, 0))
			spots["ship_pad"] = [p0.x, p0.y, p0.z]
			var sn := s.node as Node3D
			track = func() -> Vector3: return sn.global_position if is_instance_valid(sn) else Vector3.INF
			if not await _strip("ship", 6, 0.8): return
			track = Callable()
	# evac shuttle arriving
	if evac and _want("evac"):
		var waited := 0.0
		while waited < 240.0 and String(evac.get("state")) != "arrive":
			if not await _gw(0.25): return
			waited += 0.25
		if String(evac.get("state")) == "arrive":
			var dock: Vector3 = evac.get("DOCK")
			var sh := evac.get("ship") as Node3D
			_look(dock + Vector3(-45, 14, -30), dock + Vector3(0, 20, 40))
			track = func() -> Vector3: return sh.global_position if sh and is_instance_valid(sh) and sh.visible else Vector3.INF
			if not await _strip("evac", 6, 1.3): return
			track = Callable()
	print("[craft452shots] done")
	get_tree().quit()

func _want(x: String) -> bool: return only == "" or x in only.split(",")

func _v(a) -> Vector3: return Vector3(a[0], a[1], a[2])

func _spots_from(C: Node) -> Dictionary:
	var r := {}
	var best := 0.0
	for l in C.get("_lifts"):
		var need: PackedFloat32Array = l.need; var pts: Array = l.pts
		for i in need.size():
			if need[i] > best:
				best = need[i]
				var p: Vector3 = pts[i]; var q: Vector3 = pts[(i + 1) % pts.size()]
				var side := (q - p).cross(Vector3.UP).normalized()
				r["car"] = { at = [p.x, p.y, p.z], side = [side.x, side.y, side.z], lift = need[i] }
	return r
