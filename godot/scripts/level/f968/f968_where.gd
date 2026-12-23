extends Node
## f968 (dev only, `--f968-at=<json from an2.py>`): at places where Dodger was inside something drawn, what do his rules know of it?
const F := preload("res://scripts/level/fly339/fly339.gd")
const Fix354 := preload("res://scripts/level/fix354/fix354.gd")
var t := 0.0
var _load := " ".join(OS.get_cmdline_user_args()).contains("--f968-load=")
var _fl: Array = []      # after a load: every pennant, to say how long he was in one, where it is at that moment
var _in := [0.0, 0.0, 0.0]        # seconds in a pennant: this time, longest, all
func _process(dt: float) -> void:
	t += dt
	if not _fl.is_empty():
		var d = Game.main.get_node("Dodger").drone
		if d == null: return
		var p: Vector3 = d.global_position
		var hit := false
		for f in _fl: if is_instance_valid(f) and (f as MeshInstance3D).get_aabb().grow(0.17).has_point((f as Node3D).to_local(p)): hit = true
		if hit:
			_in[0] += dt; _in[2] += dt; _in[1] = maxf(_in[1], _in[0])
			if _in[0] <= dt: print("[f968] in a pennant at ", p.snapped(Vector3.ONE * 0.1), " t %.1f" % t)
		elif _in[0] > 0.0: print("[f968] out after %.2f s, longest %.2f, all %.2f" % _in); _in[0] = 0.0
		return
	if Engine.get_process_frames() % 300 == 0: print("[f968] t %.0f map %s todo %d" % [t, Fix354._ready_map(), F.me.todo.size() if F.me else -1])
	if not Fix354._ready_map() or not _load and (t < 20.0 or not F.me.todo.is_empty()): return
	set_process(false)
	var at := ""
	for a in OS.get_cmdline_user_args():
		# a run without a renderer cannot read MultiMesh copies: take the map and the list of a run that could
		if a.begins_with("--f968-save="):
			var f := FileAccess.open(a.substr(12), FileAccess.WRITE); f.store_var([F.me.cols, Fix354.F968._grid]); f.close()
		if a.begins_with("--f968-load="):
			var d: Array = FileAccess.open(a.substr(12), FileAccess.READ).get_var()
			F.me.cols = d[0]
			if Fix354.F968.ON: Fix354.F968._grid = d[1]
			print("[f968] loaded, %d columns %d cells, flags %d" % [d[0].size(), d[1].size(), Fix354.F968.stats.flags])
			for h in Game.level.get_children(): if String(h.name).begins_with("Env451_"):
				for g in h.find_children("*", "MeshInstance3D", true, false): if g.mesh is QuadMesh: _fl.append(g)
			set_process(true); return
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f968-at="): at = a.substr(10)
	var seen := {}
	var dg = Game.level.get_node("Dodger199")
	for r in JSON.parse_string(FileAccess.get_file_as_string(at)):
		var p := Vector3(r[0], r[1], r[2])
		var k := "%s|%s" % [r[7], p.snapped(Vector3.ONE * 0.4)]
		if not seen.has(k): seen[k] = [0, p, Vector3(r[3], r[4], r[5]), r[7]]
		seen[k][0] += 1
	for k in seen:
		var e: Array = seen[k]
		var p: Vector3 = e[1]
		var box := ""
		for b in dg.grid.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []): if is_instance_valid(b[1]) and (b[0] as AABB).grow(0.18).has_point(p): box = String(b[1].name)
		print("[f968] n %d at %s vesk %s map %s f968 %s box '%s' in %s" % [e[0], p.snapped(Vector3.ONE * 0.01), (e[2] as Vector3).snapped(Vector3.ONE * 0.1), F.me.blocked_at(p, 0.12), Fix354.F968.hit(p), box, e[3]])
	print("[f968] stats ", Fix354.F968.stats, " cells ", Fix354.F968._grid.size())
	get_tree().quit()
