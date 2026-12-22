extends Node
## fx498 probe (`--fx498-probe[=<secs>]`, default 120; `--fx498-quit` quits at the end): what every effect costs in a busy
## fight. Every 0.1 s it looks at each particle emitter in the level and every see-through or glowing mesh and light made
## since the level settled (the scenery is not listed), and sums per effect:
##   nodes    drawn at once (visible, alive), inside the view or not
##   draws    draw calls in view: one per surface of an emitter or mesh (plus one if it is solid and casts a shadow)
##   parts    live particles
##   fill     how many whole screens its see-through cards cover (overdraw), each card clipped to one screen
##   looks    different materials
## An FX burst is named after the function that asked for it (fx.gd's `_emit` hook notes the caller: `note`), the rest by
## script and node name. Prints the table, and the split at the busiest moments. Headless is fine: settings and places only.
## `--fx498-props`: every 0.4 s six of react495's and react496's props near Vesk answer a blow, for the worst case.

static var LOG := false
var secs := 120.0
var t := 0.0
var acc := 0.0
var done := false
var from := 0                    # physics frame the run started on
var ids := {}                    # instance id -> { key, kind }
var eff := {}
var peaks := {}                  # draws / fill / parts / nodes -> [value, time, per-effect at that moment]
var sums := { draws = 0.0, fill = 0.0, parts = 0.0, nodes = 0.0, shadow = 0.0 }
var samples := 0
var props := OS.get_cmdline_user_args().has("--fx498-props")
var prop_t := 0.0
var prop_i := 0
var reacts: Array = []
var hist: Array = []             # [draws, fill] per sample

func _enter_tree() -> void: LOG = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fx498-probe="): secs = float(a.substr(14))
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is CPUParticles3D or n is GPUParticles3D: _track(n)
	get_tree().node_added.connect(_added)

## fx.gd _emit: who asked for this burst
static func note(p: Node) -> void:
	if LOG: p.set_meta(&"fx498_who", who())

static func who() -> String:
	var inner := ""
	for b in Engine.capture_script_backtraces():
		for i in b.get_frame_count():
			var fn := b.get_frame_function(i)
			var fi := b.get_frame_file(i).get_file().get_basename()
			if fi.begins_with("fx498") or fn in ["_emit", "_burst", "far", "note"]: continue
			if inner == "": inner = "%s.%s" % [fi, fn]; continue
			if fi in ["fx", "fx495", "fx496", "fx59"]: inner += "<" + fn; continue
			return "%s <- %s" % [inner, fi]
	return inner

func _added(n: Node) -> void:
	if n is CPUParticles3D or n is GPUParticles3D: _track(n)
	elif t > 6.0 and (n is GeometryInstance3D or n is Light3D or n is Decal): _track(n, who())

func _track(n: Node, by := "") -> void:
	ids[n.get_instance_id()] = { by = by, key = "" }

func _process(dt: float) -> void:
	if done or get_tree().paused: return
	t += dt; acc += dt
	if props and t > 8.0:
		prop_t -= dt
		if prop_t <= 0.0: prop_t = 0.4; _props()
	if acc >= 0.1: acc = 0.0; _sample()
	if t >= secs: _finish()

func _props() -> void:
	if reacts.is_empty():
		var st: Array = [get_tree().root]
		while not st.is_empty():
			var n: Node = st.pop_back(); st.append_array(n.get_children())
			var sc: Script = n.get_script()
			if sc and sc.resource_path.get_file() in ["react495.gd", "react496.gd"]: reacts.append(n)
		print("[fx498] props: %s" % [reacts.map(func(n): return "%s %d" % [n.name, n.things.size()])])
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d()
	var at: Vector3 = pl.global_position if pl else cam.global_position
	for r in reacts:
		if not is_instance_valid(r): continue
		var near: Array = []
		for e in r.things:
			var p: Variant = e.a if e.get("a") is Vector3 else e.get("at")
			if p is Vector3 and at.distance_to(p) < 35.0: near.append([e, p])
		for i in mini(6, near.size()):
			prop_i += 1
			var q: Array = near[prop_i % near.size()]
			if r.has_method("_answer"): r._answer(q[0], q[1], 1.0, Vector3.UP)
			else: r._kick(q[0], Vector3(1, 0, 0.3), 1.0)

func _exit_tree() -> void:      # (the enemy test quits when its fight is over)
	if not done and samples > 0: _finish()

func _mat(g: GeometryInstance3D, mesh: Mesh) -> Material:
	if g.material_override: return g.material_override
	if g is MeshInstance3D and mesh and mesh.get_surface_count() > 0: return (g as MeshInstance3D).get_active_material(0)
	return mesh.surface_get_material(0) if mesh and mesh.get_surface_count() > 0 else null

## the area a mesh shows the lens (its triangles, turned; both sides of a closed one count, as they are drawn or culled)
static var _tris := {}
static func _facing(mesh: Mesh, b: Basis, to: Vector3) -> float:
	var id := mesh.get_instance_id()
	if not _tris.has(id):
		var f := mesh.get_faces(); var a := PackedVector3Array()
		for i in range(0, f.size(), 3): a.append((f[i + 1] - f[i]).cross(f[i + 2] - f[i]) * 0.5)
		_tris[id] = a
	var sum := 0.0
	var inv := b.inverse().transposed() * absf(b.determinant())
	for n in _tris[id]: sum += absf((inv * n).dot(to))
	return sum * 0.5 if mesh is TorusMesh or mesh is SphereMesh or mesh is CapsuleMesh else sum

static func _see_through(m: Material) -> bool:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return b.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var c := (m as ShaderMaterial).shader.code
		return c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR")
	return false

func _key(n: Node, by: String) -> String:
	if n.has_meta(&"fx498_who"): return "FX " + String(n.get_meta(&"fx498_who"))
	if by != "": return "%s (%s)" % [by, n.get_class()]
	var p := n
	while p and p.get_script() == null: p = p.get_parent()
	var nm := String(n.name).rstrip("0123456789_")
	return "level %s/%s" % [(p.get_script() as Script).resource_path.get_file().get_basename() if p else "-", n.get_class() if nm.begins_with("@") else nm]

func _sample() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var fr := cam.get_frustum()
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var per := {}
	var tot := { draws = 0.0, fill = 0.0, parts = 0.0, nodes = 0.0, shadow = 0.0 }
	for id in ids.keys():
		var n: Object = instance_from_id(id)
		if n == null: ids.erase(id); continue
		var v := n as Node3D
		if not v.is_inside_tree() or not v.is_visible_in_tree(): continue
		var part: bool = v is CPUParticles3D or v is GPUParticles3D
		if part and not v.emitting: continue
		var d := cam.global_position.distance_to(v.global_position)
		if v is GeometryInstance3D and (v as GeometryInstance3D).visibility_range_end > 0.0 and d > (v as GeometryInstance3D).visibility_range_end: continue
		var row := { nodes = 1.0, draws = 0.0, fill = 0.0, parts = 0.0, shadow = 0.0 }
		var mat: Material = null
		if v is Light3D:
			if (v as Light3D).light_energy <= 0.0: continue
		elif v is GeometryInstance3D:
			var g := v as GeometryInstance3D
			var mesh: Mesh = v.mesh if (v is CPUParticles3D or v is MeshInstance3D) else (v.draw_pass_1 if v is GPUParticles3D else null)
			if mesh == null: continue
			mat = _mat(g, mesh)
			var glass := _see_through(mat)
			if not part and not glass and not (mat is BaseMaterial3D and (mat as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): continue
			var amount: int = v.amount if part else 1
			row.parts = float(amount) if part else 0.0
			var ab := mesh.get_aabb().size
			var s := v.global_basis.get_scale()
			var k := 1.0
			if v is CPUParticles3D: k = (v.scale_amount_min + v.scale_amount_max) * 0.5
			elif v is GPUParticles3D and v.process_material is ParticleProcessMaterial: k = (v.process_material.scale_min + v.process_material.scale_max) * 0.5
			var reach := ab.length() * 0.5 * maxf(s.x, maxf(s.y, s.z)) * k + (2.0 if part else 0.0)
			var in_view := true
			for pl in fr:
				if pl.distance_to(v.global_position) > reach: in_view = false; break
			if in_view:
				row.draws = float(mesh.get_surface_count())
				if glass:
					var dims := [ab.x * s.x, ab.y * s.y, ab.z * s.z]; dims.sort()
					var area: float = dims[1] * dims[2] * k * k
					if not part and not (mat is BaseMaterial3D and (mat as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED):
						area = _facing(mesh, v.global_basis, (cam.global_position - v.global_position).normalized())
					var dd := maxf(d, 0.3)
					row.fill = minf(area / (4.0 * half * half * dd * dd * 16.0 / 9.0), 1.0) * amount
			if not glass and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: row.shadow = float(mesh.get_surface_count())
		var rec: Dictionary = ids[id]
		var key: String = _key(v, rec.by) if v.has_meta(&"fx498_who") or rec.key == "" else rec.key
		rec.key = key
		if not per.has(key): per[key] = { nodes = 0.0, draws = 0.0, fill = 0.0, parts = 0.0, shadow = 0.0 }
		if not eff.has(key): eff[key] = { nodes = 0.0, draws = 0.0, fill = 0.0, parts = 0.0, shadow = 0.0, looks = {}, n = 0 }
		if mat: eff[key].looks[mat.get_instance_id()] = true
		for f in row: per[key][f] += row[f]; tot[f] += row[f]
	samples += 1
	hist.append([tot.draws + tot.shadow, tot.fill, tot.parts])
	for k in per:
		eff[k].n += 1
		for f in per[k]: eff[k][f] = maxf(eff[k][f], per[k][f])
	for f in tot:
		sums[f] += tot[f]
		if not peaks.has(f) or tot[f] > peaks[f][0]: peaks[f] = [tot[f], t, per]

func _finish() -> void:
	done = true
	var h := func(i: int) -> String:
		var a := hist.map(func(r): return r[i]); a.sort()
		return "median %.2f p95 %.2f max %.2f" % [a[a.size() / 2], a[a.size() * 95 / 100], a[-1]]
	print("[fx498] %.0f s, %d samples; draws+shadow %s | fill %s | particles %s" % [t, samples, h.call(0), h.call(1), h.call(2)])
	print("[fx498] tally %s" % [preload("res://scripts/level/fx498/fx498.gd").tally])
	print("[fx498] peak of each | nodes | draws | shadow | particles | fill | looks | samples | effect")
	var ks := eff.keys()
	ks.sort_custom(func(a, b): return eff[a].draws + eff[a].shadow > eff[b].draws + eff[b].shadow)
	for k in ks:
		var e: Dictionary = eff[k]
		print("[fx498] row | %d | %d | %d | %d | %.2f | %d | %d | %s" % [e.nodes, e.draws, e.shadow, e.parts, e.fill, e.looks.size(), e.n, k])
	for f in ["draws", "fill", "parts"]:
		print("[fx498] busiest for %s: %.2f at %.1f s" % [f, peaks[f][0], peaks[f][1]])
		var per: Dictionary = peaks[f][2]
		var pk := per.keys(); pk.sort_custom(func(a, b): return per[a][f] > per[b][f])
		for k in pk.slice(0, 14): print("[fx498]    %.2f  (%d nodes, %d draws, %d shadow, %d particles, %.2f fill) %s" % [per[k][f], per[k].nodes, per[k].draws, per[k].shadow, per[k].parts, per[k].fill, k])
	if is_inside_tree() and OS.get_cmdline_user_args().has("--fx498-quit"): get_tree().quit()
