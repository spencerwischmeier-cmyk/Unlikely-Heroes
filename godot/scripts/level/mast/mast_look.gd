extends Node3D
## The Signal Mast look pass (run by areas/w_mast_look.gd in final coordinates, after the Spread pass): gives
## the mast district a broadcast-station identity with the Mast kit (art/mast_kit.py ->
## godot/models/mastkit/*.glb):
##   - the station office behind the gallery's north rim: studio windows, a striped porch awning, flower
##     boxes, an ON AIR box and flickering neon call letters on the roof
##   - a transformer yard on a pad west of the gallery (transformers, a junction cabinet, cable poles, the
##     line crew's kiosk), cable runs from it to the tower and from the tower to the office roof
##   - an antenna farm north-west of the gallery (a lattice dipole tower, yagi masts, a technicians' kiosk)
##   - a crew kiosk on the east landing where the docks' hook chain drops you
##   - red signal lamps blinking on every antenna, and a "mast" grade in systems/area_mood.gd
## Nothing goes on the dish deck or the relay pylon (the story fights), on the gallery floor or on the walk
## lines (the cableway terminal, the dish rail, the catwalk); nothing has a collider.
##   --no-mast-look   leave the mast as it was

const RL := preload("res://scripts/level/routes/routes_look.gd")
const I656 := preload("res://scripts/level/i656/i656_rec.gd")
const B540 := preload("res://scripts/level/backs540/backs540.gd")     # backs540: cables wound the right way out
const MK := "res://models/mastkit/"

var batches := {}        # path -> Array[Transform3D]
var lamp_pts: Array = [[], []]   # two blink phases
var lamp_lights: Array = []      # [OmniLight3D, phase]
var lamp_mats: Array = []
var neon: Array = []             # [Label3D, base colour, next flicker time]
var cables := SurfaceTool.new()
var n_props := 0
var n_lights := 0
var t := 0.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-mast-look")

static func build(L: Node3D) -> void:
	if not on() or not L.islands.has("gallery"): return
	var t0 := Time.get_ticks_msec()
	var n: Node3D = load("res://scripts/level/mast/mast_look.gd").new()
	n.name = "MastLook"
	L.add_child(n)
	n._build(L)
	print("[mast-look] %d props, %d lights, %d lamps, built in %d ms" % [n.n_props, n.n_lights,
		n.lamp_pts[0].size() + n.lamp_pts[1].size(), Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ helpers
func put(path: String, pos: Vector3, yaw := 0.0, scale := Vector3.ONE) -> Transform3D:
	var full := path if path.begins_with("res://") else MK + path + ".glb"
	var x := Transform3D(Basis(Vector3.UP, yaw).scaled_local(scale), pos)
	if not batches.has(full): batches[full] = []
	batches[full].append(x)
	n_props += 1
	# blinking signal lamps on the kit's lamp_* marks
	var marks: Dictionary = RL.kit(full).marks
	for k in marks:
		if String(k).begins_with("lamp_"):
			lamp(x * (marks[k] as Vector3), (n_props + String(k).length()) % 2)
	return x

func mark(path: String, x: Transform3D, name_: String, fallback := Vector3.ZERO) -> Vector3:
	var marks: Dictionary = RL.kit(MK + path + ".glb").marks
	return x * (marks.get(name_, fallback) as Vector3)

func lamp(p: Vector3, phase: int) -> void:
	lamp_pts[phase].append(p)

func light(pos: Vector3, c: Color, energy := 1.2, rng := 7.0, flicker := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c; l.light_energy = energy; l.omni_range = rng; l.omni_attenuation = 1.3
	l.shadow_enabled = false; l.light_specular = 0.35
	l.distance_fade_enabled = true; l.distance_fade_begin = 50.0; l.distance_fade_length = 12.0
	l.position = pos
	add_child(l)
	if flicker: RL.lamps.append(l)   # route_life.gd flickers these
	n_lights += 1
	return l

func label(text: String, pos: Vector3, yaw: float, size := 64, px := 0.006, c := Color(1, 0.9, 0.62), outline := Color(0.12, 0.08, 0.04)) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px
	l.modulate = c; l.outline_size = 10; l.outline_modulate = outline
	l.position = pos; l.rotation.y = yaw; l.double_sided = false
	l.visibility_range_end = 90.0
	add_child(l)
	return l

## a sagging cable between two points (all cables end up in one mesh)
func cable(a: Vector3, b: Vector3, sag: float, r := 0.05) -> void:
	var n := 14; var sides := 6
	var pts: Array = []
	for i in n + 1:
		var u := float(i) / n
		pts.append(a.lerp(b, u) + Vector3(0, -sag * 4.0 * u * (1.0 - u), 0))
	for i in n:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]
		var d := (p1 - p0).normalized()
		var s := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var u := s.cross(d)
		for k in sides:
			var a0 := TAU * k / sides; var a1 := TAU * (k + 1) / sides
			var o0 := (s * cos(a0) + u * sin(a0)) * r; var o1 := (s * cos(a1) + u * sin(a1)) * r
			for v in ([[p0 + o0, o0], [p1 + o1, o1], [p1 + o0, o0], [p0 + o0, o0], [p0 + o1, o1], [p1 + o1, o1]] if B540.ON
					else [[p0 + o0, o0], [p1 + o0, o0], [p1 + o1, o1], [p0 + o0, o0], [p1 + o1, o1], [p0 + o1, o1]]):
				cables.set_normal((v[1] as Vector3).normalized()); cables.add_vertex(v[0])
	if I656.on():      # i656: a mesh each, so a hit one can twang
		var mi := MeshInstance3D.new(); mi.mesh = cables.commit(); mi.name = "MastCable%d" % get_child_count()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 200.0
		add_child(mi); I656.line(mi, a, b, sag, "cable")
		cables = SurfaceTool.new(); cables.begin(Mesh.PRIMITIVE_TRIANGLES)

func flush() -> void:
	for path in batches:
		var xfs: Array = batches[path]
		var mesh: Mesh = RL.kit(path).mesh
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.set_meta(&"use371_xfs", xfs)   # use371: headless runs can't read instances back
		mi.name = "Mast_" + String(path).get_file().get_basename()
		var big: bool = path.contains("office") or path.contains("pad") or path.contains("tower")
		mi.visibility_range_end = 280.0 if big else 110.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not big and not preload("res://scripts/level/g1029/g1029.gd").casts(path): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		preload("res://scripts/level/look_trim.gd").tune(mi, big)   # phones: shorter, no fade
		preload("res://scripts/level/draw506/draw506.gd").add(mi)   # draw506
	batches.clear()
	# the cables
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color(0.13, 0.15, 0.17); cm.roughness = 0.7
	if I656.on():
		for c in get_children(): if c.has_meta(&"i656"): (c as MeshInstance3D).material_override = cm
	else:
		cables.set_material(cm)
		var cmi := MeshInstance3D.new(); cmi.mesh = cables.commit(); cmi.name = "MastCables"
		if preload("res://scripts/level/mem616/mem616.gd").ON: cables.clear()      # mem616: the mesh has it all now
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cmi.visibility_range_end = 200.0
		add_child(cmi)
	# the signal lamps: two MultiMeshes of glowing beads, blinking in turn
	var sm := SphereMesh.new(); sm.radius = 0.17; sm.height = 0.34; sm.radial_segments = 10; sm.rings = 5
	for ph in 2:
		var pts: Array = lamp_pts[ph]
		if pts.is_empty(): continue
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.22, 0.14); m.emission_enabled = true; m.emission = Color(1.0, 0.2, 0.1)
		m.emission_energy_multiplier = 3.0
		lamp_mats.append(m)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = sm
		mm.instance_count = pts.size()
		for i in pts.size(): mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.name = "MastSignalLamps%d" % ph
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 260.0
		preload("res://scripts/level/lamp531/lamp531.gd").signal_lights(mi, 0.17)   # lamp531
		add_child(mi)

func _process(dt: float) -> void:
	t += dt
	# signal lamps: a slow on/off, the two phases alternating
	for ph in lamp_mats.size():
		var on_ := fmod(t * 0.7 + ph * 0.5, 1.0) < 0.5
		var m: StandardMaterial3D = lamp_mats[ph]
		var e := 3.4 if on_ else 0.25
		m.emission_energy_multiplier = move_toward(m.emission_energy_multiplier, e, dt * 30.0)
		m.albedo_color = Color(1.0, 0.22, 0.14) if on_ else Color(0.35, 0.08, 0.06)
	for l in lamp_lights:
		var on_ := fmod(t * 0.7 + float(l[1]) * 0.5, 1.0) < 0.5
		(l[0] as OmniLight3D).light_energy = 1.6 if on_ else 0.0
	# the neon call letters: steady, with the odd stutter on a letter
	for nl in neon:
		var lb: Label3D = nl[0]
		if t > float(nl[2]):
			nl[2] = t + randf_range(2.0, 9.0)
			nl.append(t + randf_range(0.08, 0.35))   # dark until
		if nl.size() > 3:
			var dark := t < float(nl[3]) and fmod(t * 23.0, 1.0) < 0.6 and not preload("res://scripts/level/a11y495/a11y495.gd").still678()     # i678
			lb.modulate = (nl[1] as Color).darkened(0.75) if dark else nl[1]
			lb.outline_modulate = Color((nl[1] as Color), 0.15 if dark else 0.55)
			if t >= float(nl[3]): nl.resize(3)

# ------------------------------------------------------------------ build
func _build(L: Node3D) -> void:
	cables.begin(Mesh.PRIMITIVE_TRIANGLES)
	var warm := Color(1.0, 0.74, 0.45)
	var mint := Color(0.5, 1.0, 0.85)
	# ---------------- the station office, behind the gallery's north rim (gallery x 11..29, z -57..-39 at 8;
	# the dish rail leaves north at x 16..20, so the office sits east of it)
	var of := put("ms_office", Vector3(26.0, 8.0, -57.7), 0.0)
	_call_letters(of * Vector3(0, 9.05, -0.3))
	label("SKYHARBOR RADIO  1240", of * Vector3(0, 7.45, 0.28), 0.0, 56, 0.0062, Color(1, 0.92, 0.7), Color(0.1, 0.18, 0.22))
	label("ON AIR", of * Vector3(0, 3.95, 0.32), 0.0, 40, 0.005, Color(1, 0.95, 0.9), Color(0.6, 0.05, 0.05))
	light(of * Vector3(0, 3.4, 1.4), warm, 1.1, 7.0)
	var red := light(of * Vector3(0, 4.0, 0.8), Color(1, 0.25, 0.2), 0.6, 3.5, false)
	lamp_lights.append([red, 0])
	# ---------------- the transformer yard, on a pad west of the gallery (clear of the cableway, which comes
	# in from the west at z -47..-53, and the causeway at x -10..-2)
	var yaw_y := PI / 2
	put("ms_yard_pad", Vector3(4.6, 5.0, -41.0), yaw_y)
	put("ms_transformer", Vector3(2.9, 5.0, -43.7), yaw_y)
	put("ms_transformer", Vector3(2.9, 5.0, -38.4), yaw_y)
	put("ms_junction", Vector3(2.4, 5.0, -41.0), yaw_y)
	var p1 := put("ms_insulator_pole", Vector3(7.4, 5.0, -44.6), yaw_y)
	var p2 := put("ms_insulator_pole", Vector3(7.4, 5.0, -37.4), yaw_y)
	var kio := put("ms_kiosk", Vector3(6.6, 5.0, -41.0), yaw_y)
	label("LINE CREW", kio * Vector3(0, 2.95, 0.68), yaw_y, 40, 0.005, Color(1, 0.95, 0.8), Color(0.05, 0.1, 0.2))
	light(kio * Vector3(0, 2.2, 1.4), warm, 0.9, 5.0)
	light(Vector3(4.0, 7.6, -41.0), Color(0.5, 0.95, 1.0), 0.7, 6.0)
	# a cable pole on the gallery's west rim, carrying the yard's lines to the tower
	var gp := put("ms_insulator_pole", Vector3(11.5, 8.0, -41.2), yaw_y)
	for k in ["cable_l", "cable_r"]:
		var a := mark("ms_insulator_pole", p1 if k == "cable_l" else p2, k)
		cable(a, mark("ms_insulator_pole", gp, k), 0.9, 0.045)
	cable(mark("ms_insulator_pole", gp, "cable_l"), Vector3(18.4, 12.4, -46.4), 0.5, 0.06)
	cable(mark("ms_insulator_pole", gp, "cable_r"), Vector3(18.4, 12.0, -46.0), 0.6, 0.06)
	# from the tower to the office roof
	cable(Vector3(21.6, 14.0, -49.6), of * Vector3(-3.8, 9.9, -0.4), 1.2, 0.06)
	cable(Vector3(21.8, 13.4, -49.8), of * Vector3(-1.3, 8.0, -0.4), 1.0, 0.05)
	# ---------------- the antenna farm, north-west of the gallery (clear of the cableway terminal at
	# x 0..11, z -57..-50 and the dish rail at x 12..17)
	put("ms_yard_pad", Vector3(5.0, 6.0, -63.4), 0.0)
	put("ms_dipole_tower", Vector3(3.0, 6.0, -64.6), 0.3)
	put("ms_yagi", Vector3(7.6, 6.0, -64.4), 0.0)
	put("ms_yagi", Vector3(7.4, 6.0, -60.8), 1.4)
	put("ms_cable_drum", Vector3(4.4, 6.0, -60.6), 0.5)
	var k2 := put("ms_kiosk", Vector3(1.6, 6.0, -61.2), 0.5)
	label("TECH 1", k2 * Vector3(0, 2.95, 0.68), 0.5, 40, 0.005, Color(1, 0.95, 0.8), Color(0.05, 0.1, 0.2))
	light(k2 * Vector3(0, 2.2, 1.4), warm, 0.9, 5.0)
	cable(Vector3(3.0, 13.0, -64.6), Vector3(7.6, 9.0, -64.4), 0.5, 0.03)
	cable(Vector3(7.6, 9.0, -64.4), Vector3(7.4, 9.0, -60.8), 0.3, 0.03)
	cable(Vector3(3.0, 6.3, -63.9), Vector3(3.0, 6.0, -61.0), 0.0, 0.05)
	# ---------------- the east landing (x 30..38, z -54..-42 at 3): a crew kiosk in the north-east corner
	var k3 := put("ms_kiosk", Vector3(37.0, 3.0, -50.6), -PI / 2)
	label("MAST CREW  SIGN IN", k3 * Vector3(0, 2.95, 0.68), -PI / 2, 34, 0.0045, Color(1, 0.95, 0.8), Color(0.05, 0.1, 0.2))
	light(k3 * Vector3(0, 2.2, 1.4), warm, 0.9, 5.0)
	put("ms_junction", Vector3(37.4, 3.0, -48.0), -PI / 2)
	put("res://models/dockskit/dk_lantern.glb", Vector3(37.5, 3.0, -44.6), -PI / 2)
	light(Vector3(36.8, 5.78, -44.6), warm, 1.0, 6.0)
	flush()

## the neon call letters on the office roof: one Label3D per letter so each can stutter on its own
func _call_letters(centre: Vector3) -> void:
	var letters := "KHRB"
	var cols := [Color(1.0, 0.35, 0.75), Color(0.35, 0.95, 1.0), Color(1.0, 0.35, 0.75), Color(0.35, 0.95, 1.0)]
	for i in letters.length():
		var lb := label(letters[i], centre + Vector3((i - 1.5) * 1.75, 0, 0), 0.0, 200, 0.008, cols[i], Color(cols[i], 0.55))
		lb.outline_size = 26; lb.shaded = false; lb.visibility_range_end = 240.0
		neon.append([lb, cols[i], randf_range(1.0, 6.0)])
