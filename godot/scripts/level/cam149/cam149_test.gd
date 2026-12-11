extends Node
## cam149 checks (`--cam149-test`, with --no-title --no-cutscenes --no-capture --no-bots --save=<name>): puts the lens 0.3 m off the
## faces of every collider-less lattice piece the director recorded (a sample of 12) and checks the piece goes off the render layers
## at once, stays off while the lens is there and comes back (layers restored) about 0.6 s after the lens leaves.
var _fails := 0
func _check(n: String, ok: bool) -> void:
	print("[cam149-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam149-shots="): _shots(a.substr(15)); return
	if OS.get_cmdline_user_args().has("--cam149-audit"): _audit(); return
	while Game.level == null or Game.player == null or Game.cam == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 400:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var d: Node = Game.level.get_node_or_null("Cam149")
	if d == null: print("[cam149-test] director off"); get_tree().quit(); return
	print("[cam149-test] pieces ", d.pieces.size())
	_check("pieces were recorded (docks lattice cranes, trusses)", d.pieces.size() > 3)
	var seen_crane := false
	var n := 0
	for e in d.pieces:
		if not is_instance_valid(e.m): continue   # a piece freed after recording (rebuilt by a later pass)
		var m: MeshInstance3D = e.m
		if String(m.get_path()).contains("DockCrane"): seen_crane = true
	_check("the slewing dock crane (Old Maggie's lattice) is one of them", seen_crane)
	var tcam := Camera3D.new(); add_child(tcam); tcam.current = true        # (the lens looks at the face: the view rays are what take a frame-filling piece away)
	var step := maxi(1, d.pieces.size() / 12)
	var i := 0
	var order: Array = []
	for e in d.pieces: if is_instance_valid(e.m) and String((e.m as Node).get_path()).contains("DockCrane"): order.append(e)
	while i < d.pieces.size(): order.append(d.pieces[i]); i += step
	i = 0
	while i < order.size() and n < 13:
		var e: Dictionary = order[i]; i += 1
		if not is_instance_valid(e.m): continue
		var m: MeshInstance3D = e.m
		if m.mesh == null: continue
		var f: PackedVector3Array = m.mesh.get_faces()
		if f.size() < 3: continue
		var k := (f.size() / 3 / 2) * 3
		var lens := Vector3.ZERO
		for fr in 3:          # (a swaying piece: the lens is re-placed on its faces each frame)
			var a := m.global_transform * f[k]; var b := m.global_transform * f[k + 1]; var c := m.global_transform * f[k + 2]
			var nrm := (b - a).cross(c - a).normalized()
			lens = (a + b + c) / 3.0 + nrm * 0.3
			d.lens_override = lens
			tcam.global_position = lens
			tcam.look_at((a + b + c) / 3.0, Vector3.UP if absf(nrm.y) < 0.95 else Vector3.RIGHT)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var hidden := m.layers == 0
		d.lens_override = lens + Vector3(0, 60, 0)
		tcam.global_position = lens + Vector3(0, 60, 0)   # move the real camera too: cam160 reads the camera, not the override
		for j in 12:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var still := m.layers == 0
		for j in 60:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var back := m.layers != 0
		n += 1
		print("[cam149-test] piece ", m.get_path(), " hidden ", hidden, " held_when_away ", still, " back ", back)
		_check("%s: hidden at once, back after the lens leaves" % m.name, hidden and back)
	d.lens_override = Vector3.INF
	tcam.queue_free()
	print("[cam149-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails else 0)

## `--cam149-audit` (with --enemy-test=boss): lists the solid bodies in the boss arena that cam146 has NOT recorded as blocks
func _audit() -> void:
	while Game.level == null or Game.player == null or Game.cam == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 900:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var d: Node = Game.level.get_node_or_null("Cam146")
	var regs: Array = d._regions()
	var n := 0; var miss := 0
	for b in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		if not (b is StaticBody3D or b is AnimatableBody3D): continue
		var co := b as CollisionObject3D
		if co.collision_layer & 1 == 0: continue
		var p := co.global_position
		var inr := false
		for r in regs: if (r as Rect2).has_point(Vector2(p.x, p.z)): inr = true
		if not inr or p.z > -70.0: continue
		n += 1
		if d.blocks.has(co.get_rid()): continue
		d._tried.erase(co.get_rid())
		if d._try_one(co, []): print("[cam149-audit] late block ok ", co.get_path(), " ", co.get_groups().size()); continue
		var sz := Vector3.ZERO
		for c in co.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: sz = ((c as CollisionShape3D).shape as BoxShape3D).size
		if sz.y < 0.5 or sz.y > 14.0: continue
		miss += 1
		var gs := []
		for g in co.get_groups(): if not String(g).begins_with("_"): gs.append(String(g))
		print("[cam149-audit] MISSED ", co.get_path(), " ", p.snapped(Vector3(.1, .1, .1)), " box ", sz.snapped(Vector3(.1, .1, .1)), " groups ", gs, " parent ", co.get_parent().get_class(), " kids ", co.get_parent().get_child_count())
	print("[cam149-audit] ", n, " solid bodies in the arena, ", miss, " not blocks (of 0.5-14 m)")
	get_tree().quit()

## `--cam149-shots=<prefix>` (xvfb, gl_compatibility): a free camera 0.5 m off a diagonal of Old Maggie's lattice (the dock crane over Pier A), looking
## along the Pier, saved as <prefix>_on.png (director on) or <prefix>_off.png (`--no-cam149`)
func _shots(prefix: String) -> void:
	while Game.level == null or Game.player == null or Game.cam == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 300:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var d: Node = Game.level.get_node_or_null("Cam149")
	var crane: MeshInstance3D = Game.level.get_node_or_null("DocksLook/DockCrane")
	if crane == null: print("[cam149-shots] no crane"); get_tree().quit(); return
	var f: PackedVector3Array = crane.mesh.get_faces()
	var best := Vector3.INF
	var bn := Vector3.UP
	# a face of the lattice below the machinery house and close to the middle of the crane's footprint
	var ctr: Vector3 = (crane.global_transform * crane.get_aabb()).get_center()
	for k in range(0, f.size() - 2, 3):
		var a := crane.global_transform * f[k]; var b := crane.global_transform * f[k + 1]; var c := crane.global_transform * f[k + 2]
		var m := (a + b + c) / 3.0
		var n := (b - a).cross(c - a).normalized()
		if absf(n.y) > 0.5 or m.y < ctr.y - 3.0 or m.y > ctr.y + 1.0: continue
		if m.distance_to(ctr) < best.distance_to(ctr) or best == Vector3.INF: best = m; bn = n
	var lens := best + bn * 0.5
	Game.player.global_position = Vector3(lens.x, 0.0, lens.z + 6.0)
	var cam := Camera3D.new(); get_parent().add_child(cam)
	cam.fov = 70.0; cam.current = true
	cam.global_position = lens
	cam.look_at(lens - bn * 2.0, Vector3.UP)
	if d != null: d.lens_override = lens
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	var nm := "%s_%s.png" % [prefix, "on" if d != null else "off"]
	get_viewport().get_texture().get_image().save_png(nm)
	print("[cam149-shots] saved ", nm, " lens ", lens, " hidden ", (d.hid.size() if d != null else 0))
	get_tree().quit()
