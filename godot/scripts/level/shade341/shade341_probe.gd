extends Node
## shade341 probe (`--shade341-probe=<dir>`, xvfb; gl_compatibility = the phone look, Forward+ = the PC look): are characters
## lit like the place they stand in?
## It finds pairs of floor spots: a SHADE spot (under a deck / roof: something overhead, or in the sun's shadow: alley, awning,
## tree) and a SUN twin 4-10 m away on the same floor look. At each spot it stands, one at a time, Vesk, Dodger, a roller and
## a citizen, with a reference block next to them that wears the FLOOR's own material (a scenery surface of known colour:
## same albedo at both spots). The tree is paused; per object three frames: A (all drawn), B (the character on a layer the
## camera skips: it still casts its shadow), C (the block skipped). A-B = the character's pixels, A-C = the block's.
## Files: <dir>/<pair>_<spot|sun>_<obj>_{A,B,C}.png and <dir>/pairs.tsv; tools/shade341_ratio.py (report logs) turns them
## into: K_char = character shade/sun, K_block = block shade/sun, Q = K_char / K_block (1 = lit like the place;
## > 1 = brighter than the scenery in the shade: pasted on).
## `--shade341-max=N` pairs (default 14), `--shade341-only=i,j` pair indices, `--shade341-objs=vesk,dodger,roller,citizen`.
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
const S204 := preload("res://scripts/level/step204/step204.gd")
const HIDE := 1 << 19
var dir := "/tmp/shade341"
var max_pairs := 14
var only: Array = []
var objs := ["vesk", "dodger", "dodger_old", "roller", "citizen"]
var cam: Camera3D
var sun: DirectionalLight3D
var block: MeshInstance3D
var roller: Node3D
var citizen: Node3D
var dodger: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shade341-probe="): dir = a.substr(17)
		if a.begins_with("--shade341-max="): max_pairs = int(a.substr(15))
		if a.begins_with("--shade341-only="): only = Array(a.substr(16).split(","))
		if a.begins_with("--shade341-objs="): objs = Array(a.substr(16).split(","))
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _space() -> PhysicsDirectSpaceState3D: return (Game.level as Node3D).get_world_3d().direct_space_state

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var ex: Array = []
	if Game.player is CollisionObject3D: ex.append((Game.player as CollisionObject3D).get_rid())
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, ex))

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var t := 0.0
	while t < 25.0:
		if not await F.frame(self): return
		t += get_process_delta_time()
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if (l as DirectionalLight3D).visible and (l as DirectionalLight3D).shadow_enabled: sun = l; break
	if sun == null: print("[shade341] no sun"); get_tree().quit(1); return
	var to_sun: Vector3 = sun.global_basis.z.normalized()
	Game.player.set_physics_process(false)
	for c in get_tree().root.find_children("*", "Node", true, false):
		if c.get_script() and String(c.get_script().resource_path).ends_with("systems/dodger.gd") and c.get("drone"): dodger = c.drone; break
	roller = Game.main.spawn_bot("roller", Game.player.global_position + Vector3(0, 0, 30))
	await F.frame(self); await F.frame(self)
	var crowd: Node = Game.level.find_child("Crowd", true, false)
	if crowd and "people" in crowd and not (crowd.people as Array).is_empty():
		citizen = ((crowd.people as Array)[0].node as Node3D).duplicate() as Node3D
		Game.level.add_child(citizen); citizen.visible = true
		for n in citizen.find_children("*", "", true, false): n.set_process(false); n.set_physics_process(false)
		citizen.set_process(false); citizen.set_physics_process(false)
	block = MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.6, 1.2, 0.6); block.mesh = bm
	Game.level.add_child(block)
	cam = Camera3D.new(); cam.fov = 50.0; Game.level.add_child(cam); cam.current = true
	cam.cull_mask = cam.cull_mask & ~HIDE
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for h in get_tree().get_nodes_in_group("hud"): if h is CanvasItem: (h as CanvasItem).visible = false
	var pairs := _find_pairs(to_sun)
	var f := FileAccess.open(dir + "/pairs.tsv", FileAccess.WRITE)
	for i in pairs.size():
		var p: Dictionary = pairs[i]
		f.store_line("%d\t%s\t%s\t%s\t%s\t%s" % [i, p.area, p.kind, p.look, str(p.spot), str(p.sun)])
	f.close()
	print("[shade341] %d pairs" % pairs.size())
	get_tree().paused = true
	for i in pairs.size():
		if not only.is_empty() and not only.has(str(i)): continue
		var p: Dictionary = pairs[i]
		(block as MeshInstance3D).material_override = p.mat
		var yaw0: float = p.view
		for where in ["spot", "sun"]:
			var at: Vector3 = p[where]
			var y := _frame(at, yaw0)
			if is_nan(y): continue
			yaw0 = y
			var side: Vector3 = cam.global_basis.x; side.y = 0; side = side.normalized()
			# D: nothing of ours in frame: the floor itself (a patch 0.7 m toward the camera, a little left of the spot)
			_park_all(); block.global_position = Vector3(0, -600, 0)
			await _settle()
			await _shot("%s/%02d_%s_floor_D.png" % [dir, i, where])
			var tc: Vector3 = cam.global_position - at; tc.y = 0; tc = tc.normalized()
			var vs := get_viewport().get_visible_rect().size
			var tx := get_viewport().get_texture().get_size()
			var ff := FileAccess.open("%s/%02d_%s_floor.txt" % [dir, i, where], FileAccess.WRITE)
			for fo in [-side * 0.7, -side * 1.1, side * 1.9, tc * 0.4 - side * 0.6]:     # floor beside the spot (not under the block)
				var fp := cam.unproject_position(at + fo + Vector3(0, 0.02, 0))
				ff.store_line("%d %d" % [int(fp.x * tx.x / vs.x), int(fp.y * tx.y / vs.y)])
			ff.close()
			for o0 in objs:
				var o: String = o0.split("#")[0]
				var node := _obj(o)
				if node == null: continue
				_park_all()
				node.global_position = at + (Vector3(0, 1.0, 0) if o.begins_with("dodger") else Vector3.ZERO)
				node.global_rotation = Vector3(0, atan2(cam.global_position.x - at.x, cam.global_position.z - at.z), 0)
				block.global_position = at + side * 1.05 + Vector3(0, 0.6, 0)
				if o == "citizen": (node as Node3D).visible = true
				_eye(o == "dodger_old")
				_exp(o, true)
				await _settle()
				await _shot("%s/%02d_%s_%s_A.png" % [dir, i, where, o0])
				var saved := _hide(node)
				await _settle()
				await _shot("%s/%02d_%s_%s_B.png" % [dir, i, where, o0])
				_unhide(saved)
				saved = _hide(block)
				await _settle()
				await _shot("%s/%02d_%s_%s_C.png" % [dir, i, where, o0])
				_unhide(saved)
				_exp(o, false)
		print("[shade341] pair %d done (%s %s)" % [i, p.area, p.kind])
	print("[shade341] done")
	get_tree().quit()

func _obj(o: String) -> Node3D:
	match o:
		"vesk": return Game.player
		"dodger", "dodger_old": return dodger
		"d_met0", "d_ao0", "d_noeye", "d_nolens", "d_nojets", "d_rough": return dodger
		"roller": return roller
		"citizen": return citizen
	return null

func _park_all() -> void:
	for n in [Game.player, dodger, roller, citizen]:
		if n and is_instance_valid(n): (n as Node3D).global_position = Vector3(0, -600, 0)

func _settle() -> void:
	for k in 3: await RenderingServer.frame_post_draw

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _hide(n: Node) -> Dictionary:
	var saved := {}
	var list: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D: list.append(n)
	for m in list:
		saved[m] = (m as VisualInstance3D).layers
		LensHide.set_layers(m, HIDE)
	return saved

func _unhide(saved: Dictionary) -> void:
	for m in saved:
		if is_instance_valid(m): (m as VisualInstance3D).layers = saved[m]

## a camera 3.4 m out, 1.5 m up, looking at the spot, with a clear line (tries 12 headings, the pair's preferred first)
func _frame(at: Vector3, pref: float) -> float:
	for k in 12:
		var yaw := pref + (k / 2) * 0.52 * (1 if k % 2 == 0 else -1)
		var off := Vector3(sin(yaw), 0, cos(yaw)) * 3.4 + Vector3(0, 1.5, 0)
		var target := at + Vector3(0, 0.8, 0)
		if not _ray(target, at + off).is_empty(): continue
		cam.global_position = at + off
		cam.look_at(target, Vector3.UP)
		return yaw
	return NAN

func _floor(p: Vector3) -> Dictionary:
	return _ray(p + Vector3(0, 2.0, 0), p - Vector3(0, 3.0, 0))

func _look(col: Object) -> String: return S204.look_of(col)

func _mat_of(col: Object) -> Material:
	var n := col as Node
	if n == null: return null
	var cands: Array = []
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: cands.append(n.get_meta("mesh"))
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.get_parent() and n.get_parent().get_child_count() < 64:
		for c in n.get_parent().get_children(): if c is GeometryInstance3D: cands.append(c)
	for gi in cands:
		var m: Material = S204._mat(gi)
		if m: return m
	return null

## shade spots with a sunny twin on the same floor look, spread over the islands
func _find_pairs(to_sun: Vector3) -> Array:
	var L = Game.level
	var out: Array = []
	var per_area := {}
	var keys: Array = (L.islands as Dictionary).keys()
	keys.sort()
	var cand_shade: Array = []
	var cand_sun: Array = []
	for k in keys:
		var r: Rect2 = L.islands[k]
		var y: float = float(L.heights.get(k, 0.0))
		var step := 2.5
		var x := r.position.x + 1.0
		while x < r.end.x - 1.0:
			var z := r.position.y + 1.0
			while z < r.end.y - 1.0:
				var h := _floor(Vector3(x, y, z))
				z += step
				if h.is_empty() or (h.normal as Vector3).y < 0.85: continue
				var p: Vector3 = h.position
				if absf(p.y - y) > 3.0: continue
				# room to stand: nothing within 1.9 m above the floor at the spot and 0.6 m around
				if not _ray(p + Vector3(0, 0.1, 0), p + Vector3(0, 1.9, 0)).is_empty(): continue
				var cover := not _ray(p + Vector3(0, 2.0, 0), p + Vector3(0, 10.0, 0)).is_empty()
				var shaded := not _ray(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + to_sun * 80.0).is_empty()
				var e := { area = k, p = p, col = h.collider, cover = cover, shaded = shaded }
				if shaded: cand_shade.append(e)
				elif not cover: cand_sun.append(e)
			x += step
	seed(341); cand_shade.shuffle()
	var cov: Array = cand_shade.filter(func(e): return e.cover)
	var sh: Array = cand_shade.filter(func(e): return not e.cover)
	print("[shade341] candidates: %d covered, %d sun-shade, %d sun" % [cov.size(), sh.size(), cand_sun.size()])
	cand_shade = []
	for i in maxi(cov.size(), sh.size()):
		if i < cov.size(): cand_shade.append(cov[i])
		if i < sh.size(): cand_shade.append(sh[i])
	for e in cand_shade:
		if out.size() >= max_pairs: break
		var kind: String = "covered" if e.cover else "shade"
		var key: String = e.area + kind
		if int(per_area.get(key, 0)) >= 1: continue
		var lk := _look(e.col)
		var best: Dictionary = {}
		var bd := INF
		for s in cand_sun:
			var d: float = (s.p as Vector3).distance_to(e.p)
			if d < 4.0 or d > 10.0 or absf((s.p as Vector3).y - (e.p as Vector3).y) > 0.6: continue
			if _look(s.col) != lk: continue
			if d < bd: bd = d; best = s
		if best.is_empty(): continue
		var m := _mat_of(e.col)
		if m == null: continue
		var dv: Vector3 = (best.p as Vector3) - (e.p as Vector3); dv.y = 0
		var side := dv.normalized().cross(Vector3.UP).normalized()
		out.append({ area = e.area, kind = kind, look = lk, spot = e.p, sun = best.p, mat = m, side = side, view = atan2(side.x, side.z) })
		per_area[key] = int(per_area.get(key, 0)) + 1
	return out

## dodger_old: the look without shade341 (its cover AO held at 1)
func _eye(old: bool) -> void:
	var S := preload("res://scripts/level/shade341/shade341.gd")
	S.bypass = old
	if S.inst: S.inst.update(true); print("[shade341] ao %.2f (old %s) at %s" % [S.inst.ao, old, dodger.global_position])

## --shade341-objs=d_*: what makes Dodger bright (test only)
var _exp_saved := {}
func _exp(o: String, on: bool) -> void:
	if not o.begins_with("d_") or dodger == null: return
	var body := dodger.find_child("DodgerBody", true, false)
	var mats: Array = []
	if body:
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			for k in (mi as MeshInstance3D).mesh.get_surface_count(): mats.append((mi as MeshInstance3D).get_active_material(k))
	match o:
		"d_met0":
			for m in mats:
				if on: _exp_saved[m] = m.metallic; m.metallic = 0.0
				else: m.metallic = _exp_saved.get(m, 1.0)
		"d_rough":
			for m in mats:
				if on: _exp_saved[m] = m.metallic_specular; m.metallic_specular = 0.0
				else: m.metallic_specular = _exp_saved.get(m, 0.5)
		"d_ao0":
			var S := preload("res://scripts/level/shade341/shade341.gd")
			if S.inst: S.inst.img.fill(Color(0, 0, 0) if on else Color.WHITE); S.inst.tex.update(S.inst.img)
		"d_noeye":
			dodger.eye_light.visible = not on
		"d_nolens":
			dodger.lens.visible = not on
		"d_nojets":
			for j in dodger.jets: (j as Node3D).visible = not on
	await get_tree().process_frame
