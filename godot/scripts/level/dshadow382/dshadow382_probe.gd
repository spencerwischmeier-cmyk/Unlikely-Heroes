extends Node
## dshadow382 probe (test tool): what happens to the sun shadows of things that move.
## `--dshadow382-probe[=file]` (with --story-auto, or any run with the camera live; headless is fine: it only reads node
## state). Every 0.1 s of game time it finds the moving things:
##   skinned bodies (Vesk, Dodger, crowd and life people, enemies, birds...: every Skeleton3D's model), hornets and other
##   bots (group "bots"), and lifts/decks/ships (AnimatableBody3D, plus nodes whose name says ship/craft/blimp/ferry).
## For each one it notes whether any of its drawn meshes casts a sun shadow (cast ON, or a SHADOWS_ONLY twin), whether it is
## on screen (in the camera frustum) and its distance from the camera. It logs:
##   POP      the shadow switched on/off while the owner stayed on screen inside the sun's shadow fade start (128 m)
##   NOSHADOW owner on screen inside the shadow distance with no casting mesh (seconds, by kind and distance band)
##   RANGE    a SHADOWS_ONLY twin whose visibility range ends before the owner's drawn meshes do (shadow leaves first)
##   COST     movers casting within the sun's shadow distance and their shadow triangles (mean/peak per sample)
## and prints a table by kind at the end (also written to the file, default user://dshadow382.txt).
## `--dshadow382-secs=s` stops after s seconds of sampling (default 480; story-auto reaches the boss arena in about that).
var args := OS.get_cmdline_user_args()
var out_file := "user://dshadow382.txt"
var secs := 480.0
var t := 0.0
var acc := 0.0
var state := {}          # id -> {cast, kind, name}
var stats := {}          # kind -> {seen, pops, pop_d[], noshadow_s, noshadow_by_band{}, cast_s}
var events: Array = []
var ranges := {}
var cost_n := 0; var cost_tris := 0; var cost_cast := 0; var peak_tris := 0; var peak_cast := 0
var BANDS := [10.0, 20.0, 36.0, 50.0, 70.0, 105.0, 160.0]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in args:
		if a.begins_with("--dshadow382-probe="): out_file = a.substr(19)
		if a.begins_with("--dshadow382-secs="): secs = float(a.substr(18))

func _kind(root: Node) -> String:
	var p := str(root.get_path()).to_lower()
	if Game.player and (root == Game.player or Game.player.is_ancestor_of(root)): return "vesk"
	if p.contains("dodger"): return "dodger"
	var n := root
	while n != null:
		if n.is_in_group("bots"):
			return "hornet" if str(n.get_script().resource_path if n.get_script() else "").contains("hornet") else "enemy"
		if n.is_in_group("boss"): return "boss"
		var s: Script = n.get_script()
		if s:
			var rp := s.resource_path
			if rp.ends_with("panic/crowd.gd"): return "crowd"
			if rp.contains("/life"): return "life"
			if rp.contains("bird"): return "bird"
		n = n.get_parent()
	if p.contains("bird") or p.contains("gull") or p.contains("pigeon"): return "bird"
	if root is AnimatableBody3D: return "platform"
	for w in ["ship", "craft", "blimp", "ferry", "barge", "tug", "plane", "copter"]:
		if p.contains(w): return "craft"
	return "other"

## mover roots: model roots of skeletons, bots, platforms, craft
func _movers() -> Array:
	var out := {}
	var L: Node = Game.level
	if L == null: return []
	for sk in get_tree().root.find_children("*", "Skeleton3D", true, false):
		var r: Node = sk.owner if sk.owner else sk.get_parent()
		if r == null or r == get_tree().root or r == Game.main or r == L: r = sk.get_parent()
		out[r.get_instance_id()] = r
	for b in get_tree().get_nodes_in_group("bots"): out[b.get_instance_id()] = b
	var dg: Node = Game.main.get_node_or_null("DodgerDrone") if Game.main else null
	if dg: out[dg.get_instance_id()] = dg
	for ab in L.find_children("*", "AnimatableBody3D", true, false):
		var m: Node = ab
		# a platform's look usually hangs under its parent with it
		if ab.get_parent() is Node3D and ab.get_parent() != L and not str(ab.get_parent().name).begins_with("Spread_"): m = ab.get_parent()
		out[m.get_instance_id()] = m
	return out.values()

func _sun() -> DirectionalLight3D:
	return Game.main.get("sun") if Game.main else null

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt; acc += dt
	if acc < 0.1: return
	var step := acc; acc = 0.0
	var cam := get_viewport().get_camera_3d()
	var sun := _sun()
	if cam == null or sun == null or not sun.shadow_enabled: return
	var maxd := sun.directional_shadow_max_distance
	var co := cam.global_position
	var s_tris := 0; var s_cast := 0
	for r in _movers():
		if not is_instance_valid(r) or not (r is Node3D) or not (r as Node3D).is_visible_in_tree(): continue
		var drawn := 0; var cast := false; var vis_end := 0.0; var cast_end := INF; var twin_end := INF
		var stack: Array = [r]
		var gis: Array = []
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n != r and n is Node3D and not (n as Node3D).visible: continue
			for c in n.get_children(): stack.append(c)
			if n is GeometryInstance3D and not (n is Label3D) and not (n is SpriteBase3D) and not (n is GPUParticles3D) and not (n is CPUParticles3D):
				gis.append(n)
		var center := Vector3.ZERO; var nc := 0; var tris := 0
		for g in gis:
			var gi := g as GeometryInstance3D
			var aabb: AABB = gi.get_aabb() if gi.has_method("get_aabb") else AABB()
			if aabb.size.length() < 0.15: continue
			var d := co.distance_to(gi.global_position)
			var in_range := gi.visibility_range_end <= 0.0 or d < gi.visibility_range_end
			if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				if in_range: cast = true
				twin_end = minf(twin_end, gi.visibility_range_end if gi.visibility_range_end > 0.0 else INF)
				if in_range: tris += _tris(gi)
				continue
			if gi.transparency >= 0.99: continue
			drawn += 1; center += gi.global_position; nc += 1
			vis_end = maxf(vis_end, gi.visibility_range_end if gi.visibility_range_end > 0.0 else INF)
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				if in_range: cast = true; tris += _tris(gi)
				cast_end = minf(cast_end, gi.visibility_range_end if gi.visibility_range_end > 0.0 else INF)
		if drawn == 0: continue
		center /= nc
		var dist := co.distance_to(center)
		var on := cam.is_position_in_frustum(center) and dist < maxd * sun.directional_shadow_fade_start
		var id: int = r.get_instance_id()
		var st: Dictionary = state.get(id, {})
		if st.is_empty():
			st = {"cast": cast, "kind": _kind(r), "name": str(r.get_path()).right(70)}
			state[id] = st
		var k: String = st.kind
		var s: Dictionary = stats.get(k, {})
		if s.is_empty():
			s = {"seen": {}, "pops": 0, "pop_d": [], "noshadow_s": 0.0, "on_s": 0.0, "band": {}, "tris": 0, "ncast": 0}
			stats[k] = s
		if cast and dist < maxd: s.tris += tris; s.ncast += 1; s_tris += tris; s_cast += 1
		if on:
			s.seen[id] = true
			s.on_s += step
			if not cast:
				s.noshadow_s += step
				var b := "160+"
				for bb in BANDS:
					if dist < bb: b = "<%d" % int(bb); break
				s.band[b] = s.band.get(b, 0.0) + step
			if cast != st.cast:
				s.pops += 1; s.pop_d.append(snappedf(dist, 0.1))
				if events.size() < 400: events.append("POP\t%.1f\t%s\t%s\t%.1f\t%s" % [t, k, "on" if cast else "off", dist, st.name])
		st.cast = cast
		if twin_end < vis_end and twin_end < maxd and not ranges.has(id):
			ranges[id] = true
			events.append("RANGE\t%.1f\t%s\tshadow twin ends %.0f, drawn to %s\t%s" % [t, k, twin_end, "inf" if vis_end == INF else "%.0f" % vis_end, st.name])
	cost_n += 1; cost_tris += s_tris; cost_cast += s_cast
	peak_tris = maxi(peak_tris, s_tris); peak_cast = maxi(peak_cast, s_cast)
	if secs > 0.0 and t >= secs: _report(); get_tree().quit()

## triangles of one shadow-casting instance (a MultiMesh counts all its instances)
var _tri_cache := {}
func _tris(gi: GeometryInstance3D) -> int:
	var m: Mesh = null; var mult := 1
	if gi is MeshInstance3D: m = (gi as MeshInstance3D).mesh
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		var mm := (gi as MultiMeshInstance3D).multimesh
		m = mm.mesh; mult = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	if m == null: return 0
	if not _tri_cache.has(m):
		var n := 0
		for si in m.get_surface_count():
			if m is ArrayMesh:
				var il := (m as ArrayMesh).surface_get_array_index_len(si)
				n += (il if il > 0 else (m as ArrayMesh).surface_get_array_len(si)) / 3
			else:
				var arr := m.surface_get_arrays(si)
				n += ((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		_tri_cache[m] = n
	return _tri_cache[m] * mult

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST: _report()

var _done := false
func _report() -> void:
	if _done: return
	_done = true
	var lines: Array = ["kind\tmovers_on_screen\ton_screen_s\tnoshadow_s\tnoshadow_%\tpops\tpop_dist_median\tcasting_mean\tshadow_tris_mean\tnoshadow_by_band"]
	for k in stats:
		var s: Dictionary = stats[k]
		var pd: Array = s.pop_d.duplicate(); pd.sort()
		var med: float = pd[pd.size() / 2] if pd.size() else -1.0
		var bands := ""
		for b in s.band: bands += "%s:%.0fs " % [b, s.band[b]]
		lines.append("%s\t%d\t%.0f\t%.0f\t%.0f\t%d\t%.1f\t%.1f\t%d\t%s" % [k, s.seen.size(), s.on_s, s.noshadow_s, 100.0 * s.noshadow_s / maxf(0.001, s.on_s), s.pops, med,
			float(s.ncast) / maxi(1, cost_n), s.tris / maxi(1, cost_n), bands])
	lines.append("")
	lines.append("COST\tmovers casting (within the sun's shadow distance): mean %.1f peak %d; their shadow triangles: mean %d peak %d" % [float(cost_cast) / maxi(1, cost_n), peak_cast, cost_tris / maxi(1, cost_n), peak_tris])
	lines.append("")
	lines.append_array(events)
	var fo := FileAccess.open(out_file, FileAccess.WRITE)
	if fo: fo.store_string("\n".join(lines)); fo.close()
	for l in lines.slice(0, mini(lines.size(), 14)): print("[dshadow382] ", l)
	print("[dshadow382] %d events -> %s" % [events.size(), ProjectSettings.globalize_path(out_file)])
