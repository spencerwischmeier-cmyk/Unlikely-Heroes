extends Node
## pos390 position logger (test tool): where each enemy stands or hovers while it fights.
## `--pos390-log[=file]` (default user://pos390.tsv) with a real fight, e.g.
##   --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-weak
## Every SAMPLE s, for every live bot that has landed (not dead, within 30 m of Vesk), it counts:
##   BUNCH   a ground bot within 1.0 m of another (centres), a hornet within 1.6 m of another hornet
##   FILE    3+ ground bots within 12 m of Vesk all on one bearing from him (within 12 deg): a queue
##   INSIDE  its middle inside a level collider (layer 1); HALF: a 0.3 m ball at its middle touches one
##   MAPIN   (hornets) its middle in fly339's map of visible scenery with no collider
##   LEAF    its middle inside a tree crown / bush / hedge (foliage meshes' boxes, shrunk 20 %)
##   UNDER   (hornets) a level collider less than 2.5 m over it while Vesk has open sky over him
##   HIDDEN  no clear line (layer 1) from Vesk's chest to it, 3 s and more in a row, within 20 m
##   PERCH   (ground bots) on a floor 1.5 m+ above or below Vesk's for 4 s and more in a row, within 25 m, and he has
##           not been near (an off-route spot he can't reach or hit; falloff345 rules count it out of the fight)
##   SIDE    3+ bots fighting and all of them inside a 70 deg arc round Vesk; PAIR: two hornets within 25 deg of
##           each other round him
## and at each hornet shot (its aim line coming on): THRU = the line from it to Vesk's chest runs through foliage or
## the fly339 map (scenery it shouldn't see through); BLOCK = a layer-1 collider is in the way.
## Writes the per-kind totals (as % of samples) and a SUMMARY line.
const SAMPLE := 0.2
var out_file := "user://pos390.tsv"
var t := 0.0
var acc := 0.0
var bots := {}             # id -> {n, kind, hid, perch}
var cnt := {}              # kind -> {metric: n}
var frames := { "file": 0, "side": 0, "pair": 0, "fights": 0, "fights3": 0 }
var shots := { "n": 0, "thru": 0, "block": 0 }
var leaves: Array = []     # AABB
var _done := false
var shots_dir := ""         # `--pos390-shots=<dir>` (xvfb): up to 4 stills, 6 s apart, while 2+ hornets are in the picture
var shot_n := 0
var shot_t := -99.0
const KINDS_GROUND := ["roller", "plated", "crew_roller", "chief"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pos390-log="): out_file = a.substr(13)
		if a.begins_with("--pos390-shots="): shots_dir = a.substr(15); DirAccess.make_dir_recursive_absolute(shots_dir)
	get_tree().node_added.connect(_added)
	Game.zone_cleared.connect(func(_id): report())
	get_tree().create_timer(12.0).timeout.connect(_find_leaves)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST: report()

func _added(n: Node) -> void:
	if not (n is Node3D) or n.get_script() == null: return
	var sp := String(n.get_script().resource_path)
	if not sp.contains("/enemy_") or sp.ends_with("enemy_crew.gd") or sp.ends_with("enemy.gd"): return
	var kind := sp.get_file().get_basename().trim_prefix("enemy_")
	bots[n.get_instance_id()] = { "n": n, "kind": kind, "hid": 0.0, "perch": 0.0, "aim": false, "t0": t }

func _find_leaves() -> void:
	var words := ["leaf", "clump", "crown", "tree", "bush", "hedge", "shrub", "foliage", "canopy_tree", "palm"]
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var vi := n as VisualInstance3D
		if vi == null or not vi.is_visible_in_tree(): continue
		var nm := String(n.name).to_lower()
		var mesh_nm := ""
		if n is MeshInstance3D and (n as MeshInstance3D).mesh: mesh_nm = (n as MeshInstance3D).mesh.resource_name.to_lower() + (n as MeshInstance3D).mesh.resource_path.to_lower()
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh: mesh_nm = (n as MultiMeshInstance3D).multimesh.mesh.resource_name.to_lower()
		var hit := false
		for w in words:
			if nm.contains(w) or mesh_nm.contains(w): hit = true; break
		if not hit or n is MultiMeshInstance3D: continue     # (multimesh grass/tufts are floor cover; headless reads their xforms as identity)
		var ab: AABB = vi.global_transform * vi.get_aabb()
		if ab.size.y < 0.8 or ab.size.length() > 30.0: continue
		leaves.append(ab.grow(-0.2 * minf(ab.size.x, minf(ab.size.y, ab.size.z))))

func _in_leaf(p: Vector3) -> bool:
	for ab: AABB in leaves:
		if ab.has_point(p): return true
	return false

func _seg_leaf(a: Vector3, b: Vector3) -> bool:
	for ab: AABB in leaves:
		var h = ab.intersects_segment(a.lerp(b, 0.1), a.lerp(b, 0.9))
		if h != null: return true
	return false

func _c(k: String, m: String) -> void:
	if not cnt.has(k): cnt[k] = {}
	cnt[k][m] = int(cnt[k].get(m, 0)) + 1

func _physics_process(dt: float) -> void:
	t += dt
	var p: Node3D = Game.player
	if p == null: return
	for id in bots.keys():
		var r: Dictionary = bots[id]
		if not is_instance_valid(r.n) or r.n.get("dead") == true: bots.erase(id); continue
		if r.kind == "hornet": _hornet_shot(r)
	acc += dt
	if acc < SAMPLE: return
	acc = 0.0
	var space := p.get_world_3d().direct_space_state
	var chest := p.global_position + Vector3(0, 1.0, 0)
	var live: Array = []
	for id in bots:
		var r: Dictionary = bots[id]
		var n: Node3D = r.n
		if not n.is_inside_tree() or t - float(r.t0) < 2.0: continue
		if n is CharacterBody3D and r.kind != "hornet" and not (n as CharacterBody3D).is_on_floor(): continue
		if n.get("cable") != null: continue
		if n.global_position.distance_to(p.global_position) > 30.0: continue
		live.append(r)
	if live.is_empty(): return
	frames.fights += 1
	var pf := _floor_y(space, p.global_position)
	var sky := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + Vector3(0, 12, 0), 1)).is_empty()
	var bear: Array = []
	var ground_near: Array = []
	for r in live:
		var n: Node3D = r.n
		var k: String = r.kind
		var c: Vector3 = n.center() if n.has_method("center") else n.global_position
		_c(k, "samples")
		var fly: bool = k == "hornet"
		for o in live:
			if o == r or (o.kind == "hornet") != fly: continue
			if (o.n as Node3D).global_position.distance_to(n.global_position) < (1.6 if fly else 1.0): _c(k, "bunch"); break
		var ex: Array = [n.get_rid()] if n is CollisionObject3D else []
		ex.append(p.get_rid())
		var q := PhysicsPointQueryParameters3D.new(); q.position = c; q.collision_mask = 1; q.exclude = ex
		var inside := false
		for h in space.intersect_point(q, 4):
			if h.collider is StaticBody3D or h.collider is AnimatableBody3D: inside = true; break
		if inside: _c(k, "inside")
		else:
			var sq := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.3
			sq.shape = sh; sq.transform = Transform3D(Basis(), c); sq.collision_mask = 1; sq.exclude = ex
			for h in space.intersect_shape(sq, 4):
				if h.collider is StaticBody3D or h.collider is AnimatableBody3D: _c(k, "half"); break
		if fly:
			var F = preload("res://scripts/level/fly339/fly339.gd").me
			if F and F.get("_sorted") and F.has(F._key(c)): _c(k, "mapin")
			if sky and not space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3(0, 2.5, 0), 1, ex)).is_empty(): _c(k, "under")
		if _in_leaf(c): _c(k, "leaf")
		var los := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, c, 1, ex)).is_empty()
		if not los and n.global_position.distance_to(p.global_position) < 20.0: r.hid += SAMPLE
		else: r.hid = 0.0
		if r.hid >= 3.0:
			_c(k, "hidden")
			if r.hid < 3.0 + SAMPLE * 0.5:
				var hb := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, c, 1, ex))
				var who: String = str((hb.collider as Node).get_path()) if not hb.is_empty() and hb.collider else "?"
				var st = n.get("state")
				print("[pos390] HIDDEN %s at %s vesk %s d %.1f state %s committed %s blocker %s at %s" % [k, n.global_position.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1),
					n.global_position.distance_to(p.global_position), st, n.get("committed"), who, (hb.position as Vector3).snapped(Vector3.ONE * 0.1) if not hb.is_empty() else Vector3.ZERO])
		if not fly:
			var dy := absf(n.global_position.y - pf)
			if dy > 1.5 and n.global_position.distance_to(p.global_position) < 25.0: r.perch += SAMPLE
			else: r.perch = 0.0
			if r.perch >= 4.0: _c(k, "perch")
			var d := Vector2(n.global_position.x - p.global_position.x, n.global_position.z - p.global_position.z)
			if d.length() < 12.0: ground_near.append(d)
		var dv := Vector2(n.global_position.x - p.global_position.x, n.global_position.z - p.global_position.z)
		bear.append([dv.angle(), fly])
	if shots_dir != "" and shot_n < 4 and t - shot_t > 6.0:
		var cam := get_viewport().get_camera_3d()
		var inview := 0
		for r in live:
			if r.kind == "hornet" and cam and cam.is_position_in_frustum((r.n as Node3D).global_position): inview += 1
		if inview >= 2:
			shot_t = t; shot_n += 1; _shot(shot_n)
	# queue: 3+ ground bots near Vesk all on one bearing
	if ground_near.size() >= 3:
		var a0: float = ground_near[0].angle()
		var same := true
		for d: Vector2 in ground_near:
			if absf(angle_difference(a0, d.angle())) > deg_to_rad(12.0): same = false; break
		if same: frames.file += 1
	# one side: all in a 70 deg arc
	if bear.size() >= 3:
		frames.fights3 += 1
		var angs: Array = bear.map(func(b): return b[0])
		angs.sort()
		var gap := 0.0
		for i in angs.size():
			var nx: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
			gap = maxf(gap, nx - float(angs[i]))
		if TAU - gap < deg_to_rad(70.0): frames.side += 1
	var hs: Array = bear.filter(func(b): return b[1])
	for i in hs.size():
		for j in range(i + 1, hs.size()):
			if absf(angle_difference(hs[i][0], hs[j][0])) < deg_to_rad(25.0): frames.pair += 1

func _shot(i: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img: img.save_png("%s/hornets_%d.png" % [shots_dir, i])

func _hornet_shot(r: Dictionary) -> void:
	var n: Node3D = r.n
	var al = n.get("aim_line")
	var on: bool = al != null and is_instance_valid(al) and (al as Node3D).visible
	if on and not r.aim:
		shots.n += 1
		var p: Node3D = Game.player
		var a: Vector3 = n.global_position
		var b := p.global_position + Vector3(0, 0.9, 0)
		var F = preload("res://scripts/level/fly339/fly339.gd").me
		var thru := _seg_leaf(a, b)
		if not thru and F and F.get("_sorted"):
			var l := a.distance_to(b)
			var run := 0
			var x := 1.5
			while x < l - 1.5:
				if F.has(F._key(a.lerp(b, x / l))):
					run += 1
					if run >= 2: thru = true; break
				else: run = 0
				x += 0.375
		if thru: shots.thru += 1
		var ex: Array = [p.get_rid()]
		if n is CollisionObject3D: ex.append(n.get_rid())
		if not n.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, ex)).is_empty(): shots.block += 1
	r.aim = on

func _floor_y(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -6, 0), 1, [Game.player.get_rid()]))
	return (h.position as Vector3).y if not h.is_empty() else p.y

func report() -> void:
	if _done: return
	_done = true
	var ms := ["samples", "bunch", "inside", "half", "mapin", "leaf", "under", "hidden", "perch"]
	var lines: Array = ["kind\t" + "\t".join(ms)]
	var tot := {}
	for k in cnt:
		var row: Array = [k]
		for m in ms:
			var v := int(cnt[k].get(m, 0))
			tot[m] = int(tot.get(m, 0)) + v
			row.append(str(v) if m == "samples" else "%d (%.1f%%)" % [v, 100.0 * v / maxf(1.0, cnt[k].samples)])
		lines.append("\t".join(row))
	var s := float(maxi(1, int(tot.get("samples", 0))))
	var summ := "SUMMARY samples %d bunch %.1f inside %.1f half %.1f mapin %.1f leaf %.1f under %.1f hidden %.1f perch %.1f (%% of samples) file %.1f side %.1f (%% of 3+ frames) hornet_pairs %d shots %d thru %d block %d leaves %d" % [
		int(s), 100 * tot.get("bunch", 0) / s, 100 * tot.get("inside", 0) / s, 100 * tot.get("half", 0) / s, 100 * tot.get("mapin", 0) / s,
		100 * tot.get("leaf", 0) / s, 100 * tot.get("under", 0) / s, 100 * tot.get("hidden", 0) / s, 100 * tot.get("perch", 0) / s,
		100.0 * frames.file / maxf(1.0, frames.fights), 100.0 * frames.side / maxf(1.0, frames.fights3), frames.pair, shots.n, shots.thru, shots.block, leaves.size()]
	var P := preload("res://scripts/level/pos390/pos390.gd")
	summ += " spread_steps %d" % [P.stats.spread]
	lines.append(summ)
	var fo := FileAccess.open(out_file, FileAccess.WRITE)
	if fo: fo.store_string("\n".join(lines)); fo.close()
	print("[pos390] ", summ)
