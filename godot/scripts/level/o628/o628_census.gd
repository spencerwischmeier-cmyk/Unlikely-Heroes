extends Node
## o628 census (dev): `--o628-census[=seconds to wait]`. How the PC level is drawn per story area: prop batches
## (MultiMeshes), single pieces, and what the sun's shadow pass draws, after Forward+ has put equal pieces (same mesh,
## surface and material) in one call. Lists what is still drawn one by one, by who made it.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 320x180 -- --no-title --no-bots
##     --no-cutscenes --no-capture --quality=pc --draw309-pc --pop222-force --o628-census --o628-top=25
## (headless keeps no MultiMesh transforms, so their boxes are wrong there.)
var wait := 75.0
var top := 20
var t := 0.0
var G: Array = []     # one entry per piece: [node, mesh, box, surfaces, owner, multi]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o628-census="): wait = float(a.get_slice("=", 1))
		if a.begins_with("--o628-top="): top = int(a.get_slice("=", 1))

func _process(dt: float) -> void:
	t += dt
	get_viewport().disable_3d = true
	if t < 5.0: return
	for n in ["Draw498", "Draw506"]:      # until the grouping is done
		var d := Game.level.get_node_or_null(n)
		if d and d._state != 3 and t < 400.0: wait = t + 3.0
	if t < wait: return
	set_process(false)
	print("[o628] counted at %.0f s" % t)
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null: continue
		var n := 1
		if g is MultiMeshInstance3D:
			n = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
			if n == 0: continue
		G.append([g, m, g.global_transform * g.get_aabb(), m.get_surface_count(), _owner(g), n])
	var cam := get_viewport().get_camera_3d()
	var spots := [["start", Game.player.global_position]]
	for k in Game.level.debug_spots: spots.append([k, Game.level.debug_spots[k][0]])
	_level()
	_arrays()
	for s in spots: _spot(s[0], s[1] + Vector3(0, 2.6, 0), cam)
	get_tree().quit()

static func _owner(g: Node) -> String:
	var p := g.get_parent(); var way := ""
	while p and p.get_script() == null:
		if way == "" and not String(p.name).begins_with("@"): way = "/" + String(p.name)
		p = p.get_parent()
	return ((p.get_script() as Script).resource_path.get_file() if p else "?") + way

static func _mat(g: GeometryInstance3D, m: Mesh, s: int) -> Material:
	if g.material_override: return g.material_override
	return (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else m.surface_get_material(s)

## a depth-only draw the engine does with its own plain material (so different colours join)
const D498 := preload("res://scripts/level/draw498/draw498.gd")
static var _codes := {}
static func _plain(m: Material) -> bool:
	if m is ShaderMaterial and m.shader and m.next_pass == null:      # (a surface shader that neither moves nor cuts shares that plain material too)
		if not _codes.has(m.shader.get_instance_id()): _codes[m.shader.get_instance_id()] = D498.plain_code(m.shader.code)
		return _codes[m.shader.get_instance_id()] == 0
	return m == null or (m is StandardMaterial3D and m.transparency == 0 and m.distance_fade_mode == 0 and not m.grow and m.cull_mode == 0 and m.billboard_mode == 0)

func _in_range(e: Array, at: Vector3) -> bool:
	var g: GeometryInstance3D = e[0]; var d: float = (e[2] as AABB).get_center().distance_to(at)
	if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin: return false
	if g.visibility_range_begin > 0.0 and d < g.visibility_range_begin - g.visibility_range_begin_margin: return false
	var past := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D if not g.visibility_parent.is_empty() else null
	return past == null or at.distance_to((past.global_transform * past.custom_aabb).get_center()) <= past.visibility_range_begin

## the whole level once: prop batches of the same mesh, multi-surface batches casting for themselves
func _level() -> void:
	var multi := 0; var surf := 0; var lone := {}; var few := 0; var twins := 0; var selfc := {}; var same := {}
	for e in G:
		if not (e[0] is MultiMeshInstance3D): continue
		var g: MultiMeshInstance3D = e[0]
		if g.has_meta(&"draw506"): twins += 1; continue
		multi += 1; surf += e[3]
		if e[5] == 1: few += 1; lone[e[4]] = int(lone.get(e[4], 0)) + e[3]
		if e[3] > 1 and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			if not selfc.has(e[4]): selfc[e[4]] = [0, 0, ""]
			selfc[e[4]][0] += 1; selfc[e[4]][1] += e[3]; selfc[e[4]][2] = String(g.name)
		var k := "%d/%d" % [(e[1] as Mesh).get_instance_id(), g.material_override.get_instance_id() if g.material_override else 0]
		if not same.has(k): same[k] = [0, e[3], e[4]]
		same[k][0] += 1
	print("[o628] LEVEL %d pieces, %d prop batches (%d surfaces), %d of them hold one prop, %d shadow twins" % [G.size(), multi, surf, few, twins])
	print("[o628] batches of 2+ surfaces that cast for themselves (batches, shadow surfaces, one name):"); _list(selfc, 1)
	print("[o628] batches holding one prop (surfaces):"); _list(lone, -1)
	var rows := []
	for k in same: if same[k][0] > 1: rows.append([(same[k][0] - 1) * same[k][1], same[k][0], same[k][1], same[k][2]])
	rows.sort(); rows.reverse()
	var sum := 0
	for r in rows: sum += r[0]
	print("[o628] same mesh in several batches: %d surfaces more than one batch each would be" % sum)
	for r in rows.slice(0, top): print("[o628]   %d extra (%d batches x %d surfaces) %s" % r)

## shadow casters drawn one by one with a mesh made of arrays (draw498 groups the plain shapes only): which meshes
func _arrays() -> void:
	var by := {}; var tot := [0, 0]
	for e in G:
		var g: GeometryInstance3D = e[0]
		if not (g is MeshInstance3D) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or g.has_meta(&"draw498") or g.skin or not (e[1] is ArrayMesh): continue
		var o := String(e[4]); if g.name == &"P222Shadow": o = _owner(g.get_parent())
		var file: bool = (e[1] as Mesh).resource_path != ""
		var k := ("file " if file else "code ") + o
		if not by.has(k): by[k] = [0, 0, {}, 0]
		var vs := 0
		if not by[k][2].has((e[1] as Mesh).get_instance_id()):
			for s in e[3]: vs += (e[1] as ArrayMesh).surface_get_array_len(s)
			by[k][2][(e[1] as Mesh).get_instance_id()] = 1
		by[k][0] += 1; by[k][1] += e[3]; by[k][3] += vs; tot[1 if file else 0] += e[3]
	print("[o628] array meshes casting one by one: %d surfaces made in code, %d from model files; [pieces, surfaces, meshes, points]" % tot)
	for k in by: by[k][2] = by[k][2].size()
	_list(by, 1)

func _list(d: Dictionary, by: int) -> void:
	var ks := d.keys()
	ks.sort_custom(func(a, b): return (d[a] if by < 0 else d[a][by]) > (d[b] if by < 0 else d[b][by]))
	for k in ks.slice(0, top): print("[o628]   ", d[k], " ", k)

func _spot(name_: String, at: Vector3, cam: Camera3D) -> void:
	cam.global_transform = Transform3D(Basis.IDENTITY, at)
	var pic := {}; var draws := [0, 0, 0]       # by kind: prop batches, single pieces (asked), single pieces (after joining)
	for yaw in 4:
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, yaw * PI / 2, 0)), at)
		var pl := cam.get_frustum(); var seen := {}
		for e in G:
			var g: GeometryInstance3D = e[0]
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or (g.layers & cam.cull_mask) == 0: continue
			var b: AABB = e[2]; var out := false
			for p: Plane in pl:
				if p.distance_to(b.get_support(-p.normal)) > 0.0: out = true; break
			if out or not _in_range(e, at): continue
			if not pic.has(e[4]): pic[e[4]] = [0, 0, 0]
			for s in e[3]:
				if g is MultiMeshInstance3D: draws[0] += 1; pic[e[4]][0] += 1; pic[e[4]][2] += 1; continue
				var m := _mat(g, e[1], s)
				var k := "%d/%d/%d" % [(e[1] as Mesh).get_instance_id(), s, m.get_instance_id() if m else 0]
				if g.skin: k += "/%d" % g.get_instance_id()
				draws[1] += 1; pic[e[4]][1] += 1
				if not seen.has(k): seen[k] = true; draws[2] += 1; pic[e[4]][2] += 1
	var sh := {}; var su := {}; var ns := [0, 0, 0]; var kinds := {}
	for e in G:
		var g: GeometryInstance3D = e[0]
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or g.has_meta(&"draw498") or not _in_range(e, at): continue
		var b: AABB = e[2]
		if at.clamp(b.position, b.end).distance_to(at) > 160.0: continue
		if not sh.has(e[4]): sh[e[4]] = [0, 0, 0]
		for s in e[3]:
			ns[0 if g is MultiMeshInstance3D else 1] += 1; sh[e[4]][0 if g is MultiMeshInstance3D else 1] += 1
			if g is MultiMeshInstance3D: sh[e[4]][2] += 1; continue
			var m := _mat(g, e[1], s)
			var k := "%d/%d/%d" % [(e[1] as Mesh).get_instance_id(), s, 0 if _plain(m) else m.get_instance_id()]
			if g.skin: k += "/%d" % g.get_instance_id()
			if not su.has(k):
				var am := e[1] as ArrayMesh; var len_ := am.surface_get_array_len(s) if am else 0
				var kd := "%s%s%s, %s" % ["plain shape" if am == null else ("model file" if am.resource_path != "" else "made in code"),
					", skinned" if g.skin else "", "" if _plain(m) else ", own shadow material", "" if am == null else ("under 500 points" if len_ < 500 else ("under 3000" if len_ < 3000 else "more"))]
				if String(g.name).begins_with("Shadow498"): kd = "draw498 group"
				if not kinds.has(kd): kinds[kd] = [0, 0]
				kinds[kd][0] += 1; kinds[kd][1] += len_
			if not su.has(k): su[k] = true; ns[2] += 1; sh[e[4]][2] += 1
	print("[o628] SPOT %s %s: picture (mean of 4 ways) batches %d, single %d -> %d drawn | shadow batches %d, single %d -> %d drawn" % [name_, at.round(), draws[0] / 4, draws[1] / 4, draws[2] / 4, ns[0], ns[1], ns[2]])
	if name_ in ["plaza", "docks", "yard", "gardens"]: print("[o628]  what is left in the shadow pass, draws after joining [draws, points]:"); _list(kinds, 0)
	if name_ in ["plaza", "docks", "terrace"] or OS.get_cmdline_user_args().has("--o628-all"):
		print("[o628]  picture x4 [batch surfaces, single asked, drawn]:"); _list(pic, 2)
		print("[o628]  shadow [batch surfaces, single asked, drawn]:"); _list(sh, 2)

## `--batch-log`: which script variables hold the most nodes (a held piece is never joined by the batcher)
static func holders(refs: Dictionary) -> void:
	var by := {}
	for r in refs: if is_instance_valid(r) and r is GeometryInstance3D: by[refs[r]] = int(by.get(refs[r], 0)) + 1
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a] > by[b])
	for k in ks.slice(0, 14): print("[batch]   held by %s: %d drawn pieces" % [k, by[k]])
