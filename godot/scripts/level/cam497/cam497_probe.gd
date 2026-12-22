extends "res://scripts/level/cam495/cam495_log.gd"
## cam497 dev probe (never in play; headless --fixed-fps 60 with --no-title --no-cutscenes --no-bots --no-capture):
##   --cam497-dump=<tsv>   every drawn piece's world box (path, centre, size), to compare two versions of the level (tools/diff.py)
##   --cam497-props=<tsv>  for each listed piece (centre and size columns): Vesk stood on free floor beside it, the view turned so the boom
##                         runs through it, and the rig and every hide run a second. Then 20 ticks are judged on the real triangles:
##                         how many of the lines lens -> head / chest / hips it blocks, rays out of the lens that end within 0.45 m,
##                         lens inside a solid, boom length. --cam497-out=<tsv>; --cam497-part=i/n

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2002
	set_process(false)
	_rq.collision_mask = 1
	var s := SphereShape3D.new(); s.radius = 0.06; _sq.shape = s; _sq.collision_mask = 1
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	_main.call_deferred()

func _a(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return ""

func _main() -> void:
	await _frames(1800)
	while Game.player == null or Game.input_locked: await get_tree().physics_frame
	_gather()
	if _a("--cam497-dump") != "":
		var seen := {}
		var o := FileAccess.open(_a("--cam497-dump"), FileAccess.WRITE)
		for k in grid:
			for e in grid[k]:
				var bx: AABB = e[4]
				var key := "%s\t%s\t%s" % [_nm(e[0]), bx.get_center().snapped(Vector3.ONE * 0.05), bx.size.snapped(Vector3.ONE * 0.05)]
				if seen.has(key): continue
				seen[key] = true
				if (e[0] as GeometryInstance3D).layers == 0 or not (e[0] as Node3D).is_visible_in_tree(): continue
				var c := bx.get_center()
				o.store_line("%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f" % [_nm(e[0]), c.x, c.y, c.z, bx.size.x, bx.size.y, bx.size.z])
		print("[cam497] dumped ", seen.size()); get_tree().quit(); return
	await _props()

func _props() -> void:
	var pl = Game.player; var rig = Game.cam
	Game.input_locked = false      # (the player moves the rig: he has to run)
	var o := FileAccess.open(_a("--cam497-out"), FileAccess.WRITE)
	o.store_line("name\tx\ty\tz\tposes\tblocked\tnear\twall\tshort\tby\tpose")
	var ls := FileAccess.open(_a("--cam497-props"), FileAccess.READ).get_as_text().split("\n", false)
	var pt := _a("--cam497-part").split("/")
	var ss: PhysicsDirectSpaceState3D = rig.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.36; cap.height = 1.7
	var fq := PhysicsShapeQueryParameters3D.new(); fq.shape = cap; fq.collision_mask = 1; fq.exclude = [pl.get_rid()]
	_rq.exclude = [pl.get_rid()]
	for li in ls.size():
		if pt.size() == 2 and li % int(pt[1]) != int(pt[0]): continue
		var c := ls[li].split("\t")
		var at := Vector3(float(c[1]), float(c[2]), float(c[3])); var sz := Vector3(float(c[4]), float(c[5]), float(c[6]))
		var n := 0; var bl := 0; var nr := 0; var wl := 0; var sh := 0; var bys := {}; var ex := ""
		for kk in 8:
			var k: int = [0, 2, 4, 6, 1, 3, 5, 7][kk]
			if n >= 8: break
			var d := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))         # from the piece toward Vesk
			var half := minf(absf(sz.x * 0.5 / d.x) if absf(d.x) > 0.01 else INF, absf(sz.z * 0.5 / d.z) if absf(d.z) > 0.01 else INF)
			var p := at + d * (half + 0.9)
			var h := _ray(Vector3(p.x, at.y + 0.4, p.z), Vector3(p.x, at.y - sz.y * 0.5 - 2.6, p.z))
			if h.is_empty() or (h.normal as Vector3).y < 0.8: continue
			var ft: Vector3 = h.position
			if at.y - sz.y * 0.5 > ft.y + 3.6: continue
			fq.transform = Transform3D(Basis(), ft + Vector3(0, 0.95, 0))
			if not ss.intersect_shape(fq, 1).is_empty(): continue
			var yaw := atan2(d.x, d.z)
			pl.global_position = ft + Vector3(0, 0.03, 0); pl.velocity = Vector3.ZERO; pl.grounded = true
			rig.yaw = yaw; rig.pitch = -0.08; rig.snap(pl)
			await _frames(6)
			rig._boom_len = 4.3; rig._boom_v = 0.0
			for pitch in [-0.08, 0.3]:
				var q := 0; var hn := 0; var nn := 0; var wn := 0; var bm := 0.0
				for i in 88:
					rig.yaw = yaw; rig.pitch = pitch; rig.look_idle = 0.0; pl.grounded = true
					await get_tree().physics_frame
					if i < 64 or i % 4 != 0: continue
					var lens: Vector3 = rig.arm.global_position + rig.arm.global_basis.z.normalized() * rig.arm.spring_length
					q += 1; bm += rig.arm.spring_length
					var hit := 0
					for y in [1.6, 1.0]:                   # (head and chest: legs behind a crate are how the game looks)
						var r := _seg(lens, pl.global_position + Vector3(0, y, 0))
						if r[0] < INF: hit += 1; bys[r[1]] = int(bys.get(r[1], 0)) + 1
					if hit >= 2: hn += 1
					var b: Basis = rig.arm.global_basis.orthonormalized(); var tv := tan(deg_to_rad(rig.camera.fov) * 0.5); var m := 0
					for u in [Vector2.ZERO, Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
						var r2 := _seg(lens, lens + (-b.z + b.x * u.x * tv * 1.78 + b.y * u.y * tv).normalized() * 0.45)
						if r2[0] < INF: m += 1; bys[r2[1]] = int(bys.get(r2[1], 0)) + 1
					if m >= 2: nn += 1
					_sq.transform = Transform3D(Basis(), lens); _sq.exclude = rig._ex
					if not ss.intersect_shape(_sq, 1).is_empty(): wn += 1
				n += 1
				if hn * 2 >= q:
					bl += 1
					if _a("--cam497-why") != "": _why(c[0], rig, pl, ss)
				if nn * 2 >= q: nr += 1
				if wn * 2 >= q: wl += 1
				if bm / q < 1.2: sh += 1
				if (hn * 2 >= q or nn * 2 >= q) and ex == "": ex = "%.1f,%.2f,%.1f,%.0f,%.0f b%.1f" % [ft.x, ft.y + 0.03, ft.z, rad_to_deg(yaw), rad_to_deg(pitch), bm / q]
		var ks := bys.keys(); ks.sort_custom(func(x, y): return bys[x] > bys[y])
		o.store_line("%s\t%.1f\t%.1f\t%.1f\t%d\t%d\t%d\t%d\t%d\t%s\t%s" % [c[0], at.x, at.y, at.z, n, bl, nr, wl, sh, "" if ks.is_empty() else "%s x%d" % [ks[0], bys[ks[0]]], ex])
		o.flush()
	print("[cam497] done"); get_tree().quit()

## (--cam497-why=1) for a blocked pose: the bodies on the line lens -> chest, and what the hides know of them
func _why(nm: String, rig: Node3D, pl: Node3D, ss: PhysicsDirectSpaceState3D) -> void:
	var lens: Vector3 = rig.arm.global_position + rig.arm.global_basis.z.normalized() * rig.arm.spring_length
	var c92 = rig.get("_c92"); var c146 = null
	for n in Game.level.get_children(): if n.name == "Cam146": c146 = n
	if c146 == null: c146 = Game.main.find_child("Cam146", true, false)
	print("[why] == ", nm, " Vesk ", pl.global_position.snapped(Vector3.ONE * 0.1), " lens ", lens.snapped(Vector3.ONE * 0.1), " first ", _seg(lens, pl.global_position + Vector3(0, 1.0, 0)), " ", _seg(lens, pl.global_position + Vector3(0, 1.6, 0)), " ", _desc)
	var ex: Array[RID] = [pl.get_rid()]
	for y in [1.0, 1.6]:
		for i in 4:
			var rq := PhysicsRayQueryParameters3D.create(lens, pl.global_position + Vector3(0, y, 0), 1, ex); rq.hit_from_inside = true
			var h := ss.intersect_ray(rq)
			if h.is_empty(): break
			ex.append(h.rid)
			var b := h.collider as Node3D
			var ent = c92._ent.get(h.rid)
			var bl = c146.blocks.get(h.rid) if c146 else null
			var sib := []
			for m in b.get_parent().find_children("*", "GeometryInstance3D", true, false): if sib.size() < 6: sib.append("%s L%d v%s" % [_nm(m), m.layers, m.visible])
			if ent: print("[why]   box ", ent.box, " on it ", preload("res://scripts/level/cam497/cam497.gd")._on(ent.box).map(func(it): return "%s %s" % [_nm(it[0]).left(24), (it[3] as AABB)]), " roots ", preload("res://scripts/level/cam497/cam497.gd")._idx.size())
			print("[why]   body ", b.get_path().get_concatenated_names().right(60), " prop ", c92._props.get(h.rid), " ent ", null if ent == null else [ent.k, ent.on, ent.ms.map(func(m): return "%s L%d v%s" % [_nm(m), m.layers, m.visible] if is_instance_valid(m) else "freed")], " blk ", null if bl == null else [bl.ms.size(), bl.inst.size(), c146.hid.has(h.rid)], " tried ", c146 != null and c146._tried.has(h.rid), " sib ", sib)

## the nearest drawn piece the segment meets: [distance, name] or [INF, ""]
func _seg(from: Vector3, to: Vector3) -> Array:
	var best := from.distance_to(to); var who := ""
	var bb := AABB(from, Vector3.ZERO).expand(to)
	var a := (bb.position / CELL).floor(); var b := (bb.end / CELL).floor()
	var seen := {}
	for x in range(int(a.x), int(b.x) + 1): for y in range(int(a.y), int(b.y) + 1): for z in range(int(a.z), int(b.z) + 1):
		for e in grid.get(Vector3i(x, y, z), []):
			if not is_instance_valid(e[0]): continue
			var bx: AABB = e[4]
			if not bx.intersects(bb.grow(0.01)) or (not bx.has_point(from) and bx.intersects_segment(from, to) == null): continue
			var g := e[0] as GeometryInstance3D
			var key := [g.get_instance_id(), e[5]]
			if seen.has(key): continue
			seen[key] = true
			if g.layers == 0 or not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			if g is MeshInstance3D and (g.global_transform.origin - (e[5] as Vector3)).length_squared() > 0.0004: continue       # it moved since
			var m: Mesh = e[3]
			if not _tris.has(m): _tris[m] = m.generate_triangle_mesh()
			if _tris[m] == null: continue
			var h: Dictionary = (_tris[m] as TriangleMesh).intersect_segment((e[1] as Transform3D) * from, (e[1] as Transform3D) * to)
			if h.is_empty(): continue
			if g is MultiMeshInstance3D and _gone(g, e): continue
			var d := from.distance_to((e[2] as Transform3D) * (h.position as Vector3))
			if d < best - 0.02: best = d; who = _nm(g); _desc = str(g.get_path()).left(60) + " xf " + str(g.has_meta("xforms")) + " " + "%s %s mat %s" % [bx.get_center().snapped(Vector3.ONE * 0.1), bx.size.snapped(Vector3.ONE * 0.1), _mt(g, m)]
	return [best, who] if who != "" else [INF, ""]


## a multimesh piece its hides have taken away: they zero the instance, which headless can't read back (its note keeps the first place)
const L272 := preload("res://scripts/level/look272/look272.gd")
var _desc := ""
var _path := ""
func _mt(g: GeometryInstance3D, m: Mesh) -> String:
	var mt: Material = g.material_override
	if mt == null: mt = m.surface_get_material(0)
	if mt is ShaderMaterial: return (mt as ShaderMaterial).shader.resource_path.get_file() + " " + str((mt as ShaderMaterial).shader.code.contains("ALPHA"))
	return str(mt.resource_path if mt and mt.resource_path != "" else mt)
var _hd: Array = []
func _gone(g: Node, e: Array) -> bool:
	var xs: Array = g.get_meta("xforms", [])
	var gx := (g as Node3D).global_transform
	for i in xs.size():
		if ((gx * (xs[i] as Transform3D)).origin - (e[5] as Vector3)).length_squared() < 1e-6 and L272._cnt.has("%d:%d" % [g.get_instance_id(), i]): return true
	if _hd.is_empty():
		for n in Game.main.find_children("*", "Node", true, false):
			if n.get_script() == null: continue
			for k in ["_hs", "handles"]:
				var hs = n.get(k)
				if hs is Array and not hs.is_empty() and hs[0] is Dictionary and hs[0].has("h"): _hd.append(hs)
		_hd.append([])
	for hs in _hd:
		for h in hs:
			if is_instance_valid(h.h) and not (h.h as Node3D).visible and (h.box as AABB).grow(0.4).has_point((e[4] as AABB).get_center()): return true
	return false
