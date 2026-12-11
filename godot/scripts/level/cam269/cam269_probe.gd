extends Node
## cam269 dev probe (`--cam269-probe[=<secs>]`, with `--enemy-test=boss --et-bot` or `--enemy-test=zone --story-from=docks --et-bot`,
## `--no-title --no-cutscenes --save=<name>`). Every render frame: 15 rays through the picture (5 m, against the real triangles of every
## drawn mesh, the boss and its parts included, only Vesk / Dodger / skinned / Label3D left out) and the lens-inside test. A frame is
## BLOCKED when 5+ rays hit a piece within 2.5 m (a prop across the picture) or the lens is inside a piece; NEAR when any ray hits
## within 1.5 m. Also lists see-through particle emitters whose centre is within 2.5 m of the lens (DUST). Prints a line per flagged
## frame ("[cam269-probe] f<n> t<s> blocked 7/15 nearest 0.8 m <node path> ...") and a RESULT line; `--cam269-csv=<path>` writes one line
## per frame. Quits after the seconds (default 60) of game time with the fight running. Dev only.
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85),
	Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]
var secs := 60.0
var csv := ""
var _f: FileAccess
var _meshes: Array = []
var _parts: Array = []
var _tris: Dictionary = {}
var _rt := 0.0
var _t0 := -1.0
var haze := 0
var closev := 0
var frames := 0; var blocked := 0; var near := 0; var inside := 0; var dust := 0
var _names := {}

func _ready() -> void:
	process_priority = 250
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam269-probe="): secs = float(a.substr(15))
		if a.begins_with("--cam269-csv="): csv = a.substr(13)
	if csv != "": _f = FileAccess.open(csv, FileAccess.WRITE)

func _refresh() -> void:
	_meshes.clear(); _parts.clear()
	var L = Game.level
	if L == null: return
	for m in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if m is CPUParticles3D or m is GPUParticles3D:
			_parts.append(m); continue
		if not (m is MeshInstance3D): continue
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.layers == 0 or not mi.is_visible_in_tree(): continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mt = mi.get_active_material(0)
		if mt is BaseMaterial3D and (mt as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		var p: Node = mi; var skip := false
		for i in 10:
			if p == null: break
			if p is Skeleton3D or p is Label3D or p == Game.player: skip = true; break
			var lw := String(p.name).to_lower()
			if lw.contains("crowd") or lw.contains("vesk") or lw.contains("dodger") or lw.contains("hud"): skip = true; break
			p = p.get_parent()
		if not skip: _meshes.append(mi)

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh): _tris[mesh] = mesh.generate_triangle_mesh()
	return _tris[mesh]

func _process(_dt: float) -> void:
	var pl = Game.player; var cam = Game.cam
	if pl == null or cam == null or Game.level == null or not cam.camera.current: return
	if Engine.get_process_frames() < 200 or get_tree().get_nodes_in_group("targets").is_empty(): return
	var now := Time.get_ticks_msec() / 1000.0
	if _t0 < 0.0: _t0 = now
	if now - _t0 > secs: get_tree().quit(); return
	if now >= _rt: _rt = now + 1.0; _refresh()
	frames += 1
	var lens: Vector3 = (cam.camera as Node3D).get_global_transform_interpolated().origin
	var vs := get_viewport().get_visible_rect().size
	var hits := 0; var best := 99.0; var bn := ""; var names := {}
	var cand: Array = []
	for mi in _meshes:
		if not is_instance_valid(mi) or (mi as MeshInstance3D).layers == 0: continue
		var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bx.grow(5.0).has_point(lens): cand.append(mi)
	for sp in SAMPLES:
		var d: Vector3 = cam.camera.project_ray_normal(sp * vs)
		var rb := 5.0; var rn := ""
		for mi in cand:
			var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			if not bx.grow(0.1).intersects_segment(lens, lens + d * 5.0) and not bx.grow(0.1).has_point(lens): continue
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var h := tm.intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			var wp: Vector3 = (mi as MeshInstance3D).global_transform * (h.position as Vector3)
			var dist := wp.distance_to(lens)
			var nm: Vector3 = ((mi as MeshInstance3D).global_transform.basis * (h.normal as Vector3)).normalized()
			if absf(nm.y) > 0.85 and wp.y < pl.global_position.y + 0.5: continue      # the floor
			if dist < rb: rb = dist; rn = str(Game.level.get_path_to(mi)) if Game.level.is_ancestor_of(mi) else str(mi.get_path())
		if rb < 2.5: hits += 1; names[rn] = int(names.get(rn, 0)) + 1
		if rb < best: best = rb; bn = rn
	var inb := ""
	for mi in cand:
		var bx: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bx.size.length() < 40.0 and bx.has_point(lens):
			var tm := _tri((mi as MeshInstance3D).mesh)
			if tm == null: continue
			var inv := (mi as MeshInstance3D).global_transform.affine_inverse()
			var cnt := 0
			for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
			if cnt >= 5: inb = str(mi.get_path()); break
	var dn := ""
	var dinfo := ""
	for g in _parts:
		if not is_instance_valid(g) or not (g as Node3D).is_visible_in_tree(): continue
		var em: bool = (g as CPUParticles3D).emitting if g is CPUParticles3D else (g as GPUParticles3D).emitting
		if em and (g as Node3D).global_position.distance_to(lens) < 1.2:
			dn = str((g as Node).get_path())
			var gm: Material = (g as GeometryInstance3D).material_override
			dinfo = "%s fade %s" % [(gm as BaseMaterial3D).albedo_color.to_html() if gm is BaseMaterial3D else "?", (gm as BaseMaterial3D).distance_fade_mode if gm is BaseMaterial3D else -1]
			break
	var vc: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
	var vd := lens.distance_to(vc)
	if vd < 2.3 and lens.y < vc.y - 0.3:
		closev += 1
		if closev <= 12: print("[cam269-probe] f%d t%.1f CLOSE-BELOW Vesk %.2f m, lens %s vesk %s" % [frames, now - _t0, vd, lens.snapped(Vector3(.1, .1, .1)), pl.global_position.snapped(Vector3(.1, .1, .1))])
	var why := ""
	if hits >= 5 or inb != "": blocked += 1; why += "BLOCKED %d/15 %s " % [hits, names]
	elif best < 1.5: why += "near "
	if best < 1.5: near += 1
	if inb != "": inside += 1; why += "inside " + inb + " "
	if dn != "":
		dust += 1
		if not _names.has(dn): _names[dn] = true; print("[cam269-probe] f%d t%.1f DUST %s %s lens %s" % [frames, now - _t0, dn, dinfo, lens.snapped(Vector3(.1, .1, .1))])
	# the picture itself (a renderer only): a washed-out frame is haze
	if DisplayServer.get_name() != "headless" and frames % 2 == 0:
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.resize(32, 18, Image.INTERPOLATE_BILINEAR)
			var sm := 0.0; var sq := 0.0
			for y in 18: for x in 32:
				var lu := img.get_pixel(x, y).get_luminance(); sm += lu; sq += lu * lu
			var mean := sm / 576.0; var sd := sqrt(maxf(0.0, sq / 576.0 - mean * mean))
			if sd < 0.075 and mean > 0.2:
				haze += 1
				print("[cam269-probe] f%d t%.1f HAZE sd %.3f mean %.2f dust %s %s" % [frames, now - _t0, sd, mean, dn, dinfo])
				if haze <= 24:
					var im2 := get_viewport().get_texture().get_image(); im2.resize(480, 270, Image.INTERPOLATE_BILINEAR)
					im2.save_png("%s_haze%02d.png" % [csv.get_basename() if csv != "" else "/tmp/c269/h", haze])
	if _f: _f.store_line("%d,%.2f,%.1f,%.1f,%.1f,%d,%.2f,%s" % [frames, now - _t0, lens.x, lens.y, lens.z, hits, best, bn])
	if hits >= 5 or inb != "":
		for k in names: if not _names.has(k): _names[k] = true; print("[cam269-who] ", k, " ", _who(k))
	if why != "" and (hits >= 5 or inb != ""):
		print("[cam269-probe] f%d t%.1f %s nearest %.2f %s lens %s vesk %s" % [frames, now - _t0, why, best, bn, lens.snapped(Vector3(.1, .1, .1)), pl.global_position.snapped(Vector3(.1, .1, .1))])

func _exit_tree() -> void:
	print("[cam269-probe] RESULT frames %d blocked %d near %d inside %d dust %d haze %d close-below %d" % [frames, blocked, near, inside, dust, haze, closev])

func _who(path: String) -> String:
	var n := get_node_or_null(NodePath(path))
	if n == null: n = Game.level.get_node_or_null(NodePath(path))
	if n == null: return "?"
	var o := ""
	var p: Node = n
	for i in 5:
		if p == null: break
		o += "%s(%s)<" % [p.name, p.get_class()]
		p = p.get_parent()
	var mi := n as MeshInstance3D
	var bx: AABB = mi.global_transform * mi.get_aabb()
	var mat = mi.get_active_material(0)
	var ms := "-"
	if mat is BaseMaterial3D: ms = "%s tr%d" % [(mat as BaseMaterial3D).albedo_color.to_html(), (mat as BaseMaterial3D).transparency]
	elif mat is ShaderMaterial: ms = "shader"
	return "%s box %s size %s mat %s groups %s" % [o, bx.get_center().snapped(Vector3(.1,.1,.1)), bx.size.snapped(Vector3(.1,.1,.1)), ms, n.get_groups()]
