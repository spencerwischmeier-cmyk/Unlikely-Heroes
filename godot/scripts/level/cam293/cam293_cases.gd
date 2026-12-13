extends Node
## cam293 scripted cases (`--cam293-cases[=name,name]`, headless numbers; `--cam293-stills=<dir>` under xvfb for pictures; with
## --no-title --no-bots --no-cutscenes --save=<name>, and --enemy-test=boss --et-god for the arena cases). Each case is a moment
## a fight probe flagged (beta pass 43 items 2-3, re-found with cam269_probe): Vesk is stood where he was (physics off), the view
## turned and pitched so the rig's lens lands nearest to where it was, and the rig is run for 1.2 s so every hide (cam92 / cam146 /
## cam187 / cam254 / cam269 / cam285) can act. Then 30 frames are judged like cam269_probe (15 rays through the picture, 2.5 m, real
## triangles; lens inside a piece; lens close below Vesk). Prints per case: blocked frames of 30, the pieces, lens / Vesk; with
## --cam293-stills also saves <dir>/<case>.png (1280x720) at the end.

const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]

## name, Vesk, lens (from the live probe), which fight
const CASES := [
	{ name = "plaza_sign", vesk = Vector3(4.4, 0.0, 45.5), lens = Vector3(8.6, 2.7, 46.2), fight = "plaza" },
	{ name = "plaza_popline_low", vesk = Vector3(7.0, 0.6, 42.0), lens = Vector3(7.9, 1.1, 41.6), fight = "plaza" },
	{ name = "plaza_popline_up", vesk = Vector3(7.0, 1.0, 44.3), lens = Vector3(9.1, 1.7, 44.7), fight = "plaza" },
	{ name = "plaza_facade", vesk = Vector3(-6.7, 0.0, 40.9), lens = Vector3(-9.3, 3.1, 44.9), fight = "plaza" },
	{ name = "plaza_vendor", vesk = Vector3(6.2, 0.0, 38.4), lens = Vector3(6.2, 0.9, 40.4), fight = "plaza" },
	# beta pass 44: the TWIN LINES hint sign (w_secrets, at 9.5, 0, 43.2) across the lens
	{ name = "plaza_twinlines", vesk = Vector3(7.6, 0.0, 40.6), lens = Vector3(9.4, 2.3, 43.6), fight = "plaza" },
	{ name = "plaza_twinlines_b", vesk = Vector3(11.5, 0.0, 41.0), lens = Vector3(9.8, 2.0, 43.7), fight = "plaza" },
	# Crane Bot arena (centre 0, -137): the four cover blocks are hidden boxes drawn as bale stacks (yard/arena_look.gd)
	{ name = "arena_bale_nw", vesk = Vector3(-7.6, 0.0, -126.2), lens = Vector3(-10.3, 1.4, -128.4), fight = "arena" },
	{ name = "arena_bale_se", vesk = Vector3(7.4, 0.0, -147.5), lens = Vector3(10.2, 1.3, -145.6), fight = "arena" },
	{ name = "arena_bale_sw", vesk = Vector3(-12.6, 0.0, -144.0), lens = Vector3(-10.4, 1.2, -146.3), fight = "arena" },
	{ name = "arena_bale_in", vesk = Vector3(-8.2, 0.0, -127.4), lens = Vector3(-10.2, 1.3, -128.6), fight = "arena" },
	{ name = "arena_bale_in_se", vesk = Vector3(8.2, 0.0, -145.0), lens = Vector3(10.2, 1.2, -146.2), fight = "arena" },
	{ name = "arena_bale_top", vesk = Vector3(-10.3, 1.6, -126.8), lens = Vector3(-11.9, 1.6, -124.9), fight = "arena" },
	# beta pass 46 (cam325): stage-back bale stacks (ArenaDress, outside cam220's arena rect) and plaza shop awnings (merged away)
	{ name = "arena_back_w", vesk = Vector3(-22.5, 0.0, -167.5), lens = Vector3(-23.3, 1.3, -168.8), fight = "arena" },
	{ name = "arena_back_s", vesk = Vector3(-10.0, 0.0, -181.0), lens = Vector3(-10.3, 1.2, -182.4), fight = "arena" },
	# the awning ones are swing moments (3 frames in the pass): the boom stops under the slats, so the lens is put there (force)
	{ name = "plaza_awning_kettle", vesk = Vector3(-15.0, 0.0, 24.5), lens = Vector3(-17.0, 2.75, 24.5), fight = "plaza", force = true },
	# fix343 (beta pass 47): the TWIN LINES board filling the lens for 4 frames in a swing: the lens is put in front of / through the board
	# at frame 20 of a settled view (fresh: the judged frames are the 30 right after, so a late hide shows)
	{ name = "plaza_sign_fresh_front", vesk = Vector3(7.6, 0.0, 40.6), lens = Vector3(9.5, 2.0, 44.2), fight = "plaza", force = true, fresh = 20 },
	{ name = "plaza_sign_fresh_close", vesk = Vector3(7.6, 0.0, 40.6), lens = Vector3(9.0, 1.9, 43.7), fight = "plaza", force = true, fresh = 20 },
	{ name = "plaza_sign_fresh_back", vesk = Vector3(11.5, 0.0, 40.6), lens = Vector3(9.6, 2.2, 42.5), fight = "plaza", force = true, fresh = 20 },
	{ name = "plaza_sign_fresh_edge", vesk = Vector3(12.0, 0.0, 41.0), lens = Vector3(10.7, 1.6, 43.6), fight = "plaza", force = true, fresh = 20 },
	{ name = "plaza_awning_lugnut", vesk = Vector3(-11.5, 0.0, 39.8), lens = Vector3(-11.5, 2.75, 42.6), fight = "plaza", force = true },
]

var _meshes: Array = []
var _tris := {}
var stills := ""
var only: Array = []
var extra: Array = []
var hold := 0

func _ready() -> void:
	process_priority = 250
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam293-stills="): stills = a.substr(16)
		if a.begins_with("--cam293-hold="): hold = int(a.substr(14))
		if a.begins_with("--cam293-cases="): only = Array(a.substr(15).split(","))
		if a.begins_with("--cam293-case="):    # name:vx,vy,vz:lx,ly,lz
			var p := a.substr(14).split(":")
			var v := p[1].split(","); var l := p[2].split(",")
			extra.append({ name = p[0], vesk = Vector3(float(v[0]), float(v[1]), float(v[2])), lens = Vector3(float(l[0]), float(l[1]), float(l[2])), fight = "any" })
	_run.call_deferred()

func _refresh() -> void:
	_meshes.clear()
	var nodes: Array = get_tree().root.find_children("*", "MeshInstance3D", true, false) + get_tree().root.find_children("*", "MultiMeshInstance3D", true, false)
	for m in nodes:
		var gi := m as GeometryInstance3D
		if gi.layers == 0 or not gi.is_visible_in_tree(): continue
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			if (gi as MeshInstance3D).mesh == null or (gi as MeshInstance3D).skin != null: continue
			mesh = (gi as MeshInstance3D).mesh
		else:
			var mm := (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D: continue
			mesh = mm.mesh
		var mt = gi.material_override if gi.material_override != null else (mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null)
		if gi is MeshInstance3D: mt = (gi as MeshInstance3D).get_active_material(0)
		if mt is BaseMaterial3D and (mt as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		var p: Node = gi; var skip := false
		for i in 10:
			if p == null: break
			if p is Skeleton3D or p is Label3D or p == Game.player: skip = true; break
			var lw := String(p.name).to_lower()
			if lw.contains("crowd") or lw.contains("vesk") or lw.contains("dodger") or lw.contains("hud"): skip = true; break
			p = p.get_parent()
		if skip: continue
		if gi is MeshInstance3D: _meshes.append({ n = gi, mesh = mesh, i = -1, bx0 = AABB() }); continue
		var mm2 := (gi as MultiMeshInstance3D).multimesh
		var xs = gi.get_meta("xforms") if gi.has_meta("xforms") else (gi.get_meta("xfs") if gi.has_meta("xfs") else null)
		var cnt: int = mm2.visible_instance_count if mm2.visible_instance_count >= 0 else mm2.instance_count
		if DisplayServer.get_name() == "headless" and not (xs is Array and (xs as Array).size() == mm2.instance_count): continue
		if cnt > 4000: continue
		for i in cnt:
			var e := { n = gi, mesh = mesh, i = i, xs = xs }
			e.bx0 = _xf(e) * mesh.get_aabb()
			_meshes.append(e)

## the instance's world transform now (a multimesh instance shrunk to nothing by a hide has a zero basis)
func _xf(e: Dictionary) -> Transform3D:
	var gi := e.n as Node3D
	if e.i < 0: return gi.global_transform
	var mm := (gi as MultiMeshInstance3D).multimesh
	var xf: Transform3D = mm.get_instance_transform(e.i)
	if DisplayServer.get_name() == "headless" and e.xs is Array: xf = (e.xs as Array)[e.i]
	return gi.global_transform * xf

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh): _tris[mesh] = mesh.generate_triangle_mesh()
	return _tris[mesh]

var reach := 2.5     # how near a piece must be to count (the sweep uses 4 m: a stack a few metres off still fills a third)

## a forced case: the arm (whose end cam187 / cam146 read as the lens) and the camera put at the case's lens, looking at Vesk's chest
func _force(cam, c: Dictionary) -> void:
	var tgt: Vector3 = c.vesk + Vector3(0, 1.0, 0)
	var b := Basis.looking_at(tgt - c.lens)    # -z toward Vesk, so +z (the arm's length axis) points from Vesk to the lens
	var arm := cam.arm as SpringArm3D
	arm.global_transform = Transform3D(b, c.lens - b.z * arm.spring_length)
	cam.camera.global_transform = Transform3D(b, c.lens); cam.camera.reset_physics_interpolation()

func _judge() -> Dictionary:
	var cam = Game.cam; var pl = Game.player
	var lens: Vector3 = (cam.camera as Node3D).global_position
	var vs := get_viewport().get_visible_rect().size
	var hits := 0; var names := {}
	var cand: Array = []
	for e in _meshes:
		if not is_instance_valid(e.n): continue
		var gi := e.n as GeometryInstance3D
		if gi.layers == 0 or not gi.is_visible_in_tree(): continue
		if e.i >= 0 and not (e.bx0 as AABB).grow(5.0).has_point(lens): continue
		var xf := _xf(e)
		if xf.basis.determinant() == 0.0 or xf.basis.get_scale().length() < 0.05: continue     # (shrunk away by a hide)
		var bx: AABB = xf * (e.mesh as Mesh).get_aabb()
		if bx.grow(5.0).has_point(lens): cand.append([e, xf, bx])
	for sp in SAMPLES:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		var dv: float = lens.distance_to(pl.global_position + Vector3(0, 1.0, 0)) - 0.3
		var rb := minf(reach, dv); var rn := ""
		for c in cand:
			var bx: AABB = c[2]; var xf: Transform3D = c[1]
			if not bx.grow(0.1).intersects_segment(lens, lens + d * 5.0) and not bx.grow(0.1).has_point(lens): continue
			var tm := _tri(c[0].mesh)
			if tm == null: continue
			var inv := xf.affine_inverse()
			var h := tm.intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			var wp: Vector3 = xf * (h.position as Vector3)
			var nm: Vector3 = (xf.basis * (h.normal as Vector3)).normalized()
			if absf(nm.y) > 0.85 and wp.y < pl.global_position.y + 0.5: continue
			var dist := wp.distance_to(lens)
			if dist < rb: rb = dist; rn = _nm(c[0], bx)
		if rn != "": hits += 1; names[rn] = int(names.get(rn, 0)) + 1
	var inb := ""
	for c in cand:
		var bx: AABB = c[2]; var xf: Transform3D = c[1]
		if bx.size.length() < 40.0 and bx.has_point(lens):
			var tm := _tri(c[0].mesh)
			if tm == null: continue
			var inv := xf.affine_inverse()
			var cnt := 0
			for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
			if cnt >= 5: inb = _nm(c[0], bx); break
	var vc: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
	var below: bool = lens.distance_to(vc) < 2.3 and lens.y < vc.y - 0.3
	return { hits = hits, names = names, inside = inb, below = below, lens = lens }

func _nm(e: Dictionary, bx: AABB) -> String:
	var gi := e.n as GeometryInstance3D
	var mt = gi.material_override
	if gi is MeshInstance3D: mt = (gi as MeshInstance3D).get_active_material(0)
	var col: String = (mt as BaseMaterial3D).albedo_color.to_html(false) if mt is BaseMaterial3D else "shader"
	var path := str(Game.level.get_path_to(gi)) if Game.level.is_ancestor_of(gi) else str(gi.get_path())
	if e.i >= 0: path += "#%d" % e.i
	return "%s [%s %s]" % [path, bx.size.snapped(Vector3.ONE * 0.1), col]

func _settle(pl, cam, pos: Vector3, yaw: float, pitch: float, frames: int) -> void:
	cam.yaw = yaw; cam.pitch = pitch; cam.look_idle = 0.0
	pl.global_position = pos; pl.velocity = Vector3.ZERO
	cam.snap(pl)
	for i in frames: cam.update(1.0 / 60.0, pl)

var sweep := ""

func _run() -> void:
	await get_tree().create_timer(5.0).timeout
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam293-sweep="): sweep = a.substr(15)
	if sweep != "": await _sweep(); return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam293-live"): await _live(float(a.split("=")[1]) if a.contains("=") else 60.0); return
	if OS.get_cmdline_user_args().has("--cam293-count"): _count(); get_tree().quit(); return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam293-diff="): await _diff(a.substr(14)); get_tree().quit(); return
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	if stills != "": DirAccess.make_dir_recursive_absolute(stills)
	var tot_b := 0; var tot_f := 0
	for c in CASES + extra:
		if not only.is_empty() and not only.has(c.name): continue
		# the view that puts the lens nearest to the live one
		var best := [INF, 0.0, 0.0]
		for k in 36:
			for p in [-0.25, -0.08, 0.15, 0.35, 0.55]:
				_settle(pl, cam, c.vesk, k * TAU / 36.0, p, 40)
				var l: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
				var d := l.distance_to(c.lens)
				if d < best[0]: best = [d, k * TAU / 36.0, p]
		_settle(pl, cam, c.vesk, best[1], best[2], 40)
		_refresh()
		# the rig and every hide run for 1.2 s, then 30 frames are judged
		var bl := 0; var below := 0; var tops := {}; var lens := Vector3.ZERO; var hmax := 0
		for f in 102 + hold:                     # --cam293-hold=<frames>: keep the view after the judged frames (cam325_drop's swaps)
			cam.yaw = best[1]; cam.pitch = best[2]; cam.look_idle = 0.0
			pl.global_position = c.vesk; pl.velocity = Vector3.ZERO
			cam.update(1.0 / 60.0, pl)
			var fr: int = c.get("fresh", 0)
			var forced: bool = c.get("force", false) and f >= fr
			if forced:                # a swing moment the settled rig never holds (cam325 awnings): the lens put there
				_force(cam, c)
			await get_tree().process_frame
			if forced:                # again after the physics step (the spring arm resets its child there)
				_force(cam, c)
			if fr > 0:
				if f < fr or f >= fr + 30: continue          # fix343 "fresh": the 30 frames right after the lens lands
			elif f < 72 or f >= 102: continue
			var r := _judge()
			lens = r.lens; hmax = maxi(hmax, r.hits)
			if r.below: below += 1
			if r.hits >= 5 or r.inside != "":
				bl += 1
				for n in r.names: tops[n] = int(tops.get(n, 0)) + int(r.names[n])
				if r.inside != "": tops["inside " + r.inside] = 1
		tot_b += bl; tot_f += 30
		var ks := tops.keys(); ks.sort_custom(func(a, b): return tops[a] > tops[b])
		print("[cam293] case %s: blocked %d/30, close-below %d/30, max rays %d/15, lens %s (live %s, %.1f m off) vesk %s  %s" % [c.name, bl, below, hmax, lens.snapped(Vector3.ONE * 0.1), c.lens, best[0], c.vesk, ", ".join(ks.slice(0, 3))])
		if OS.get_cmdline_user_args().has("--cam293-debug"): _debug(c)
		if stills != "":
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR); img.save_png("%s/%s.png" % [stills, c.name])
	print("[cam293] RESULT blocked %d/%d frames" % [tot_b, tot_f])
	get_tree().quit()

## `--cam293-sweep=arena|plaza[,step]`: Vesk stood on a grid of free floor in the area, 8 view directions x 2 pitches (level, aiming up),
## the rig and the hides run 14 frames, then the picture is judged with a 4 m reach (a piece nearer than Vesk within 4 m on 5+ of 15
## rays, or the lens inside one). Prints the blocked count and the pieces that block most, with a few example poses.
func _sweep() -> void:
	var pl = Game.player; var cam = Game.cam; var L = Game.level
	pl.set_physics_process(false); Game.input_locked = true
	reach = 4.0
	var parts := sweep.split(",")
	var rect: Rect2 = L.islands.arena if parts[0] == "arena" else L.islands.plaza
	var step := float(parts[1]) if parts.size() > 1 else 3.0
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var spots: Array = []
	var x := rect.position.x + 1.5
	while x < rect.end.x - 1.5:
		var z := rect.position.y + 1.5
		while z < rect.end.y - 1.5:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 12.0, z), Vector3(x, -3.0, z)); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h and h.normal.y > 0.9 and h.position.y < 1.0:
				var q2 := PhysicsRayQueryParameters3D.create(h.position + Vector3(0, 0.1, 0), h.position + Vector3(0, 1.9, 0))
				if space.intersect_ray(q2).is_empty(): spots.append(h.position + Vector3(0, 0.05, 0))
			z += step
		x += step
	_refresh()
	var tot := 0; var bl := 0; var tops := {}; var ex := {}
	print("[cam293-sweep] %d spots" % spots.size())
	for pos in spots:
		for k in 8:
			for pk in [-0.08, 0.35]:
				var yaw := k * TAU / 8.0
				_settle(pl, cam, pos, yaw, pk, 30)
				for f in 8:
					cam.yaw = yaw; cam.pitch = pk; cam.look_idle = 0.0
					cam.update(1.0 / 60.0, pl)
					await get_tree().process_frame
				var r := _judge()
				tot += 1
				if r.hits >= 5 or r.inside != "":
					bl += 1
					var key: String = ("inside " + r.inside) if r.inside != "" else _top(r.names)
					tops[key] = int(tops.get(key, 0)) + 1
					if not ex.has(key): print("[cam293-sweep] new %s at vesk %s yaw %.2f pitch %.2f rays %d" % [key, pos.snapped(Vector3.ONE * 0.1), yaw, pk, r.hits])
					if not ex.has(key): ex[key] = "vesk %s yaw %.2f pitch %.2f lens %s rays %d" % [pos.snapped(Vector3.ONE * 0.1), yaw, pk, (r.lens as Vector3).snapped(Vector3.ONE * 0.1), r.hits]
	var ks := tops.keys(); ks.sort_custom(func(a, b): return tops[a] > tops[b])
	print("[cam293-sweep] RESULT %s: %d spots, %d poses, blocked %d" % [parts[0], spots.size(), tot, bl])
	for kk in ks.slice(0, 14): print("[cam293-sweep]   %3d  %s   e.g. %s" % [tops[kk], kk, ex[kk]])
	get_tree().quit()

func _top(names: Dictionary) -> String:
	var b := ""; var n := -1
	for k in names: if int(names[k]) > n: n = int(names[k]); b = k
	return b

## what physics the boom sees between the pivot and the lens, and what cam92 thinks of it
func _debug(c: Dictionary) -> void:
	var cam = Game.cam; var pl = Game.player
	var piv: Vector3 = cam.pitch_node.global_position
	var lens: Vector3 = cam.camera.global_position
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	print("[cam293-dbg] %s pivot %s lens %s boom %.2f (want ~%.2f)" % [c.name, piv.snapped(Vector3.ONE * 0.1), lens.snapped(Vector3.ONE * 0.1), cam.arm.spring_length, 4.3 - maxf(0.0, cam.pitch) * 2.4])
	var full: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, 4.3)
	for mask in [1, 0xFFFFFFFF]:
		var ex: Array[RID] = [pl.get_rid()]
		for i in 6:
			var q := PhysicsRayQueryParameters3D.create(piv, full); q.collision_mask = mask; q.exclude = ex
			var h := space.intersect_ray(q)
			if h.is_empty(): break
			var co: CollisionObject3D = h.collider
			var prop := "?"
			if cam._c92: prop = str(cam._c92.is_prop(h.rid, co))
			var shp := ""
			for ch in co.get_children():
				if ch is CollisionShape3D and (ch as CollisionShape3D).shape: shp += "%s %s " % [(ch as CollisionShape3D).shape.get_class(), ((ch as CollisionShape3D).shape.get_debug_mesh().get_aabb().size).snapped(Vector3.ONE * 0.1)]
			var par: Node = co.get_parent()
			var pm := ""
			if par is MeshInstance3D: pm = "parent mesh %s layers %d visible %s aabb %s" % [(par as MeshInstance3D).mesh, (par as MeshInstance3D).layers, (par as MeshInstance3D).visible, ((par as MeshInstance3D).global_transform * (par as MeshInstance3D).get_aabb())]
			var kids := []
			for ch in co.get_children(): kids.append("%s %s" % [ch.get_class(), (ch as MeshInstance3D).mesh.get_faces().size() / 3 if ch is MeshInstance3D and (ch as MeshInstance3D).mesh else ""])
			print("[cam293-dbg]   kids %s" % [kids])
			print("[cam293-dbg]   mask %x hit %s layer %d at %.2f m, cam92 prop %s, path %s shape %s meta %s %s" % [mask, co.name, co.collision_layer, piv.distance_to(h.position), prop, str(co.get_path()).right(70), shp, co.get_meta_list(), pm])
			ex.append(h.rid)
	var sq := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.5; sq.shape = sp; sq.transform = Transform3D(Basis(), lens); sq.collision_mask = 0xFFFFFFFF
	for r in space.intersect_shape(sq, 8):
		print("[cam293-dbg]   at lens: %s layer %d" % [(r.collider as Node).name, (r.collider as CollisionObject3D).collision_layer])

## prop-sized bodies (cam92's rules) whose only drawing cam92 finds is a parent with no mesh left (merged away): cam92 calls
## them props and lets the lens into them, but hiding that parent hides nothing
func _count() -> void:
	var c92 = Game.cam._c92
	var n := 0; var by := {}
	for b in Game.level.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if not (sb.collision_layer & 1): continue
		if not c92._classify(sb.get_rid(), sb): continue
		var own := false
		for m in sb.find_children("*", "MeshInstance3D", true, false): if (m as MeshInstance3D).mesh != null: own = true
		if own: continue
		var p := sb.get_parent()
		if p is MeshInstance3D and (p as MeshInstance3D).mesh == null:
			n += 1
			var key := str(Vector2i(floori(sb.global_position.x / 20.0), floori(sb.global_position.z / 20.0)))
			by[key] = int(by.get(key, 0)) + 1
			if n <= 30: print("[cam293-count] %s at %s box %s" % [p.name, sb.global_position.snapped(Vector3.ONE * 0.1), c92._cbox.size.snapped(Vector3.ONE * 0.1)])
	print("[cam293-count] RESULT %d prop-sized bodies drawn only by a merged-away parent; by 20 m cell %s" % [n, by])

## `--cam293-live[=secs]` (game seconds, after the 5 s wait): the live fight (with --enemy-test=boss --et-bot, under xvfb so the bales count), every 4th frame judged
## like the cases (2.5 m); prints each blocked frame (time, rays, the pieces, lens / Vesk) and a RESULT line.
func _live(secs: float) -> void:
	_refresh()
	var gt := 0.0
	var f := 0; var n := 0; var bl := 0; var tops := {}; var rt := 0.0
	while gt < secs:
		await get_tree().process_frame
		gt += get_process_delta_time()
		f += 1
		if f % 4 != 0: continue
		if gt - rt > 5.0: rt = gt; _refresh()
		var r := _judge(); n += 1
		if r.hits >= 5 or r.inside != "":
			bl += 1
			var key: String = ("inside " + r.inside) if r.inside != "" else _top(r.names)
			tops[key] = int(tops.get(key, 0)) + 1
			print("[cam293-live] t %.1f blocked rays %d %s lens %s vesk %s" % [gt + 5.0, r.hits, key, (r.lens as Vector3).snapped(Vector3.ONE * 0.1), Game.player.global_position.snapped(Vector3.ONE * 0.1)])
	var ks := tops.keys(); ks.sort_custom(func(a, b): return tops[a] > tops[b])
	print("[cam293-live] RESULT blocked %d/%d judged frames" % [bl, n])
	for kk in ks.slice(0, 10): print("[cam293-live]   %3d  %s" % [tops[kk], kk])
	get_tree().quit()

## `--cam293-diff=arena|plaza|yard_gate|...` (an L.islands rect): every static body there whose cam92 sorting depends on cam293
## (its drawing parent was merged away by the static batcher / plaza merge): size, what cam92 makes of it with cam293 on and off.
func _diff(area: String) -> void:
	await get_tree().create_timer(15.0).timeout
	var c92 = Game.cam._c92; var L = Game.level
	var rect: Rect2 = L.islands[area]
	var C := preload("res://scripts/level/cam293/cam293.gd")
	var n := 0; var walls := 0; var tall := 0
	for b in L.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if not (sb.collision_layer & 1): continue
		var gp := sb.global_position
		if not rect.grow(6.0).has_point(Vector2(gp.x, gp.z)): continue
		if not C.empty_parent(sb.get_parent()): continue
		var cls: bool = c92._classify(sb.get_rid(), sb)
		var box: AABB = c92._cbox
		C.ON = true; var on: Array = c92._find(sb)
		C.ON = false; var off: Array = c92._find(sb)
		C.ON = true
		n += 1
		var st := C.structural(sb, box)
		if cls and on.is_empty(): walls += 1
		if st: tall += 1
		print("[cam293-diff] %s at %s box %s prop-size %s on: %s off: %s%s" % [sb.get_parent().name, gp.snapped(Vector3.ONE * 0.1), box.size.snapped(Vector3.ONE * 0.1), cls, ("%d meshes" % on.size()) if not on.is_empty() else "WALL", ("%d meshes" % off.size()) if not off.is_empty() else "WALL", "  structural" if st else ""])
	print("[cam293-diff] RESULT %s: %d bodies with a merged-away parent; prop-sized ones now walls %d; structural %d" % [area, n, walls, tall])
