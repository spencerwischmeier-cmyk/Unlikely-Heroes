extends Node
## spawn250 probe (dev, `--spawn250-probe`): every bot that appears is checked in the frame it shows up:
##   VIEW     inside the camera's view (16:9, its fov), under 90 m, with a clear line from the lens (not behind a wall)
##   AIR      how high above its landing mark it starts (the drop-in from main.spawn_bot)
##   BEHIND   within 8 m of Vesk and outside the view (arrives with no warning but its ring and sound)
##   CROWD    a citizen within 1.5 m of its landing mark
## and once it has landed (or after 3 s) whether it is still inside a solid (a body overlapping it). One line per spawn
## and a table per story zone when the run ends.
var rows: Array = []
var _cam: Camera3D

func _ready() -> void:
	get_tree().node_added.connect(_added)
	get_tree().root.tree_exiting.connect(_report)

func _added(n: Node) -> void:
	if n.is_in_group("bots"): _check.call_deferred(n)

func _zone() -> String:
	var S = Game.get("story")
	if S == null or not ("index" in S) or S.index < 0 or S.index >= S.zones.size(): return "?"
	return "%d %s" % [S.index, S.zones[S.index].get("id", "?")]

func _camera() -> Camera3D:
	if Game.cam and "camera" in Game.cam: return Game.cam.camera
	return get_viewport().get_camera_3d()

static func in_view(cam: Camera3D, p: Vector3, aspect := 16.0 / 9.0) -> bool:
	var q := cam.global_transform.affine_inverse() * p
	if q.z > -0.3: return false
	var tv := tan(deg_to_rad(cam.fov) * 0.5)
	return absf(q.y / -q.z) < tv * 1.02 and absf(q.x / -q.z) < tv * aspect * 1.02

func _clear(cam: Camera3D, p: Vector3, skip: Array) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1, skip)
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _ground_below(p: Vector3, skip: Array) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 40, 0), 1, skip)
	var h := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if not h.is_empty() else p.y - 99.0

func _check(b: Node) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree(): return
	var cam := _camera()
	var pl: Node3D = Game.player
	if cam == null or pl == null: return
	var p: Vector3 = (b as Node3D).global_position
	var skip: Array = [b.get_rid()] if b is CollisionObject3D else []
	if pl is CollisionObject3D: skip.append(pl.get_rid())
	var gy := _ground_below(p, skip)
	var mark := Vector3(p.x, gy, p.z)
	var air := p.y - gy
	var d := cam.global_position.distance_to(p)
	# seen: the bot's body, or any point of its fall line from where it starts to its mark
	var vis := false
	for k in 5:
		var s := p.lerp(mark + Vector3(0, 0.6, 0), k / 4.0)
		if in_view(cam, s) and cam.global_position.distance_to(s) < 90.0 and _clear(cam, s, skip): vis = true; break
	var start_vis := in_view(cam, p) and d < 90.0 and _clear(cam, p, skip)
	var dv := Vector2(mark.x - pl.global_position.x, mark.z - pl.global_position.z).length()
	var behind := dv < 8.0 and not vis
	var crowd := false
	var C: Node = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if C and C.get("people") != null:
		for pp in C.people:
			if pp.node and is_instance_valid(pp.node) and (pp.node as Node3D).visible and Vector2(pp.node.global_position.x - mark.x, pp.node.global_position.z - mark.z).length() < 1.5: crowd = true; break
	var kind := String(b.get_script().resource_path.get_file().get_basename()) if b.get_script() else b.get_class()
	var r := { t = snappedf(Time.get_ticks_msec() / 1000.0, 0.1), zone = _zone(), kind = kind, at = mark.snapped(Vector3.ONE * 0.1), air = snappedf(air, 0.1),
		dist = snappedf(d, 0.1), vis = vis, start_vis = start_vis, behind = behind, crowd = crowd, stuck = false, entry = str(b.get_meta("spawn250_entry", "drop")) }
	rows.append(r)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	if is_instance_valid(b) and b is CollisionObject3D and b.is_inside_tree():
		var sh := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new(); sp.radius = 0.35; sh.shape = sp
		sh.transform = Transform3D(Basis(), (b as Node3D).global_position + Vector3(0, 0.6, 0)); sh.collision_mask = 1; sh.exclude = skip
		r.stuck = not get_viewport().get_world_3d().direct_space_state.intersect_shape(sh, 1).is_empty()
	print("[spawn250] t=%.1f zone %s %s at %s air %.1f dist %.0f view %s start_in_view %s behind %s crowd %s inside %s entry %s" % [r.t, r.zone, r.kind, r.at, r.air, r.dist, r.vis, r.start_vis, r.behind, r.crowd, r.stuck, r.entry])

func _report() -> void:
	var by := {}
	for r in rows:
		var z: String = r.zone
		if not by.has(z): by[z] = [0, 0, 0, 0, 0, 0]
		var e: Array = by[z]
		e[0] += 1
		if r.start_vis and r.entry == "drop": e[1] += 1     # pops: the bot itself appears inside the view
		if r.vis: e[2] += 1
		if r.behind: e[3] += 1
		if r.crowd: e[4] += 1
		if r.stuck: e[5] += 1
	print("[spawn250] zone | spawns | appear in view | fall seen | behind, close | on citizens | inside solid")
	for z in by: print("[spawn250] %s | %s" % [z, " | ".join(by[z].map(func(x): return str(x)))])
