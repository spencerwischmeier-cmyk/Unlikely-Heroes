extends Node
## Debug: `-- --draw-audit[=radius]` (with --at=<spot>) counts what could draw around Vesk: every visible
## mesh/multimesh within its visibility range and `radius` (default 200 m), grouped by where it lives in the
## scene, by repeated mesh (MultiMesh candidates) and by shadow casting. Prints a report and quits.

func _ready() -> void:
	var on := false
	var radius := 200.0
	for a in OS.get_cmdline_user_args():
		if a == "--draw-audit": on = true
		elif a.begins_with("--draw-audit-under="): _under = a.substr(19)
		elif a.begins_with("--draw-audit="): on = true; radius = float(a.substr(13))
		if a.begins_with("--draw-audit-yaw="): _yaw = float(a.substr(17))
		if a == "--iu-audit": on = true; _iu = true
	if not on: return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	# wait for the static batcher to finish so the counts match what the player sees
	for n in get_parent().get_children():
		if n.get_script() and String(n.get_script().resource_path).ends_with("zzz_batcher.gd"):
			var w := 0.0
			while not n.done and w < 60.0:
				await get_tree().create_timer(0.25).timeout; w += 0.25
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	if _yaw < 100.0 and Game.cam:
		Game.cam.yaw = _yaw
		for i in 6:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var c3 := get_viewport().get_camera_3d()
		if c3: _planes = c3.get_frustum()
	if _iu: _iu_audit()
	else: _audit(radius)
	get_tree().quit()

## `--iu-audit`: counts the pieces that take shader instance-uniform slots (the compat renderer has 4096
## in all; past that pieces read another piece's values), by shader and by where they live. The renderer
## reserves a block of 16 slots for every piece that has any instance uniform at all, so the real budget is
## 256 pieces: the "allocated" line is the one that must stay under 4096.
var _iu := false
func _iu_audit() -> void:
	var by_sh := {}
	var by_at := {}
	var total := 0
	var pieces := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var mats: Array = [gi.material_override, gi.material_overlay]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var mi := gi as MeshInstance3D
			for i in mi.mesh.get_surface_count(): mats.append(mi.get_surface_override_material(i)); mats.append(mi.mesh.surface_get_material(i))
		var slots := 0
		var name_ := ""
		var seen := {}
		for m in mats:
			if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null or seen.has(m): continue
			seen[m] = true
			var sh: Shader = (m as ShaderMaterial).shader
			var n := sh.code.count("instance uniform")
			if n > 0: slots += n; name_ = sh.resource_path.get_file() if sh.resource_path != "" else "(built) " + sh.code.substr(0, 20)
		if slots == 0: continue
		total += slots; pieces += 1
		by_sh[name_] = by_sh.get(name_, 0) + slots
		var parts := String(gi.get_path()).split("/")
		var k := "/".join(parts.slice(3, 6)) if parts.size() > 5 else String(gi.get_path())
		k = RegEx.create_from_string("[0-9@]+").sub(k, "#", true)
		by_at[k] = by_at.get(k, 0) + slots
	print("[iu] total %d slots used by %d pieces" % [total, pieces])
	print("[iu] allocated %d slots (16 per piece, limit 4096): %s" % [pieces * 16, "OK" if pieces * 16 <= 4096 else "OVER"])
	for k in by_sh: print("[iu] shader %-28s %d" % [k, by_sh[k]])
	var rows := by_at.keys(); rows.sort_custom(func(a, b): return by_at[a] > by_at[b])
	for k in rows.slice(0, 30): print("[iu] %5d  %s" % [by_at[k], k])

## `--draw-audit-under=<node name>` also lists the first 40 drawn pieces under that node (size, distance, range)
var _under := ""
## `--draw-audit-bands`: also surfaces per system by distance band, shadow casters and multimesh share,
## and by node type x size (what a phone-only draw distance would cut)
## `--draw-audit-yaw=<radians>`: point the camera there first and count only what is inside its view
var _yaw := 999.0
var _planes: Array = []
func _in_view(ab: AABB) -> bool:
	if _planes.is_empty(): return true
	for pl in _planes:
		var p := pl as Plane
		# the box corner furthest along the plane's inside (planes face outwards)
		var v := Vector3(ab.position.x if p.normal.x > 0.0 else ab.end.x, ab.position.y if p.normal.y > 0.0 else ab.end.y, ab.position.z if p.normal.z > 0.0 else ab.end.z)
		if p.distance_to(v) > 0.0: return false
	return true
var _bands := OS.get_cmdline_user_args().has("--draw-audit-bands")
var _band_rows := {}
var _size_rows := {}
var _sun_d := 55.0
func _sum5(r: Array) -> int: return r[0] + r[1] + r[2] + r[3] + r[4]
var _listed := 0

## headless (dummy renderer) multimeshes report an empty box: rebuild it from the instances, as the renderer does
var _mm_boxes := {}
func _aabb(gi: GeometryInstance3D) -> AABB:
	var b := gi.get_aabb()
	if not (gi is MultiMeshInstance3D): return b
	var mm := (gi as MultiMeshInstance3D).multimesh
	if mm == null or mm.mesh == null or mm.instance_count == 0: return b
	if _mm_boxes.has(mm): return _mm_boxes[mm]
	var mb := mm.mesh.get_aabb()
	var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	var out := mm.get_instance_transform(0) * mb
	for i in range(1, n): out = out.merge(mm.get_instance_transform(i) * mb)
	_mm_boxes[mm] = out
	return out

func _vis(n: Node3D) -> bool:
	while n:
		if not n.visible: return false
		var p := n.get_parent()
		n = p as Node3D
	return true

func _audit(radius: float) -> void:
	var cam: Vector3 = Game.player.global_position + Vector3(0, 1.6, 0)
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false): if (l as Light3D).shadow_enabled: _sun_d = (l as DirectionalLight3D).directional_shadow_max_distance
	var by_area := {}
	var by_mesh := {}
	var by_top := {}       # surfaces by the first two levels under the scene root (whole systems)
	var total := 0
	var shadow := 0
	var objects := 0
	var mm_inst := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not (gi is MeshInstance3D or gi is MultiMeshInstance3D): continue
		if not _vis(gi): continue
		var ab := gi.global_transform * _aabb(gi)
		var d := ab.get_center().distance_to(cam) - ab.size.length() * 0.5
		if d > radius: continue
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end: continue
		if not _in_view(ab): continue
		var mesh: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else ((gi as MultiMeshInstance3D).multimesh.mesh if (gi as MultiMeshInstance3D).multimesh else null)
		if mesh == null: continue
		var surf := mesh.get_surface_count()
		objects += 1; total += surf
		if gi is MultiMeshInstance3D: mm_inst += (gi as MultiMeshInstance3D).multimesh.visible_instance_count if (gi as MultiMeshInstance3D).multimesh.visible_instance_count >= 0 else (gi as MultiMeshInstance3D).multimesh.instance_count
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: shadow += surf
		var path := String(gi.get_path())
		if _under != "" and path.contains("/" + _under + "/") and _listed < 40:
			_listed += 1
			print("[audit-under] %s  surf %d  size %.1f  d %.0f  range %.0f  shadow %d  %s" % [path.get_slice("/" + _under + "/", 1).left(70), surf, ab.size.length(), d, gi.visibility_range_end, gi.cast_shadow, gi.get_class()])
		var parts := path.split("/")
		if _bands:
			var bk := "/".join(parts.slice(2, mini(5, parts.size() - 1)))
			if not _band_rows.has(bk): _band_rows[bk] = [0, 0, 0, 0, 0, 0, 0]
			var bi := 0 if d < 25.0 else (1 if d < 50.0 else (2 if d < 80.0 else (3 if d < 120.0 else 4)))
			_band_rows[bk][bi] += surf
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < _sun_d: _band_rows[bk][5] += surf
			if gi is MultiMeshInstance3D: _band_rows[bk][6] += surf
			var sz := ab.size.length()
			var sk := "%s %s" % [gi.get_class().left(5), "<1" if sz < 1.0 else ("<3" if sz < 3.0 else ("<8" if sz < 8.0 else ("<20" if sz < 20.0 else "big")))]
			if not _size_rows.has(sk): _size_rows[sk] = [0, 0, 0, 0, 0, 0, 0]
			_size_rows[sk][bi] += surf
		var key := "/".join(parts.slice(2, mini(6, parts.size() - 1)))
		by_area[key] = by_area.get(key, 0) + surf
		var top := "/".join(parts.slice(2, mini(5, parts.size() - 1)))
		by_top[top] = by_top.get(top, 0) + surf
		var mk := "%s %s" % [mesh.resource_path.get_file() if mesh.resource_path != "" else mesh.get_class(), str(mesh.get_instance_id()) if mesh.resource_path == "" else ""]
		if gi is MeshInstance3D: by_mesh[mk] = by_mesh.get(mk, 0) + 1
	# lights that can light this spot (within range + distance fade), and how many cast shadows
	var lights := 0
	var lshadow := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or not _vis(l) or (l as Light3D).light_energy <= 0.0: continue
		var ld := (l as Node3D).global_position.distance_to(cam)
		var lim: float = (l as Light3D).distance_fade_begin + (l as Light3D).distance_fade_length if (l as Light3D).distance_fade_enabled else radius
		if ld > minf(lim, radius): continue
		lights += 1
		if (l as Light3D).shadow_enabled: lshadow += 1
	# shadow casters the sun's shadow map actually draws (within its max distance)
	var sun_d := 100.0
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false): if (l as Light3D).shadow_enabled: sun_d = (l as DirectionalLight3D).directional_shadow_max_distance
	var near_shadow := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not (gi is MeshInstance3D or gi is MultiMeshInstance3D) or gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not _vis(gi): continue
		var ab2 := gi.global_transform * _aabb(gi)
		var d2 := ab2.get_center().distance_to(cam) - ab2.size.length() * 0.5
		if d2 > sun_d: continue
		if gi.visibility_range_end > 0.0 and d2 > gi.visibility_range_end: continue
		near_shadow += 1
	var parts_n := 0
	var cpu_amt := 0
	var gpu_amt := 0
	var emitting := 0
	var by_p := {}
	for g in get_tree().root.find_children("*", "GPUParticles3D", true, false) + get_tree().root.find_children("*", "CPUParticles3D", true, false):
		var pd := (g as Node3D).global_position.distance_to(cam)
		if not (_vis(g) and pd < radius): continue
		if (g as GeometryInstance3D).visibility_range_end > 0.0 and pd > (g as GeometryInstance3D).visibility_range_end: continue
		parts_n += 1
		var em: bool = g.emitting
		if em: emitting += 1
		var amt: int = g.amount
		if g is CPUParticles3D: cpu_amt += amt
		else: gpu_amt += int(amt * (g as GPUParticles3D).amount_ratio)
		var pp := String(g.get_path()).split("/")
		var pk := "%s %s" % [g.get_class().left(3), "/".join(pp.slice(2, mini(5, pp.size() - 1)))]
		by_p[pk] = by_p.get(pk, 0) + 1
	print("[audit] particles: %d emitting, CPU particles %d, GPU particles %d" % [emitting, cpu_amt, gpu_amt])
	var pk2 := by_p.keys(); pk2.sort_custom(func(a, b): return by_p[a] > by_p[b])
	for k in pk2.slice(0, 8): print("[audit] particle systems %4d  %s" % [by_p[k], k])
	print("[audit] lights %d (shadowed %d), sun-shadow casters within %.0f m: %d, particle systems %d" % [lights, lshadow, sun_d, near_shadow, parts_n])
	print("[audit] objects %d, surfaces %d (shadow-casting %d), multimesh instances %d, radius %.0f" % [objects, total, shadow, mm_inst, radius])
	var ak := by_area.keys(); ak.sort_custom(func(a, b): return by_area[a] > by_area[b])
	for k in ak.slice(0, 30): print("[audit] area %5d  %s" % [by_area[k], k])
	var tk := by_top.keys(); tk.sort_custom(func(a, b): return by_top[a] > by_top[b])
	for k in tk.slice(0, 120): print("[audit] system %5d  %s" % [by_top[k], k])
	if _bands:
		print("[bands] surfaces by distance  <25 / <50 / <80 / <120 / farther | shadow-casting within sun range | in multimeshes")
		var bks := _band_rows.keys(); bks.sort_custom(func(a, b): return _sum5(_band_rows[a]) > _sum5(_band_rows[b]))
		for k in bks.slice(0, 40): print("[bands] %5d  %4d %4d %4d %4d %4d | sh %4d | mm %4d  %s" % ([_sum5(_band_rows[k])] + _band_rows[k] + [k]))
		var sks := _size_rows.keys(); sks.sort()
		for k in sks: print("[bands] size %-10s %4d %4d %4d %4d %4d" % ([k] + _size_rows[k].slice(0, 5)))
	if _bands:
		var by_ci := {}
		var n_ci := 0
		for c in get_tree().root.find_children("*", "CanvasItem", true, false):
			var ci := c as CanvasItem
			if not ci.is_visible_in_tree(): continue
			if ci is Control and (ci as Control).modulate.a <= 0.0: continue
			n_ci += 1
			var pp := String(ci.get_path()).split("/")
			var kk := "/".join(pp.slice(2, mini(5, pp.size()))) + " " + ci.get_class()
			by_ci[kk] = by_ci.get(kk, 0) + 1
		print("[canvas] %d visible canvas items" % n_ci)
		var ck := by_ci.keys(); ck.sort_custom(func(a, b): return by_ci[a] > by_ci[b])
		for k in ck.slice(0, 30): print("[canvas] %4d  %s" % [by_ci[k], k])
	var mk2 := by_mesh.keys(); mk2.sort_custom(func(a, b): return by_mesh[a] > by_mesh[b])
	for k in mk2.slice(0, 25): print("[audit] repeated mesh x%-5d %s" % [by_mesh[k], k])
	# how many distinct meshes are used only a few times vs many
	var uniq := 0
	for k in by_mesh: if by_mesh[k] == 1: uniq += 1
	print("[audit] mesh instances using a unique mesh: %d of %d" % [uniq, by_mesh.values().reduce(func(a, b): return a + b, 0)])
