extends Node3D
## The Cargo Docks look pass (run by areas/w_docks_look.gd in final coordinates, after the Spread pass): brings
## Piers A, B and C up to the market and the gardens with the Docks kit (art/docks_kit.py ->
## godot/models/dockskit/*.glb):
##   - Pier A (the docks plaza): a row of warehouse fronts behind the south railing (striped awnings, lit
##     windows, signboards, flower boxes), a little sky-fish market (stall, branded crates, barrels, net rack),
##     harbour lanterns and bunting framing the gangway, bollards with rope coils, an airship mooring post
##   - three dockside cranes with character on lattice footings in the gaps between the piers, slowly slewing
##   - Pier B and Pier C: crates, lanterns, mooring posts, bollards, a fish stall and a net rack at the edges
##   - a "docks" grade in systems/area_mood.gd
## Everything stays off the walk lines (the gangway corridor, the rail ends, the hook run) and has no collider.
##   --no-docks-look   leave the docks as they were

const G1026 := preload("res://scripts/level/g1026/g1026.gd")   # g1026: signs that need no posts
const G1140 := preload("res://scripts/level/g1140/g1140.gd")   # g1140: the flags hang on a cord (PC)
const RL := preload("res://scripts/level/routes/routes_look.gd")
const Device := preload("res://scripts/device.gd")
const DK := "res://models/dockskit/"

var batches := {}        # path -> Array[Transform3D]
var cranes: Array = []   # [node, base yaw, amplitude, period, phase]
var blimps: Array = []   # [node, rope, home, post head, base yaw, phase]
var n_props := 0
var n_lights := 0
var t := 0.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-docks-look")

static func build(L: Node3D) -> void:
	if not on() or not L.islands.has("pier_a"): return
	var t0 := Time.get_ticks_msec()
	var n: Node3D = load("res://scripts/level/docks/docks_look.gd").new()
	n.name = "DocksLook"
	L.add_child(n)
	n._build(L)
	print("[docks-look] %d props, %d lights, built in %d ms" % [n.n_props, n.n_lights, Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ helpers
func put(path: String, pos: Vector3, yaw := 0.0, scale := Vector3.ONE) -> Transform3D:
	var full := path if path.begins_with("res://") else DK + path + ".glb"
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
	RL.lamps.append(l)   # route_life.gd flickers these too
	n_lights += 1

func label(text: String, pos: Vector3, yaw: float, size := 64, px := 0.006, c := Color(1, 0.9, 0.62), outline := Color(0.12, 0.08, 0.04)) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px
	l.modulate = c; l.outline_size = 10; l.outline_modulate = outline
	l.position = pos; l.rotation.y = yaw; l.double_sided = false
	l.visibility_range_end = 90.0
	add_child(l)
	return l

func flush() -> void:
	for path in batches:
		var xfs: Array = batches[path]
		var mesh: Mesh = preload("res://scripts/level/stall584/stall584.gd").kit(RL, path)   # stall584
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.set_meta(&"use371_xfs", xfs)   # use371: headless runs can't read instances back
		mi.name = "Docks_" + String(path).get_file().get_basename()
		var big: bool = path.contains("wh_front") or path.contains("pylon")
		mi.visibility_range_end = 280.0 if big else 90.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not big and not path.contains("stall"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		preload("res://scripts/level/look_trim.gd").tune(mi, big)   # phones: shorter, no fade
		preload("res://scripts/level/draw506/draw506.gd").add(mi)   # draw506
	batches.clear()

## a crane on a lattice footing dropping into the clouds; the crane itself turns slowly (its own node)
func crane(pos: Vector3, yaw: float, amp: float, period: float, plate: String) -> void:
	var h := pos.y + 30.0
	put("res://models/routes/rt_cable_pylon.glb", Vector3(pos.x, -30.0, pos.z), 0.0, Vector3(3.6, (h - 0.6) / 8.0, 3.6))
	var mesh: Mesh = RL.kit(DK + "dk_crane.glb").mesh
	if mesh == null: return
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.name = "DockCrane"
	mi.position = pos; mi.rotation.y = yaw
	mi.visibility_range_end = 300.0
	add_child(mi)
	var lb := Label3D.new(); lb.text = plate; lb.font_size = 48; lb.pixel_size = 0.006
	lb.modulate = Color(1, 0.9, 0.6); lb.outline_size = 8; lb.outline_modulate = Color(0.05, 0.08, 0.15)
	lb.position = Vector3(0.3, 6.15, 1.3); lb.visibility_range_end = 80.0
	mi.add_child(lb)
	n_props += 1
	cranes.append([mi, yaw, amp, period, randf() * TAU])

func blimp(home: Vector3, post: Vector3) -> void:
	var mesh: Mesh = preload("res://scripts/level/stall584/stall584.gd").kit(RL, DK + "dk_blimp.glb")   # stall584
	if mesh == null: return
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.name = "MooredBlimp"; mi.position = home
	var d := post - home
	var yaw := atan2(-d.x, -d.z)
	mi.rotation.y = yaw; mi.visibility_range_end = 300.0
	add_child(mi)
	var rope := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.035; cm.bottom_radius = 0.035; cm.height = 1.0; cm.radial_segments = 5; cm.rings = 1
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.79, 0.66, 0.45); rm.roughness = 0.9
	cm.material = rm; rope.mesh = cm; rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rope)
	n_props += 2
	blimps.append([mi, rope, home, post, yaw, randf() * TAU])

const O775 := preload("res://scripts/level/o775/o775.gd")     # o775: idle work left out
const Rest736 := preload("res://scripts/level/o736/rest736.gd")
var _r_blimps: Rest736
var _r_cranes: Rest736

func _process(dt: float) -> void:
	t += dt
	if not O775.ON: _pose_blimps(dt); _pose_cranes(dt); return
	if _r_blimps == null:
		_r_blimps = Rest736.new(self, "dock blimps", _pose_blimps, func(): return blimps.map(func(b): return b[0]) + blimps.map(func(b): return b[1]), Vector3(1.5, 1.5, 1.5))
		_r_cranes = Rest736.new(self, "dock cranes", _pose_cranes, func(): return cranes.map(func(c): return c[0]), Vector3(20, 1, 20))
	_r_blimps.run(dt); _r_cranes.run(dt)

func _pose_blimps(_dt: float) -> void:
	for b in blimps:
		var mi: Node3D = b[0]; var rope: Node3D = b[1]
		var ph: float = b[5]
		mi.position = (b[2] as Vector3) + Vector3(sin(t * 0.31 + ph) * 0.4, sin(t * 0.53 + ph) * 0.5, cos(t * 0.27 + ph) * 0.4)
		mi.rotation = Vector3(sin(t * 0.4 + ph) * 0.03, float(b[4]) + sin(t * 0.21 + ph) * 0.12, sin(t * 0.47 + ph) * 0.04)
		# the line from the post's ring to the blimp's nose
		var nose := mi.global_transform * Vector3(0, 0, -4.3)
		var a: Vector3 = b[3]
		rope.global_position = (a + nose) * 0.5
		var ln := a.distance_to(nose)
		var up := (nose - a).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		rope.global_basis = Basis(side, up, side.cross(up)).orthonormalized().scaled_local(Vector3(1, ln, 1))

func _pose_cranes(_dt: float) -> void:
	for c in cranes:
		var mi: Node3D = c[0]
		# slew out, hold, slew back: a smoothed sine reads like a driver at work
		var s := sin(t * TAU / float(c[3]) + float(c[4]))
		mi.rotation.y = float(c[1]) + float(c[2]) * s * (1.5 - 0.5 * s * s)

# ------------------------------------------------------------------ build
func _build(L: Node3D) -> void:
	var warm := Color(1.0, 0.72, 0.42)
	# ---------------- Pier A, the docks plaza (x 58..80, z 16..44; the gangway corridor runs along z 26..34,
	# the rail start north at x 70..78, the east bridge at z 27.5..32.5)
	# warehouse fronts behind the south railing, facing the plaza
	# dock180: both fronts built up to a believable size (Gullwing x1.3 over the west end, Nimbus x1.25 tall and deep over the
	# east end and out over the gap to Pier D) and moved off the boarding steps (x 72.9..75.1), so the off-world shuttle's
	# bridge and hull no longer stand inside one of them (evac.gd holds the shuttle 3.5 m further out for the deeper fronts)
	var d180 := not OS.get_cmdline_user_args().has("--no-dock180")
	for w in [[Vector3(63.2, 0, 44.9), "dk_wh_front_a", "GULLWING FREIGHT CO.", Vector3(65.2, 0, 44.9), Vector3(1.3, 1.3, 1.3)],
			[Vector3(74.4, 0, 44.9), "dk_wh_front_b", "NIMBUS COLD STORE", Vector3(80.75, 0, 44.9), Vector3(0.97, 1.25, 1.3)]]:
		var x := put(w[1], w[3] if d180 else w[0], PI, w[4] if d180 else Vector3.ONE)
		label(w[2], x * Vector3(-2.2, 5.6, 0.2), PI, 64, 0.0058)
		light(x * Vector3(-2.2, 6.0, 1.0), warm, 1.0, 7.0)
	# the sky-fish market in the south-east corner, facing the corridor
	var fs := put("dk_fish_stall", Vector3(69.6, 0, 41.6), PI)
	G1026.held(label("SKY FISH  FRESH", fs * Vector3(-0.6, 1.75, 0.52), PI, 40, 0.0045, Color(1, 0.95, 0.8)))
	light(fs * Vector3(0, 2.0, 0.4), warm, 0.8, 5.0)
	if not d180:   # dock180: the boarding corner was very cluttered: the spare crates, barrels (beside the steps) and baskets are gone
		put("dk_crates_a", Vector3(66.4, 0, 42.4), 0.3)
		put("dk_barrels", Vector3(72.6, 0, 42.6), -0.4)
	put("dk_net_rack", Vector3(61.0, 0, 42.8), PI)
	if not d180: put("res://models/market/mk_baskets.glb", Vector3(67.6, 0, 40.4), 0.6)
	# lanterns flanking the gangway corridor at both ends, bunting strung between them
	for l in [[Vector3(58.7, 0, 24.7), -PI / 2], [Vector3(58.7, 0, 35.3), PI / 2], [Vector3(79.3, 0, 26.5), -PI / 2], [Vector3(79.3, 0, 33.5), PI / 2]]:
		var x := put("dk_lantern", l[0], l[1])
		light(x * Vector3(0.7, 2.78, 0), warm, 1.0, 6.5)
	_bunting(Vector3(58.7, 3.25, 24.9), Vector3(58.7, 3.25, 35.1), 0.5)
	_bunting(Vector3(79.3, 3.25, 26.7), Vector3(79.3, 3.25, 33.3), 0.45)
	# bollards with rope along the north edge and the east edge, a mooring post on the north-east corner
	for b in [[Vector3(60.6, 0, 16.6), 0.2], [Vector3(66.0, 0, 16.6), 1.3], [Vector3(79.4, 0, 36.8), 2.0], [Vector3(79.4, 0, 21.0), -0.6]]:
		put("dk_bollard", b[0], b[1])
	put("dk_mooring_post", Vector3(79.2, 0, 18.8), PI)
	# ---------------- Pier B (x 80..96, z -16..0, deck at 4; rail in at (85, -2.5), out at (90, -15))
	# i976: this pile stood inside the fuel tank (Spread put the tank there); its planks and labels stuck out under it
	if preload("res://scripts/device.gd").phone() or OS.get_cmdline_user_args().has("--no-i976"): put("dk_crates_b", Vector3(94.6, 4, -9.8), -PI / 2)
	put("dk_mooring_post", Vector3(95.3, 4, -13.6), -PI / 2)
	for l in [[Vector3(80.6, 4, -15.4), PI / 4], [Vector3(95.4, 4, -0.6), -3 * PI / 4]]:
		var x := put("dk_lantern", l[0], l[1])
		light(x * Vector3(0.7, 2.78, 0), warm, 1.0, 6.0)
	put("dk_bollard", Vector3(86.0, 4, -15.5), 0.7)
	# ---------------- Pier C (x 90..106, z -46..-30, deck at 6; rail in at (95, -32), the hook run leaves west
	# along z -36, the generator at (100, -31), the turbine at (103, -43))
	var fc := put("dk_fish_stall", Vector3(104.4, 6, -36.6), -PI / 2)
	G1026.held(label("SKY FISH", fc * Vector3(-0.6, 1.75, 0.52), -PI / 2, 40, 0.0045, Color(1, 0.95, 0.8)))
	light(fc * Vector3(0, 2.0, 0.4), warm, 0.8, 5.0)
	put("dk_crates_a", Vector3(104.6, 6, -33.4), -PI / 2)
	put("dk_net_rack", Vector3(96.6, 6, -45.4), 0.0)
	put("dk_barrels", Vector3(93.4, 6, -45.0), 0.5)
	put("dk_mooring_post", Vector3(105.4, 6, -40.2), -PI / 2)
	for b in [[Vector3(105.4, 6, -44.6), 0.4], [Vector3(100.6, 6, -45.6), 1.1]]:
		put("dk_bollard", b[0], b[1])
	var lc := put("dk_lantern", Vector3(90.6, 6, -31.0), -PI / 4)
	light(lc * Vector3(0.7, 2.78, 0), warm, 1.0, 6.0)
	# a freight shed along the back (north) edge, facing the pier, and lanterns at the east corners
	var shed := put("dk_wh_front_a", Vector3(100.4, 6, -46.9), 0.0)
	label("PIER C  SKY FREIGHT", shed * Vector3(-2.2, 5.6, 0.2), 0.0, 60, 0.0058)
	light(shed * Vector3(-2.2, 6.0, 1.0), warm, 1.0, 7.0)
	for l in [[Vector3(105.5, 6, -31.0), -3 * PI / 4], [Vector3(105.6, 6, -45.6), 3 * PI / 4]]:
		var x := put("dk_lantern", l[0], l[1])
		light(x * Vector3(0.7, 2.78, 0), warm, 1.0, 6.0)
	put("dk_crates_b", Vector3(91.2, 6, -44.6), 0.9)
	put("dk_barrels", Vector3(105.0, 6, -42.6), 1.7)
	put("res://models/market/mk_baskets.glb", Vector3(104.8, 6, -34.6), 2.0)
	_bunting(Vector3(105.5, 9.2, -31.2), Vector3(105.6, 9.2, -38.6), 0.5)
	# ---------------- the cranes, between the piers
	crane(Vector3(83.0, 0.0 if OS.get_cmdline_user_args().has("--no-docks105") else 9.0, 41.0), PI - 0.5, 0.4, 46.0, "OLD MAGGIE")   # docks105: raised so its dark machinery house is above the fight camera   # over Pier A, clear of the warehouse roofs
	crane(Vector3(99.0, 4.0, -13.0), 0.0, 0.6, 52.0, "BERTHA")         # east of Pier B
	crane(Vector3(88.0, 6.0, -49.5), PI / 2, 0.5, 40.0, "GRUMPY GULL")  # south of Pier C, swinging out to sea
	# little cargo blimps riding at the mooring posts (over the canyon's stacks / out over the clouds)
	blimp(Vector3(85.5, 11.5, 18.0), Vector3(79.2, 6.5, 18.8))
	blimp(Vector3(111.5, 15.0, -40.5), Vector3(105.4, 12.5, -40.2))
	flush()

## pennants on a sagging line (the routes kit's pennants; route_life sways them)
func _bunting(a: Vector3, b: Vector3, sag: float) -> void:
	var names := ["rt_pennant_a", "rt_pennant_b", "rt_pennant_c"]
	var n := int(a.distance_to(b) / 0.55)
	var d := b - a
	var corded: bool = G1140.on("flags")
	if corded: add_child(G1140.cord(a, b, sag))
	for i in n:
		var u := (i + 0.5) / n
		var p := a.lerp(b, u) + Vector3(0, -sag * 4.0 * u * (1.0 - u), 0)
		put("res://models/routes/" + names[i % 3] + ".glb", p, atan2(-d.z, d.x))
		if corded: G1140.along(batches["res://models/routes/" + names[i % 3] + ".glb"], d, sag, u)
