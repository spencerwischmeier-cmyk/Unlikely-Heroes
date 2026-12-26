extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## fix185: visual pass 2 regressions (`--no-fix185` = off; the wayfinding.gd beacon fade is switched by the same flag).
##  A) Pier A "dark wall" (still 55): not geometry. The enlarged Gullwing/Nimbus fronts stand at z 42.9..49.2 (kit z -3.3..1.54
##     x scale 1.3), the walkway is z 26..34, so nothing covers it; nothing solid crosses the walkway at head height either
##     (sweep in --fix185-bldg). No code change for A.
##  B) beacon shaft: see systems/wayfinding.gd (alpha falls to 10% within 12 m of the camera, full again past 45 m).
##  C) GATE CLOSED (Freight Approach, chaos broken_sign): the board hung at 3.1 m on nothing, edge-on over the rail; now it
##     stands on two short hazard-striped posts, bottom clear of the rail, with brighter lettering.
##  E) freight gangway gantries (plaza end z 5, yard end z -43.5): sign_mounts posts are made on physics frame 2, but on a fast PC the
##     5 process frames poles184 waits are only ~2 physics ticks, so the tall posts were hidden too early to exist: sweep again for a few
##     seconds. The duplicate navy zz_signs SignBoard that sits in the kit panel's plane (z-fights it) is hidden so the lettering shows.
## Dev probes: --fix185-probe=x,y,z,r (meshes around a point), --fix185-bldg (big pier-A meshes),
## --fix185-walk (sweeps a capsule along the Pier A walkway and prints what it hits).
var L: Node3D
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--fix185-bldg": _bldg.call_deferred()
		if a == "--fix185-gantry": _gantry_dump.call_deferred()
func _bldg() -> void:
	while Engine.get_process_frames() < 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var bb := m.global_transform * m.get_aabb()
		if bb.size.y > 3.0 and bb.size.x < 60 and bb.position.x > 50 and bb.end.x < 100 and bb.position.z > 8 and bb.end.z < 60:
			print("[fix185-bldg] ", m.get_path(), " pos ", bb.position.snapped(Vector3(.1,.1,.1)), " size ", bb.size.snapped(Vector3(.1,.1,.1)))
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var bb := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bb.size.y > 6.0 and bb.size.x < 0.4 and bb.position.x > 55 and bb.end.x < 100 and bb.position.z > 20 and bb.end.z < 40:
			var n: Node = mi
			var chain := ""
			for i in 5:
				if n == null: break
				chain += str(n.name) + "(" + (str(n.get_script().resource_path) if n.get_script() else n.get_class()) + ") < "
				n = n.get_parent()
			print("[fix185-bldg] POLE ", chain, " kids of grand: ", mi.get_parent().get_parent().get_children().map(func(c): return str(c.name) + ":" + c.get_class()))
	var space := get_viewport().world_3d.direct_space_state
	for z in [24.0, 26.0, 28.0, 30.0, 32.0, 34.0, 36.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(56, 1.0, z), Vector3(92, 1.0, z))
		var h := space.intersect_ray(q)
		print("[fix185-bldg] ray z ", z, " hit ", h.get("position", "none"), " ", (h.get("collider") as Node).get_path() if h.has("collider") else "")
	var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.8
	var blocked := 0; var tested := 0
	for z in [27.5, 29.0, 30.0, 31.0, 32.5]:
		var x := 58.5
		while x <= 82.0:
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform = Transform3D(Basis(), Vector3(x, 1.1, z)); q.collision_mask = 1
			var hits := space.intersect_shape(q, 4)
			tested += 1
			if not hits.is_empty():
				blocked += 1
				print("[fix185-walk] blocked at ", x, ",", z, " by ", hits.map(func(h): return str((h.collider as Node).get_path())))
			x += 0.5
	print("[fix185-walk] capsule sweep: ", tested, " spots, ", blocked, " blocked")
	get_tree().quit()


const BRIDGES := [AABB(Vector3(-57, -1, 27), Vector3(37, 6, 12)), AABB(Vector3(-12, -1, 0), Vector3(12, 8, 10)), AABB(Vector3(-12, -1, -48), Vector3(12, 8, 10))]
const GANTRY_Z := [5.0, -43.5]
var _post_mat: StandardMaterial3D
var _post_mesh: BoxMesh

func _enter_tree() -> void:
	_run.call_deferred()

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not is_inside_tree(): return   # quit221
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 30:
		if not is_inside_tree(): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not is_inside_tree() or not is_instance_valid(Game.level): return
	_gate_closed()
	if preload("res://scripts/level/load501/load501.gd").ON:     # (its searches in frames of their own)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self) or not is_instance_valid(Game.level): return
	# the sign_mounts posts appear on physics frame 2+: keep sweeping for ~8 s
	var t := 0.0
	while t < 8.0:
		if not is_inside_tree() or Game.level == null or not is_instance_valid(Game.level): return   # quit to title mid-sweep
		_sweep_posts()
		_gantry_boards()
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
		t += 0.5

const B299 := preload("res://scripts/level/boot299/boot299.gd")   # boot299: kept node lists instead of a whole-level search every 0.5 s (--no-boot299)
func _sweep_posts() -> void:
	for node in (B299.kept(Game.level, "mount") if B299.ON else Game.level.find_children("Mount", "Node3D", true, false)):
		var h := F1167.here(node) as Node3D
		if h == null: continue
		if h.has_meta("poles184") or h.has_meta("fix185") or not h.visible: continue
		var hit := false
		for r in preload("res://scripts/level/g967/g967.gd").bridges(BRIDGES): if (r as AABB).has_point(h.get_parent().global_position): hit = true
		if not hit: continue
		var tall := 0.0
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()).size.y)
		if tall > 2.4: h.visible = false; h.set_meta("fix185", true)

func _gantry_boards() -> void:
	for l in (B299.kept(Game.level, "label") if B299.ON else Game.level.find_children("*", "Label3D", true, false)):
		var lb := F1167.here(l) as Label3D
		if lb == null: continue
		if lb.has_meta("fix185") or lb.get_parent() is Label3D: continue
		var p := lb.global_position
		if absf(p.x + 6.0) > 5.0 or p.y < 5.0 or p.y > 6.5: continue
		var ok := false
		for z in GANTRY_Z: if absf(p.z - z) < 1.6: ok = true
		if not ok: continue
		lb.set_meta("fix185", true)
		var sb := lb.get_node_or_null("SignBoard")
		if sb: (sb as Node3D).visible = false

func _gate_closed() -> void:
	for l in (B299.kept(Game.level, "label") if B299.ON and preload("res://scripts/level/load501/load501.gd").ON else Game.level.find_children("*", "Label3D", true, false)):
		var lb := F1167.here(l) as Label3D
		if lb == null: continue
		if lb.text != "GATE CLOSED" or lb.get_parent() is Label3D: continue
		var n := lb.get_parent() as Node3D
		if n == null or n.has_meta("fix185") or n.get_parent() == null: continue
		n.set_meta("fix185", true)
		n.position.y = 1.95; n.rotation = Vector3(0, PI / 2, 0)
		if _post_mesh == null:
			_post_mesh = BoxMesh.new(); _post_mesh.size = Vector3(0.22, 1.0, 0.22)
			_post_mat = StandardMaterial3D.new(); _post_mat.albedo_color = Color(0.86, 0.66, 0.12); _post_mat.roughness = 0.7
		for sx in [-3.2, 3.2]:
			var m := MeshInstance3D.new(); m.mesh = _post_mesh; m.material_override = _post_mat
			m.scale = Vector3(1, 1.45, 1)
			m.position = Vector3(sx, -1.95 + 0.725, 0)   # n-local: from the deck up to the board's underside (1.45 m)
			preload("res://scripts/level/g1151/g1151.gd").post(m)   # g1151: a steel post (PC)
			n.add_child(m)
	# brighter lettering: the flicker restores s.col, so lift that
	for c in Game.level.get_children():
		var sg = c.get("signs")
		if sg is Array:
			for s in sg:
				if s is Dictionary and s.get("label") is Label3D and (s.label as Label3D).text == "GATE CLOSED":
					s.col = Color(1.0, 0.45, 0.35); (s.label as Label3D).modulate = s.col
func _gantry_dump() -> void:
	while Engine.get_process_frames() < 260:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for l in get_tree().root.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		if not (lb.text.begins_with("CHECKPOINT 7") or lb.text.begins_with("GRUDD INDUSTRIES  CRANE") or lb.text.begins_with("DOCK PLAZA") and lb.global_position.x < -3 and lb.global_position.x > -9):
			continue
		print("[fix185-g] LABEL ", lb.text.replace("\n", "|"), " at ", lb.global_position.snapped(Vector3(.01,.01,.01)), " facing ", (lb.global_basis.z).snapped(Vector3(.1,.1,.1)), " parent ", lb.get_parent().name, " kids ", lb.get_children().map(func(c): return str(c.name)), " vis ", lb.is_visible_in_tree())
		for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			var bb := m.global_transform * m.get_aabb()
			if bb.size.length() > 30: continue
			if bb.grow(0.3).has_point(lb.global_position):
				print("[fix185-g]   near ", m.get_path(), " bb ", bb.position.snapped(Vector3(.01,.01,.01)), bb.size.snapped(Vector3(.01,.01,.01)), " vis ", m.is_visible_in_tree())
		for mm in get_tree().root.find_children("Route_freight*", "MultiMeshInstance3D", true, false):
			print("[fix185-g]   mm ", mm.name, " ", (mm as MultiMeshInstance3D).multimesh.mesh.get_aabb())
	get_tree().quit()
