extends Node
## warm307 logger (`--warm307-log`, test-only; best under xvfb with the GL compatibility renderer, where a shader is
## built the first time something using it is drawn). Every material that comes into view is reduced to a shader key
## (the material's shader-affecting switches: blend, shading, billboard, textures present, feature flags; a
## ShaderMaterial's shader) plus the kind of thing drawing it (mesh / multimesh / particles / decal / light type).
## The first time a key is drawn and the second time (a different node, 0.5 s+ later) are logged with the frame times
## around them, and who made the node (script backtrace at creation). Rows "[warm307] ...", a table at the quit or
## after `--w307-report-at=<game s>`. `--w307-scan` also walks the level's existing geometry near the camera (a few
## hundred nodes a frame) so dressing seen for the first time on the way (sway300's damp-zone copies...) counts.
var frames: Array = []        # [frame index, ms]
var _last := 0
var _t := 0.0
var _pending: Array = []      # [node, creator, t_added]
var seen := {}                # key -> { n, first: {...}, second: {...}, label }
var _scan_list: Array = []
var _scan_i := 0
var _scan := OS.get_cmdline_user_args().has("--w307-scan")
var _done := false
var _start_t := 6.0           # keys already drawn in the first seconds after the load are "start-up" (still logged, marked)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -2000000000
	get_tree().node_added.connect(_added)
	_last = Time.get_ticks_usec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w307-report-at="): get_tree().create_timer(float(a.substr(17)), true, false, true).timeout.connect(report)

func _added(n: Node) -> void:
	if not (n is GeometryInstance3D or n is Decal or n is Light3D): return
	var who := "?"
	for fr in get_stack().slice(1):
		var f := str(fr.source).get_file()
		if f != "warm307_log.gd": who = "%s:%s %s" % [f, fr.line, fr.function]; break
	_pending.append([n, who, _t])

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	frames.append([Engine.get_process_frames() - 1, (now - _last) / 1000.0])
	_last = now
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var keep: Array = []
	for p in _pending:
		var n = p[0]
		if not is_instance_valid(n) or not (n as Node).is_inside_tree(): continue
		if _t - float(p[2]) > 3.0: continue
		if _in_view(n, cam): _note(n, str(p[1]))
		else: keep.append(p)
	_pending = keep
	if _scan:
		if _scan_list.is_empty() and Game.level: _scan_list = Game.level.find_children("*", "GeometryInstance3D", true, false); _scan_i = 0
		for i in 300:
			if _scan_list.is_empty(): break
			if _scan_i >= _scan_list.size(): _scan_i = 0; break
			var n = _scan_list[_scan_i]; _scan_i += 1
			if is_instance_valid(n) and (n as Node).is_inside_tree() and _in_view(n, cam): _note(n, "level " + _owner(n))

func _owner(n: Node) -> String:
	var q := n
	while q != null and q != Game.level:
		if q.get_script(): return (q.get_script() as Script).resource_path.get_file()
		q = q.get_parent()
	return str(n.name)

func _in_view(n: Node, cam: Camera3D) -> bool:
	var v := n as Node3D
	if v == null or not v.is_visible_in_tree(): return false
	var p := v.global_position
	if p.distance_to(cam.global_position) > 120.0: return false
	if v is VisualInstance3D:
		var ab: AABB = v.global_transform * (v as VisualInstance3D).get_aabb()
		return cam.is_position_in_frustum(ab.get_center()) or ab.has_point(cam.global_position) or cam.is_position_in_frustum(p)
	return cam.is_position_in_frustum(p)

static func mat_key(m: Material) -> String:
	if m == null: return "none"
	if m is ShaderMaterial: return "shader:%s" % ((m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path != "" else str((m as ShaderMaterial).shader.get_instance_id() if (m as ShaderMaterial).shader else 0))
	if m is BaseMaterial3D:
		var parts: Array = [m.get_class()]
		for pr in m.get_property_list():
			if not (int(pr.usage) & PROPERTY_USAGE_STORAGE): continue
			var nm: String = pr.name
			var v = m.get(nm)
			match typeof(v):
				TYPE_BOOL: if v: parts.append(nm)
				TYPE_INT: if v != 0 and not nm.ends_with("priority") and nm != "render_priority": parts.append("%s=%d" % [nm, v])
				TYPE_OBJECT: if v != null and v is Texture: parts.append(nm)
		if m.next_pass: parts.append("next(" + mat_key(m.next_pass) + ")")
		return ",".join(parts)
	return m.get_class()

func _mats(n: Node) -> Array:
	var out: Array = []
	if n is GeometryInstance3D and (n as GeometryInstance3D).material_override: out.append((n as GeometryInstance3D).material_override)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and not (n as GeometryInstance3D).material_override:
		for s in (n as MeshInstance3D).mesh.get_surface_count(): out.append((n as MeshInstance3D).get_active_material(s))
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh and not (n as GeometryInstance3D).material_override:
		var mm := (n as MultiMeshInstance3D).multimesh.mesh
		for s in mm.get_surface_count(): out.append(mm.surface_get_material(s))
	elif n is CPUParticles3D and (n as CPUParticles3D).mesh and not (n as GeometryInstance3D).material_override:
		var pm := (n as CPUParticles3D).mesh
		for s in pm.get_surface_count(): out.append(pm.surface_get_material(s))
	elif n is GPUParticles3D:
		out.append((n as GPUParticles3D).process_material)
		var dp := (n as GPUParticles3D).draw_pass_1
		if dp and not (n as GeometryInstance3D).material_override:
			for s in dp.get_surface_count(): out.append(dp.surface_get_material(s))
	if n is Label3D or n is Sprite3D: out.append("label3d" if n is Label3D else "sprite3d")
	return out

func _note(n: Node, who: String) -> void:
	var kind := n.get_class()
	if n is Light3D: kind += ("+shadow" if (n as Light3D).shadow_enabled else "")
	var keys: Array = []
	if n is Light3D: keys.append(kind)
	elif n is Decal: keys.append("Decal" + (",alb" if (n as Decal).texture_albedo else "") + (",nrm" if (n as Decal).texture_normal else "") + (",emi" if (n as Decal).texture_emission else ""))
	else:
		for m in _mats(n): keys.append(kind + "|" + (m if m is String else mat_key(m)))
	var f := Engine.get_process_frames()
	for k in keys:
		if not seen.has(k):
			seen[k] = { n = 1, first = { f = f, t = _t, who = who }, second = {}, id = n.get_instance_id() }
		else:
			var e: Dictionary = seen[k]
			e.n += 1
			if e.second.is_empty() and n.get_instance_id() != int(e.id) and _t - float(e.first.t) > 0.5: e.second = { f = f, t = _t, who = who }

func _win(f: int) -> float:
	# the frame the thing was first in view plus the next two (it is drawn at the end of its frame)
	var w := 0.0
	for fr in frames:
		if int(fr[0]) >= f - 1 and int(fr[0]) <= f + 2: w = maxf(w, float(fr[1]))
	return w

func report() -> void:
	if _done: return
	_done = true
	var ms: Array = frames.map(func(x): return float(x[1])); ms.sort()
	var med: float = ms[ms.size() / 2] if ms.size() else 0.0
	print("[warm307] %d shader keys seen; median frame %.1f ms" % [seen.size(), med])
	var rows: Array = []
	for k in seen:
		var e: Dictionary = seen[k]
		var a := _win(int(e.first.f))
		var b := _win(int(e.second.f)) if not e.second.is_empty() else -1.0
		rows.append([a - (b if b >= 0.0 else med), k, e, a, b])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows:
		var e: Dictionary = r[2]
		print("[warm307] KEY first %7.1f ms  second %7s  n %4d  t %6.1f%s  by %s  | %s" % [r[3], ("%.1f ms" % r[4]) if r[4] >= 0.0 else "-", e.n, e.first.t,
			" (start-up)" if float(e.first.t) < _start_t else "", e.first.who, str(r[1]).left(220)])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE: report()
