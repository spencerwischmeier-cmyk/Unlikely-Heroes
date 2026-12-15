extends Node
## cam444 logger (`--cam444-log=<tsv>`, in a zone fight: --no-title --save=x --enemy-test=zone --story-from=<zone>
## --et-bot --no-cutscenes): 10 times a second while bots are up, what fills the play camera's picture.
##   A 8x5 grid of rays from the lens through the 16:9 picture is tested against the real triangles of every drawn
##   mesh near the lens (MeshInstance3D and MultiMesh instances, the static batches included; Vesk, Dodger, the bots
##   and effects left out) and against colliders. A cell whose nearest hit is closer than NEAR m (and nearer than
##   0.6 x the lens -> Vesk distance) is scenery at the lens.
##   FILL  >= 1/4 of the cells: a blocked frame (rows name the meshes and how many cells each took).
##   SKY   no cell hits anything within SKY_M m: a frame of sky only (pitch logged).
##   OFF   Vesk's middle is outside the picture.
## Rows: t kind fill names pitch vesk cam vesk_pos dist. SUM lines at exit.
const NEAR := 3.0
const SKY_M := 80.0
const GX := 8
const GY := 5
var f: FileAccess
var t := 0.0
var acc := 0.0
var n := 0
var blocked := 0
var sky := 0
var off := 0
var part := 0
var cellsum := 0
var upoff := 0
var skyish := 0
var up := 0
var names := {}
var cells := {}
var _rq := PhysicsRayQueryParameters3D.new()
var _cand: Array = []        # [GeometryInstance3D, Transform3D (world), Mesh]
var _ct := 9.0
var _tris := {}
var _why := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2000      # after the rig is posed (pc127 1000, jitter263 1500) and cam187 has hidden what it hides
	var out := "user://cam444.tsv"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam444-log="): out = a.substr(13)
	f = FileAccess.open(out, FileAccess.WRITE)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)     # the headless window is square: measure a 16:9 picture as played
	await get_tree().process_frame
	print("[cam444] viewport ", get_viewport().get_visible_rect().size)
	f.store_line("t\tkind\tfill\tnames\tpitch\tvesk\tcam\tvesk_pos\tdist")

func _bots_up() -> bool:
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead"): return true
	return false

## the lens where it draws this frame (cam187._lens: the camera node's own transform trails the arm headless)
func _lens(cam: Camera3D) -> Vector3:
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

func _skip(g: Node) -> bool:
	var p := g
	for i in 8:
		if p == null: return false
		if p == Game.player or p.is_in_group("bots"): return true
		var nm := String(p.name)
		if nm in ["Dome", "HeroFace", "Fx59Pool", "Rails31", "Combat", "ScrapBurst", "ScorchMarks", "FX", "DodgerBody", "Hud", "HUD"] or nm.begins_with("Dodger") or nm.begins_with("dodger"): return true
		p = p.get_parent()
	return false

func _tri(m: Mesh) -> TriangleMesh:
	if not _tris.has(m): _tris[m] = m.generate_triangle_mesh()
	return _tris[m]

func _gather(cp: Vector3) -> void:
	_cand.clear()
	var zone := AABB(cp - Vector3(NEAR, NEAR, NEAR), Vector3.ONE * NEAR * 2.0)
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree() or not (mi.layers & 1) or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			if not (mi.global_transform * mi.get_aabb()).intersects(zone) or _skip(mi): continue
			_cand.append([mi, mi.global_transform, mi.mesh, -1])
		elif gi is MultiMeshInstance3D:
			var mmi := gi as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree(): continue
			if not (mmi.global_transform * mmi.get_aabb()).intersects(zone) or _skip(mmi): continue
			var mm := mmi.multimesh
			var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var xs: Array = mmi.get_meta("xforms", [])
			for i in cnt:
				var lx: Transform3D = mm.get_instance_transform(i) if xs.is_empty() else (xs[i] as Transform3D)
				if not xs.is_empty(): lx = mm.get_instance_transform(i)     # the live one (hidden = zero scale)
				if lx.basis.get_scale().length() < 0.01: continue
				var w := mmi.global_transform * lx
				if (w * mm.mesh.get_aabb()).intersects(zone): _cand.append([mmi, w, mm.mesh, i])

func _process(dt: float) -> void:
	if get_tree().paused or Game.player == null: return
	t += dt
	acc += dt
	_ct += dt
	if acc < 0.1: return
	acc = 0.0
	if not _bots_up(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := _lens(cam)
	var vp: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	var vdist := cp.distance_to(vp)
	var near := minf(NEAR, vdist * 0.6)
	if _ct > 0.3: _ct = 0.0; _gather(cp)
	var space := cam.get_world_3d().direct_space_state
	_rq.collision_mask = 1
	_rq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var b := cam.global_transform.basis
	var tv := tan(deg_to_rad(cam.fov) * 0.5)
	var th := tv * 16.0 / 9.0
	var fill := 0
	var any := false
	var hitn := {}
	var hitg := {}
	var nohit := 0
	for gy in GY:
		for gx in GX:
			var u := (gx + 0.5) / GX * 2.0 - 1.0
			var v := (gy + 0.5) / GY * 2.0 - 1.0
			var d := (-b.z + b.x * u * th - b.y * v * tv).normalized()
			_rq.from = cp; _rq.to = cp + d * SKY_M
			var h := space.intersect_ray(_rq)
			if h.is_empty(): nohit += 1
			var best := INF
			var who := ""
			if not h.is_empty(): any = true      # (colliders only tell sky from not: an invisible wall at the lens hides nothing)
			for c in _cand:
				if not is_instance_valid(c[0]) or not ((c[0] as VisualInstance3D).layers & 1) or not (c[0] as Node3D).is_visible_in_tree(): continue      # hidden since the list was made
				if int(c[3]) >= 0 and ((c[0] as MultiMeshInstance3D).multimesh.get_instance_transform(int(c[3])).basis.get_scale().length() < 0.01): continue   # a zeroed instance
				var inv: Transform3D = (c[1] as Transform3D).affine_inverse()
				var tm := _tri(c[2])
				if tm == null: continue
				var r := tm.intersect_ray(inv * cp, inv.basis * d)
				if r.is_empty(): continue
				if ((c[1] as Transform3D).basis * (r.normal as Vector3)).normalized().y > 0.8 and absf(d.y) > 0.05 and (inv.basis * d).dot(r.normal) < 0.0 and ((c[1] as Transform3D) * (r.position as Vector3)).y < cp.y - 0.3: continue   # a floor below the lens: not a blocker
				var hd := cp.distance_to((c[1] as Transform3D) * (r.position as Vector3))
				if hd < best: best = hd; who = _mname(c[0], c[2], c[1]) + ("#%d" % c[3] if int(c[3]) >= 0 else ""); any = true; hitg[who] = c[0]
			if best < near:
				fill += 1
				hitn[who] = int(hitn.get(who, 0)) + 1
	var sp := cam.unproject_position(vp)
	var vr := get_viewport().get_visible_rect().size
	var on_screen := not cam.is_position_behind(vp) and sp.x >= 0 and sp.y >= 0 and sp.x <= vr.x and sp.y <= vr.y
	n += 1
	cellsum += fill
	if fill * 8 >= GX * GY: part += 1
	var pitch_d := rad_to_deg(cam.global_rotation.x)
	if not on_screen and nohit * 10 >= GX * GY * 7: skyish += 1      # Vesk out of the picture and 70%+ of it open sky
	if pitch_d > 15.0:
		up += 1
		if not on_screen: upoff += 1
	var kind := ""
	if fill * 4 >= GX * GY: kind = "FILL"; blocked += 1
	elif not any: kind = "SKY"; sky += 1
	elif not on_screen: kind = "OFF"; off += 1
	for k in hitn: cells[k] = int(cells.get(k, 0)) + int(hitn[k])
	if kind == "FILL":
		for k in hitn: names[k] = int(names.get(k, 0)) + 1
	if kind != "" or fill > 0:
		var ns: Array = []
		var c187: Node = Game.level.get_node_or_null("Cam187") if Game.level else null
		for k in hitn: ns.append("%s=%d%s" % [k, hitn[k], _uflag(c187, hitg.get(k))])
		if c187: ns.append("hid=%d" % (c187.hid as Dictionary).size())
		if OS.get_cmdline_user_args().has("--cam444-why") and kind == "FILL": print("[cam444] FILL t %.2f lens %s %s" % [t, str(cp.snapped(Vector3.ONE * 0.1)), ";".join(ns)])
		f.store_line("%.2f\t%s\t%.2f\t%s\t%.1f\t%d\t%s\t%s\t%.1f\t%s\t%.2f\t%s" % [t, kind if kind != "" else "near", float(fill) / (GX * GY), ";".join(ns), rad_to_deg(cam.global_rotation.x), 1 if on_screen else 0, str(cp.snapped(Vector3.ONE * 0.1)), str(vp.snapped(Vector3.ONE * 0.1)), vdist, str((sp / vr).snapped(Vector2.ONE * 0.01)), (cam.get_parent() as SpringArm3D).spring_length if cam.get_parent() is SpringArm3D else -1.0, "g%d" % int(Game.player.get("grounded") == true)])

func _name(c: Object) -> String:
	if c == null: return "?"
	var nd := c as Node
	if nd == null: return str(c)
	var s := String(nd.name)
	var p := nd.get_parent()
	if p: s = "%s<%s" % [s, p.name]
	if p and p.get_parent(): s += "<%s" % p.get_parent().name
	if nd is Node3D: s += "@%s" % str((nd as Node3D).global_position.snapped(Vector3.ONE))
	return s

func _mname(g: Node, m: Mesh, xf: Transform3D) -> String:
	var s := _name(g)
	var mt := ""
	var mat: Material = (g as GeometryInstance3D).material_override
	if mat == null and m.get_surface_count() > 0: mat = m.surface_get_material(0)
	if mat is StandardMaterial3D: mt = (mat as StandardMaterial3D).albedo_color.to_html(false)
	return "%s[%s %s %s]" % [s, m.resource_name, mt, str((xf * m.get_aabb()).size.snapped(Vector3.ONE * 0.1))]

## is this mesh one of cam187's units right now (U), or not (-)
func _uflag(c187: Node, g) -> String:
	if c187 == null or g == null or not is_instance_valid(g): return ""
	for u in c187.get("_units"):
		if (u.ms as Array).has(g):
			if OS.get_cmdline_user_args().has("--cam444-why"): _diag(c187, u)
			return " U:" + String(u.get("name", "?"))
		for e in u.get("mm", []): if e.n == g: return " U:" + String(u.get("name", "?"))
	if OS.get_cmdline_user_args().has("--cam444-why") and not _why.has(g):
		_why[g] = true
		var gi := g as GeometryInstance3D
		var ch: Array = []
		var p: Node = gi
		for i in 8:
			if p == null: break
			ch.append("%s:%s%s" % [p.name, p.get_class(), str(p.get_groups()) if not p.get_groups().is_empty() else ""])
			p = p.get_parent()
		print("[cam444-why] %s layers %d cast %d metas %s skin %s chain %s" % [gi.name, gi.layers, gi.cast_shadow, str(gi.get_meta_list()), str(gi.get("skin")), " / ".join(ch)])
	return " -"

## why cam187 left this unit up: its own checks, on the lens it uses
func _diag(c187: Node, u: Dictionary) -> void:
	var cam := get_viewport().get_camera_3d()
	var lens: Vector3 = c187._lens(cam)
	var bx: AABB = preload("res://scripts/level/perf193/perf193.gd").unit_box(u)
	var near_ok := bx.grow(u.get("near", 5.0)).has_point(lens)
	var inlist := (c187._units as Array).has(u)
	var p193 := preload("res://scripts/level/perf193/perf193.gd").near_units(preload("res://scripts/level/perf238/perf238.gd").coarse(c187._units, lens), lens, 5.0).has(u)
	var stands: bool = c187._stands_on(bx)
	var vs := get_viewport().get_visible_rect().size
	var hits := 0
	var dv := lens.distance_to(Game.player.global_position + Vector3(0, 1, 0))
	var reach := maxf(minf(u.get("reach", 4.6), maxf(dv - 0.3, 0.5)), u.get("rmin", 0.0))
	for sp in c187.SAMPLES:
		if c187._ray_unit(u, lens, cam.project_ray_normal(sp * vs), reach): hits += 1
	var inside: bool = bx.has_point(lens) and c187._inside(u, lens)
	var ml := ""
	for m in u.ms: if is_instance_valid(m): ml += " %s:L%d/n%d" % [(m as Node).name, (m as VisualInstance3D).layers, int((m as Object).get_meta(&"c146_n", 0))]
	print("[cam444-diag] meshes", ml)
	print("[cam444-diag] t %.2f %s near %s p193 %s stands %s rays %d reach %.2f inside %s hidden %s cam-lens %.2f prio %d" % [t, u.get("name"), near_ok, p193, stands, hits, reach, inside, (c187.hid as Dictionary).has(c187._key(u)), cam.global_position.distance_to(lens), c187.process_priority])

func _exit_tree() -> void:
	if f == null: return
	f.store_line("SUM samples %d blocked %d (%.3f) sky %d (%.3f) vesk_off %d (%.3f)" % [n, blocked, blocked / maxf(n, 1.0), sky, sky / maxf(n, 1.0), off, off / maxf(n, 1.0)])
	f.store_line("SUM near_cells %.4f part(>=1/8) %d (%.3f) pitched_up %d vesk_off_when_up %d (%.3f) sky_no_vesk %d (%.3f)" % [cellsum / maxf(n * GX * GY, 1.0), part, part / maxf(n, 1.0), up, upoff, upoff / maxf(up, 1.0), skyish, skyish / maxf(n, 1.0)])
	var ks := names.keys(); ks.sort_custom(func(a, b2): return names[a] > names[b2])
	for k in ks.slice(0, 15): f.store_line("SUM blocker %d %s" % [names[k], k])
	var kc := cells.keys(); kc.sort_custom(func(a, b2): return cells[a] > cells[b2])
	for k in kc.slice(0, 20): f.store_line("SUM cells %d %s" % [cells[k], k])
	f.close()
	print("[cam444] samples %d blocked %d sky %d vesk_off %d" % [n, blocked, sky, off])
