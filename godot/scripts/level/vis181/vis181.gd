extends Node
## vis181: visual pass 1 fixes. Each fix is a small function below; `--no-vis181` skips all of them (see
## areas/zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz_vis181.gd). Dev tool: `--vis181-dump=x0,y0,z0,x1,y1,z1` prints every
## visible mesh whose box touches that box (path, mesh class, size, material) and quits.

const Mats := preload("res://scripts/mats.gd")
## where the thin black sign posts on the two bridges are (Lantern Bridge, plaza end of the Freight Gangway)
const BRIDGES := [AABB(Vector3(-57, -1, 27), Vector3(37, 6, 12)), AABB(Vector3(14, -1, 27), Vector3(48, 6, 14))]
## sign_bent (a bent street sign with a blank panel, chaos clutter) in the plaza and at the gardens entry
const BENT := [AABB(Vector3(6, -1, 12), Vector3(18, 4, 16)), AABB(Vector3(-70, 7, -12), Vector3(14, 4, 12))]
var _wood: StandardMaterial3D

func _ready() -> void:
	var dev := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vis181-dump=") or a.begins_with("--vis181-labels=") or a.begins_with("--vis181-bisect="): dev = true
		if a.begins_with("--vis181-dump="): _dump(a.substr(14)); return
		if a.begins_with("--vis181-labels="): _labels.call_deferred(a.substr(16))
		if a.begins_with("--vis181-shots="): _shots.call_deferred(a.substr(15))
		if a.begins_with("--vis181-bisect="): _bisect.call_deferred(a.substr(16))
		if a.begins_with("--vis181-hide="): _hide.call_deferred(a.substr(14))
	if not dev and not OS.get_cmdline_user_args().has("--vis181-nofix"): _run_fixes.call_deferred()

## the fixes run a few frames after the build: before the static batcher watches and merges the pieces
func _run_fixes() -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	var n := _thick_posts()
	n += _tall_mounts()
	var b := _bent_signs()
	_signs()
	if OS.get_cmdline_user_args().has("--vis181-log"): print("[vis181] posts ", n, " bent signs ", b)

## Spencer: the thin black lines coming down from the signs on the two bridges. They are sign legs (hint boards, the work-site
## notice boards): two 0.1 m dark poles. Made sturdy 0.25 m wood posts so no hairline hangs under a board.
func _thick_posts() -> int:
	var n := 0
	for node in Game.level.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.has_meta("vis181_post"): continue
		var sz: Vector3 = mi.mesh.get_aabb().size * mi.global_basis.get_scale()
		if not (sz.x < 0.14 and sz.z < 0.14 and sz.y > 1.8 and sz.y < 3.2): continue
		var gp := mi.global_position
		var hit := false
		for r in BRIDGES: if (r as AABB).has_point(gp): hit = true
		if not hit: continue
		var m: Material = mi.material_override if mi.material_override else mi.get_active_material(0)
		if not (m is StandardMaterial3D) or (m as StandardMaterial3D).albedo_texture != null and (m as StandardMaterial3D).albedo_color.get_luminance() > 0.3: continue
		if (m as StandardMaterial3D).albedo_color.get_luminance() > 0.3: continue
		if _wood == null: _wood = Mats.wood(Color(0.46, 0.33, 0.2))
		mi.scale = Vector3(2.4, 1.0, 2.4) * mi.scale
		mi.material_override = _wood; mi.set_meta("vis181_post", true); n += 1
	return n

## sign_mounts.gd runs two thin black posts from a high header sign (the Market Terrace gate, the plaza gantry) down to the floor when
## it finds nothing overhead to hang it from: on the two bridges those are the long hairlines Spencer saw. The signs are fixed to
## their gates anyway, so the tall mounts there are hidden (short mounts, behind low boards, stay).
func _tall_mounts() -> int:
	var n := 0
	for node in Game.level.find_children("Mount", "Node3D", true, false):
		var h := node as Node3D
		if h.has_meta("vis181_post") or not h.visible: continue
		var hit := false
		for r in BRIDGES: if (r as AABB).has_point(h.get_parent().global_position): hit = true
		if not hit: continue
		var tall := 0.0
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()).size.y)
		if tall > 2.4: h.visible = false; h.set_meta("vis181_post", true); n += 1
	return n

## blank-panelled bent street signs (a white frame round a plain blue board) in the plaza and at the gardens entry: switched off
func _bent_signs() -> int:
	var n := 0
	for node in Game.level.find_children("Chaos_sign_bent*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm == null: continue
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var w: Vector3 = (node as Node3D).global_transform * t.origin
			for r in BENT:
				if (r as AABB).has_point(w):
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), t.origin)); n += 1
	return n

## banner and gate sign that clip geometry: tidy them
func _signs() -> void:
	for l in Game.level.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		var p := lb.get_parent() as Node3D
		if p == null or p is Label3D or p.has_meta("vis181"): continue   # (unclip: sign_dress's raised copies are Label3Ds under the label: leave them)
		if lb.text == "GATE CLOSED":
			# was lying 0.25 rad askew (its ends dipped into the lift bridge's railings): level, above the rail top
			p.set_meta("vis181", true); p.position.y = 3.1; p.rotation = Vector3(0, PI / 2, 0.0)
		elif lb.text == "ALL SERVICES CANCELLED" and not preload("res://scripts/level/unclip/unclip.gd").on():   # unclip rehangs it on the gantry
			p.set_meta("vis181", true); p.position.y += 1.4   # clear of the wooden ramp that crossed the lettering

## dev: `--vis181-hide=a,b` hides every node whose name contains a part (to bisect what draws something)
func _hide(spec: String) -> void:
	for i in 30: await get_tree().process_frame
	for part in spec.split(",", false):
		for n in Game.main.find_children("*" + part + "*", "Node3D", true, false):
			print("[vis181] hide ", n.get_path()); n.visible = false

func _dump(spec: String) -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	for i in 300: await get_tree().process_frame
	for one in spec.split(";", false):
		var f := one.split_floats(",")
		var box := AABB(Vector3(f[0], f[1], f[2]), Vector3(f[3] - f[0], f[4] - f[1], f[5] - f[2]))
		print("[vis181] ---- box ", one)
		for node in Game.main.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := node as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree(): continue
			var ab := mmi.multimesh.mesh.get_aabb()
			var hits := 0
			var first := Vector3.ZERO
			for i in mmi.multimesh.instance_count:
				var w: Vector3 = mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin
				if box.has_point(w): hits += 1; first = w
			if hits > 0: print("[vis181] MM ", Game.main.get_path_to(mmi), " mesh size ", ab.size.snapped(Vector3(.01, .01, .01)), " hits ", hits, " first ", first.snapped(Vector3(.1, .1, .1)))
		for node in Game.main.find_children("*", "GeometryInstance3D", true, false):
			var m := node as GeometryInstance3D
			if not m.is_visible_in_tree() or m.get_aabb().size.length() > 400.0: continue
			var bx: AABB = m.global_transform * m.get_aabb()
			if not bx.intersects(box) or bx.size.length() < 0.5: continue
			if f.size() > 6 and bx.size.y < f[6]: continue
			var mode := int(f[7]) if f.size() > 7 else 0
			var sz := [bx.size.x, bx.size.y, bx.size.z]; sz.sort()
			if mode == 1 and not (sz[0] < 0.4 and sz[1] > 0.7 and sz[2] < 12.0): continue
			if mode == 2 and (sz[2] > 4.0 or bx.size.length() < 0.4): continue
			if mode == 3 and not (sz[0] < 0.8 and sz[1] > 6.0 and sz[2] < 80.0): continue
			if mode == 5 and not (bx.size.x < 0.25 and bx.size.z < 0.25 and bx.size.y > 1.5): continue
			if mode != 3 and bx.size.length() > 30.0: continue
			var cls := ""
			var mat := ""
			if m is MeshInstance3D and m.mesh:
				cls = m.mesh.get_class()
				var mm: Material = m.get_active_material(0)
				if mm: mat = "%s %s tex=%s" % [mm.get_class(), (mm as StandardMaterial3D).albedo_color if mm is StandardMaterial3D else "", (mm as StandardMaterial3D).albedo_texture != null if mm is StandardMaterial3D else "-"]
			print("[vis181] ", Game.main.get_path_to(m), " ", cls, " pos ", bx.position.snapped(Vector3(.1, .1, .1)), " size ", bx.size.snapped(Vector3(.1, .1, .1)), " ", mat)
	get_tree().quit()

## dev: `--vis181-bisect=x,y,z,tx,ty,tz[,path]` hides each child of Main/Level (or of the node at `path`) one at a time and prints the
## ones whose absence changes the top-centre of the picture (what draws a thing I can see but cannot name)
func _bisect(spec: String) -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	await get_tree().create_timer(10.0).timeout
	var f := spec.split(",")
	var cam := Camera3D.new(); add_child(cam); cam.fov = 65.0; cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	cam.global_position = Vector3(float(f[0]), float(f[1]), float(f[2]))
	cam.look_at(Vector3(float(f[3]), float(f[4]), float(f[5])), Vector3.UP)
	Game.player.global_position = cam.global_position + Vector3(0, 3, 8)
	var root: Node = Game.level if f.size() < 7 or f[6] == "" else Game.main.get_node(f[6])
	var r := Rect2i(130, 0, 60, 40)
	if f.size() >= 11: r = Rect2i(int(f[7]), int(f[8]), int(f[9]) - int(f[7]), int(f[10]) - int(f[8]))
	var base := await _grab()
	var base2 := await _grab()
	print("[vis181-bisect] noise ", _diff(base, base2, r))
	for c in root.get_children():
		if not is_instance_valid(c) or not (c is Node3D) or not (c as Node3D).visible: continue
		base = await _grab()
		(c as Node3D).visible = false
		var im := await _grab()
		if is_instance_valid(c): (c as Node3D).visible = true
		var d := _diff(base, im, r)
		if d > 25: print("[vis181-bisect] ", d, " ", c.name, " ", c.get_class(), " ", c.get_child_count())
	get_tree().quit()

func _diff(a: Image, b: Image, r: Rect2i) -> int:
	var d := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := a.get_pixel(x, y); var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.2: d += 1
	return d

func _grab() -> Image:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(320, 180)
	return im

## dev: `--vis181-shots=<prefix>:x,y,z,tx,ty,tz;...` like walk154's views but waits 10 s first (so the 3/9 s clean-up passes of
## float177 have run) and keeps the player out of the picture
func _shots(spec: String) -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	await get_tree().create_timer(10.0).timeout
	var pre := spec.get_slice(":", 0)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 65.0; cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var n := 0
	for v in spec.get_slice(":", 1).split(";", false):
		var f := v.split_floats(",")
		cam.global_position = Vector3(f[0], f[1], f[2])
		Game.player.global_position = Vector3(f[0], f[1] - 40.0, f[2])
		cam.look_at(Vector3(f[3], f[4], f[5]), Vector3.UP)
		for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, n]); n += 1
	get_tree().quit()

## dev: `--vis181-labels=A,B` prints the world position and facing of every Label3D whose text contains a part
func _labels(spec: String) -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	await get_tree().create_timer(12.0).timeout
	for l in Game.main.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		for part in spec.split(",", false):
			if lb.text.to_upper().contains(part):
				print("[vis181] label '", lb.text.replace("\n", "/"), "' at ", lb.global_position.snapped(Vector3(.1, .1, .1)), " fwd ", (-lb.global_basis.z).snapped(Vector3(.01, .01, .01)), " vis ", lb.is_visible_in_tree(), " ", Game.main.get_path_to(lb).get_concatenated_names().left(0), lb.get_parent().name, " parent rot ", (lb.get_parent() as Node3D).global_rotation.snapped(Vector3(.01, .01, .01)), " parentpos ", (lb.get_parent() as Node3D).global_position.snapped(Vector3(.1, .1, .1)), " kids ", lb.get_parent().get_children().map(func(c): return c.name + ":" + c.get_class()))
	get_tree().quit()
