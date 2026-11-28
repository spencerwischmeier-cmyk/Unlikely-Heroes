extends Node3D
## The Crane Yard look pass (run by areas/w_yard_look.gd in final coordinates, after the Spread pass): Grudd's
## work site around the gate island, Container Row and the lift-bridge approach, with the Yard look kit
## (art/yard_look_kit.py -> godot/models/yardkit/*.glb):
##   - two work pads off the gate island's south corners: a site office made from stacked containers and the
##     crew canteen, with tool carts, cable drums, barrels and hazard barriers
##   - the GRUDD WORKS billboard beside the lift-bridge approach, lit by gooseneck lamps
##   - floodlight towers on lattice footings round the gate and Container Row
##   - joke warning signs and striped barriers on the causeway before the lift bridge
##   - a "yard" grade in systems/area_mood.gd (ahead of the arena's own)
## Nothing goes inside a story fight rect (yard_gate, yard_row, the arena) or on a walk line (the lift bridge,
## the conveyor bridge, the catwalk, the dish rail's landing run); nothing has a collider.
##   --no-yard-look   leave the yard as it was

const RL := preload("res://scripts/level/routes/routes_look.gd")
const YK := "res://models/yardkit/"

var batches := {}
var beacons: Array = []     # [StandardMaterial3D, phase]
var n_props := 0
var n_lights := 0
var t := 0.0

## the fight rects (final coordinates): props never go inside these
const FIGHTS := [Rect2(-18, -111, 36, 14), Rect2(-58, -140, 28, 38), Rect2(-22, -154, 44, 34)]

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-yard-look")

static func build(L: Node3D) -> void:
	if not on() or not L.islands.has("yard_row"): return
	var t0 := Time.get_ticks_msec()
	var n: Node3D = load("res://scripts/level/yard/yard_look.gd").new()
	n.name = "YardLook"
	L.add_child(n)
	n._build(L)
	print("[yard-look] %d props, %d lights, built in %d ms" % [n.n_props, n.n_lights, Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ helpers
func put(path: String, pos: Vector3, yaw := 0.0, scale := Vector3.ONE) -> Transform3D:
	var full := path if path.begins_with("res://") else YK + path + ".glb"
	for r in FIGHTS:
		if (r as Rect2).has_point(Vector2(pos.x, pos.z)): push_warning("[yard-look] %s inside a fight rect at %s" % [path, pos])
	var x := Transform3D(Basis(Vector3.UP, yaw).scaled_local(scale), pos)
	if not batches.has(full): batches[full] = []
	batches[full].append(x)
	n_props += 1
	return x

func light(pos: Vector3, c: Color, energy := 1.2, rng := 7.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = c; l.light_energy = energy; l.omni_range = rng; l.omni_attenuation = 1.3
	l.shadow_enabled = false; l.light_specular = 0.35
	l.distance_fade_enabled = true; l.distance_fade_begin = 50.0; l.distance_fade_length = 12.0
	l.position = pos
	add_child(l)
	n_lights += 1

func label(text: String, pos: Vector3, yaw: float, size := 48, px := 0.005, c := Color(0.1, 0.1, 0.1), outline := 0, oc := Color(0, 0, 0), vis := 40.0) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px
	l.modulate = c; l.outline_size = outline; l.outline_modulate = oc
	l.position = pos; l.rotation.y = yaw; l.double_sided = false
	l.visibility_range_end = vis
	add_child(l)
	return l

func mark(name_: String, x: Transform3D, m: String) -> Vector3:
	var marks: Dictionary = RL.kit(YK + name_ + ".glb").marks
	return x * (marks.get(m, Vector3.ZERO) as Vector3)

func flush() -> void:
	for path in batches:
		var xfs: Array = batches[path]
		var mesh: Mesh = RL.kit(path).mesh
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		mi.name = "Yard_" + String(path).get_file().get_basename()
		var big: bool = path.contains("pad") or path.contains("office") or path.contains("billboard") or path.contains("tower") or path.contains("pylon")
		mi.visibility_range_end = 280.0 if big else 100.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not big: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		preload("res://scripts/level/look_trim.gd").tune(mi, big)   # phones: shorter, no fade
	batches.clear()

func _process(dt: float) -> void:
	t += dt
	for b in beacons:
		var on_ := fmod(t * 0.8 + float(b[1]), 1.0) < 0.35
		(b[0] as StandardMaterial3D).emission_energy_multiplier = 4.0 if on_ else 0.3

## a floodlight tower standing on a lattice footing that drops into the clouds; aimed by yaw
func flood(pos: Vector3, yaw: float) -> void:
	var h := pos.y + 30.0
	put("res://models/routes/rt_cable_pylon.glb", Vector3(pos.x, -30.0, pos.z), 0.0, Vector3(2.4, (h - 0.3) / 8.0, 2.4))
	var x := put("yd_flood_tower", pos, yaw)
	light(mark("yd_flood_tower", x, "light_0") + Basis(Vector3.UP, yaw) * Vector3(0, -3.0, 4.0), Color(1.0, 0.92, 0.76), 1.6, 18.0)
	# an amber beacon on top
	var s := SphereMesh.new(); s.radius = 0.16; s.height = 0.32; s.radial_segments = 8; s.rings = 4
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.6, 0.15); m.emission_enabled = true; m.emission = Color(1.0, 0.55, 0.1)
	var mi := MeshInstance3D.new(); mi.mesh = s; mi.material_override = m; mi.position = mark("yd_flood_tower", x, "lamp_0")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 220.0
	add_child(mi)
	beacons.append([m, randf()])

func warn_sign(pos: Vector3, yaw: float, text: String) -> void:
	var x := put("yd_warn_sign", pos, yaw)
	label(text, mark("yd_warn_sign", x, "sign"), yaw, 30, 0.0042, Color(0.1, 0.09, 0.08), 0, Color(0, 0, 0), 30.0)

# ------------------------------------------------------------------ build
func _build(L: Node3D) -> void:
	var warm := Color(1.0, 0.76, 0.48)
	# ---------------- the site office pad, off the gate island's south-east corner (the east exit to the pen
	# runs along z -103..-105 and the dish rail lands west of it, so the pad sits north of both)
	var so_pad := Vector3(24.6, 0.0, -94.6)
	put("yd_pad", so_pad, 0.0)
	var off := put("yd_site_office", so_pad + Vector3(0.4, 0, -1.4), 0.0)
	label("SITE OFFICE\nKNOCK LOUDER", mark("yd_site_office", off, "sign"), 0.0, 30, 0.0045, Color(1, 0.82, 0.3), 6, Color(0.05, 0.04, 0.03), 60.0)
	light(mark("yd_site_office", off, "light_0"), warm, 1.0, 7.0)
	put("yd_tool_cart", so_pad + Vector3(-3.2, 0, 2.0), 0.4)
	put("res://models/mastkit/ms_cable_drum.glb", so_pad + Vector3(3.2, 0, 2.2), -0.6)
	put("res://models/dockskit/dk_barrels.glb", so_pad + Vector3(3.6, 0, -2.4), 0.8)
	for i in 3: put("yd_barrier", so_pad + Vector3(-2.6 + i * 2.2, 0, 3.15), 0.0)
	warn_sign(so_pad + Vector3(-4.1, 0, 2.9), 0.25, "HARD HATS REQUIRED\nHEROES: DON'T BOTHER")
	# ---------------- the canteen pad, off the south-west corner (clear of the conveyor bridge at z -106..-102)
	var cn_pad := Vector3(-24.6, 0.0, -94.2)
	put("yd_pad", cn_pad, 0.0)
	var cn := put("yd_canteen", cn_pad + Vector3(-0.2, 0, -1.4), 0.0)
	label("TODAY: BOLT SOUP\nTOMORROW: BOLT SOUP", mark("yd_canteen", cn, "sign"), 0.0, 24, 0.0042, Color(0.95, 0.95, 0.85), 4, Color(0, 0, 0), 30.0)
	label("GRUDD'S GRUB", cn * Vector3(-1.0, 3.0, 1.3), 0.0, 40, 0.0055, Color(0.12, 0.08, 0.05), 0, Color(0, 0, 0), 60.0)
	light(mark("yd_canteen", cn, "light_0"), warm, 1.0, 6.0)
	put("res://models/dockskit/dk_crates_b.glb", cn_pad + Vector3(3.3, 0, 1.8), 0.3)
	put("yd_tool_cart", cn_pad + Vector3(-3.4, 0, 2.2), -0.3)
	for i in 2: put("yd_barrier", cn_pad + Vector3(-1.2 + i * 2.2, 0, 3.15), 0.0)
	warn_sign(cn_pad + Vector3(4.0, 0, 2.9), -0.2, "CAUTION\nFOREMAN MAY SHOUT")
	# ---------------- the GRUDD WORKS billboard, west of the lift-bridge approach, facing the way in
	var bb := put("yd_billboard", Vector3(-19.0, 0.0, -84.0), 0.35)
	label("GRUDD WORKS", mark("yd_billboard", bb, "sign"), 0.35, 130, 0.009, Color(1, 0.8, 0.25), 20, Color(0.05, 0.04, 0.03), 260.0)
	label("WE LIFT.  YOU WATCH.", bb * Vector3(1.1, 6.2, 0.02), 0.35, 90, 0.009, Color(1, 0.96, 0.88), 14, Color(0.05, 0.04, 0.03), 260.0)
	light(mark("yd_billboard", bb, "light_0"), Color(1.0, 0.92, 0.75), 1.6, 12.0)
	# ---------------- floodlight towers round the gate and the Row, on footings in the clouds
	flood(Vector3(-21.0, 0.0, -112.5), PI * 0.75)     # between the gate, the conveyor and the arena
	flood(Vector3(21.0, 0.0, -112.5), -PI * 0.75)
	flood(Vector3(-61.5, 0.0, -104.0), -PI * 0.7)     # Container Row's outer corners
	flood(Vector3(-61.5, 0.0, -137.0), -PI * 0.3)
	# ---------------- the causeway before the lift bridge (x -10..-2, z -74..-66): signs and barriers on the rims
	warn_sign(Vector3(-9.6, 0.0, -66.6), 0.3, "FALLING OBJECTS\nMOSTLY HEROES")
	warn_sign(Vector3(-2.4, 0.0, -66.6), -0.3, "THIS WAY TO\nTHE BIG ONE")
	put("yd_barrier", Vector3(-9.7, 0.0, -70.0), PI / 2)
	put("yd_barrier", Vector3(-2.3, 0.0, -70.0), PI / 2)
	flush()
