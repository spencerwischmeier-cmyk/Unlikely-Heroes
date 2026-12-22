extends Node
## a11y495: flash census (`--a11y495-log[=<secs>]`, any run; `--set-flashing=1` for REDUCED). Every drawn frame it reads the
## brightness of every glowing or unshaded StandardMaterial3D and every light within NEAR m of the camera, and whether
## its node shows. One flash = a rise of STEP (and 15 % of the source's level) followed by a fall of the same size.
## At the end: every source with more than LIMIT flashes in any one second (the photosensitivity guideline is 3), worst first.
const NEAR := 45.0
const STEP := 0.3
const LIMIT := 3
var secs := 0.0
var t := 0.0
var scan_t := 0.0
var src := {}            # id -> { ref, nodes, name, lo, hi, up, edges, max, amp }
var done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y495-log="): secs = a.substr(14).to_float()

func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _scan() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var o := cam.global_position
	for k in src: (src[k] as Dictionary).nodes = []
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		if n is DirectionalLight3D or o.distance_to(n.global_position) > NEAR: continue
		_add(n, n, "light")
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if g.is_queued_for_deletion() or o.distance_to(g.global_position) > NEAR: continue
		var mats: Array = [g.material_override]
		if g is MeshInstance3D and g.material_override == null and g.mesh:
			for i in g.mesh.get_surface_count(): mats.append(g.get_active_material(i))
		for m in mats:
			if m is StandardMaterial3D and (m.emission_enabled or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): _add(m, g, "mat")

func _add(r: Object, n: Node3D, kind: String) -> void:
	var id := r.get_instance_id()
	if not src.has(id):
		src[id] = { ref = weakref(r), nodes = [], name = "%s %s" % [kind, str(n.get_path()).replace("/root/", "")], lo = 0.0, hi = 0.0, up = false, edges = [], max = 0, amp = 0.0, first = true, info = "" }
		var q: Node = n        # the nearest script above it says whose it is
		while q and q.get_script() == null: q = q.get_parent()
		if q: src[id].name += "  [%s]" % String(q.get_script().resource_path).get_file()
	(src[id].nodes as Array).append(weakref(n))

func _value(s: Dictionary, r: Object) -> float:
	var shown := false
	for w in s.nodes:
		var n = w.get_ref()
		if n and n.is_inside_tree() and n.is_visible_in_tree(): shown = true; break
	if not shown: return 0.0
	if r is Light3D: return r.light_energy * _lum(r.light_color)
	var m := r as StandardMaterial3D
	var v := 0.0
	if m.emission_enabled: v += minf(m.emission_energy_multiplier, 16.0) * _lum(m.emission)
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: v += _lum(m.albedo_color) * (m.albedo_color.a if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 1.0)
	return v

func _process(dt: float) -> void:
	if done or get_tree().paused: return
	t += dt; scan_t -= dt
	if scan_t <= 0.0: scan_t = 0.5; _scan()
	for id in src.keys():
		var s: Dictionary = src[id]
		if (s.nodes as Array).is_empty(): continue
		var r: Object = s.ref.get_ref()
		if r == null: continue
		var v := _value(s, r)
		if s.first: s.first = false; s.lo = v; s.hi = v; continue
		var need := maxf(STEP, 0.15 * float(s.hi))
		if s.up:
			s.hi = maxf(s.hi, v)
			if float(s.hi) - v >= need:       # up and down again: one flash
				s.up = false; s.amp = maxf(s.amp, float(s.hi) - float(s.lo)); s.lo = v
				(s.edges as Array).append(t)
				if (s.edges as Array).size() > 1: s.info = "#%s e%.1f..%.1f at %.1f s" % [(r.emission if r is StandardMaterial3D and r.emission_enabled else (r.albedo_color if r is StandardMaterial3D else r.light_color)).to_html(false), s.lo, s.hi, t]
				s.edges = (s.edges as Array).filter(func(x): return t - x < 1.0)
				s.max = maxi(s.max, (s.edges as Array).size())
		else:
			s.lo = minf(s.lo, v)
			if v - float(s.lo) >= maxf(STEP, 0.15 * v): s.up = true; s.hi = v
	if secs > 0.0 and t >= secs: _report(); get_tree().quit()

func _exit_tree() -> void:
	_report()

func _report() -> void:
	if done: return
	done = true
	var by := {}         # name without its numbers -> the worst of its copies
	var rx := RegEx.create_from_string("@?[0-9]+")
	for id in src:
		var s: Dictionary = src[id]
		if int(s.max) <= LIMIT: continue
		var k := rx.sub(s.name, "#", true)
		if not by.has(k): by[k] = [0, 0.0, 0, ""]
		by[k] = [maxi(by[k][0], s.max), maxf(by[k][1], s.amp), by[k][2] + 1, s.info if int(s.max) >= int(by[k][0]) else by[k][3]]
	var ks: Array = by.keys()
	ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	print("[a11y495] flashing %s, %.0f s, %d sources watched, %d kinds over %d flashes in a second" % ["REDUCED" if Game.calm() else "ON", t, src.size(), ks.size(), LIMIT])
	for k in ks: print("[a11y495]   %d/s  size %.2f  x%d  %s  %s" % [by[k][0], by[k][1], by[k][2], k, by[k][3]])
