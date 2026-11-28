extends RefCounted
## The Dock Plaza as the hub (run by areas/w_plaza_hub.gd in final coordinates): two cast-iron district
## fingerposts (art/hub_kit.py -> godot/models/hubkit/*.glb), one inside the welcome arch and one by the north
## gate, each arrow in its district's colour pointing at it, with the name and the distance on both faces and
## a lamp on top. Both stand outside the bot spawn ring (r 9.6 round the fountain), off the painted lanes, the
## vault approach (x 2..11, z 39..43) and the north-gate lane (x -7.6..-4.4); no colliders.
##   --no-plaza-look   leave the plaza as it was

const RL := preload("res://scripts/level/routes/routes_look.gd")
const HB := "res://models/hubkit/"

## [name, final-world target, arrow colour]
const DISTRICTS := [
	["CARGO DOCKS", Vector3(69, 0, 30), "teal"],
	["SIGNAL MAST", Vector3(20, 0, -48), "navy"],
	["ROOF GARDENS", Vector3(-60, 0, -5), "leaf"],
	["TERRACE MARKET", Vector3(-69, 0, 37), "saffron"],
	["JUNKYARD", Vector3(0, 0, 127), "rust"],
	["CRANE YARD", Vector3(0, 0, -137), "plum"],
]
const POSTS := [Vector3(-4.7, 0, 42.4), Vector3(-2.6, 0, 16.8)]

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-plaza-look")

static func build(L: Node3D) -> void:
	if not on() or not L.islands.has("plaza"): return
	var root := Node3D.new(); root.name = "PlazaHub"; L.add_child(root)
	var batches := {}
	var n_labels := 0
	for p in POSTS:
		_add(batches, HB + "hb_post.glb", Transform3D(Basis(), p))
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.76, 0.46); l.light_energy = 0.8; l.omni_range = 5.0
		l.shadow_enabled = false; l.position = p + Vector3(0, 5.0, 0)
		l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; l.distance_fade_length = 10.0
		root.add_child(l); RL.lamps.append(l)
		for i in DISTRICTS.size():
			var d: Array = DISTRICTS[i]
			var to: Vector3 = (d[1] as Vector3) - p
			var yaw := atan2(-to.z, to.x)
			var xf := Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 3.95 - i * 0.44, 0))
			_add(batches, HB + "hb_arrow_%s.glb" % d[2], xf)
			var text := "%s  %dm" % [d[0], int(round(Vector2(to.x, to.z).length() / 5.0) * 5)]
			for side in [1.0, -1.0]:
				var lb := Label3D.new(); lb.text = text; lb.font_size = 34; lb.pixel_size = 0.0042
				lb.modulate = Color(0.13, 0.14, 0.17); lb.outline_size = 0; lb.double_sided = false
				lb.position = xf * Vector3(0.95, 0, 0.042 * side)
				lb.rotation.y = yaw + (0.0 if side > 0 else PI)
				lb.visibility_range_end = 32.0
				root.add_child(lb); n_labels += 1
	for path in batches:
		var xfs: Array = batches[path]
		var mesh: Mesh = RL.kit(path).mesh
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "Hub_" + String(path).get_file().get_basename()
		mi.visibility_range_end = 120.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	print("[plaza-hub] %d fingerposts, %d labels" % [POSTS.size(), n_labels])

static func _add(b: Dictionary, path: String, xf: Transform3D) -> void:
	if not b.has(path): b[path] = []
	b[path].append(xf)
