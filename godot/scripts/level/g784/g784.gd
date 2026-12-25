extends RefCounted
## g784 (`--no-g784` leaves it out; PC and the dome hero only): Vesk's hand and his four guns up close.
##  - grip: the gauntlet hangs beside the gun, palm down, so the pistol grip under the gun was held by nobody. It gives way
##    to a side handle that runs out of the gun's underside through the hollow of his fingers.
##  - fingers: the Thump Lobber's drum and the Seeker Hive's pod started behind his fingertips; both guns sit further forward.
##  - Scatter Bloom: the shell's corners broke through the white drum in a ragged line; drum and shells sit in front of the shell.
##  - Thump Lobber: the light in the bore lay in the same plane as the barrel's end and flickered; it stands just in front.
##  - Arc Lancer: the two prongs floated off the barrel; a brass collar carries them.
##  - Arc Lancer from level 2: the two extra glow rings hung over the hand; they go round the barrel, between the coils.
##  - glowing parts keep their level colour and brightness steps, but darken toward their edges, so a coil reads as round.
## The hand sits at the same place in the gun's frame in every pose (gunpose417's socket), measured by g784_bench --measure.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g784") and preload("res://scripts/device.gd").tier() == "pc"
const G1061 := preload("res://scripts/level/g1061/g1061.gd")
const GLOW := preload("res://shaders/g784_glow.gdshader")
const FORWARD := { thump_lobber = 0.13, seeker_hive = 0.15 }      # m; both muzzles stay behind the Arc Lancer's
const SUIT := 1.35                             # the dome hero's guns are drawn this much larger (player.gd)
const HAND := Vector3(0.0, -0.137, 0.165)      # the handle's axis in the gun's frame, metres: under the palm, behind the fingertips
const DRUM_OUT := 0.1                          # model units

const SHELL_GLOW := 3.2

static var _handle: ArrayMesh
static var _mount: ArrayMesh
static var _ring: ArrayMesh
static var _arm: ArrayMesh

## Call once per gun, after gun506 has painted it.
static func finish(holder: Node3D, gun: Node3D, id: String) -> void:
	if not ON: return
	if _handle == null: _build()
	var grip := gun.find_child("grip", true, false) as MeshInstance3D
	var guard := gun.find_child("trigger_guard", true, false) as MeshInstance3D
	if grip == null or guard == null: return
	var hand := Node3D.new(); hand.name = "g784_hand"; hand.position = HAND; holder.add_child(hand)
	_part(hand, "g784_handle", _handle, _paint(grip))
	_part(hand, "g784_mount", _mount, _paint(guard))
	for old: Node3D in [grip, guard]: old.get_parent().remove_child(old); old.free()
	gun.position.z = FORWARD.get(id, 0.0)
	G1061.finish(gun, id)      # g1061: a solid horn, a straight pod, round drums
	match id:
		"scatter_bloom":
			for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
				if mi.name == "drum" or String(mi.name).begins_with("shell_"): mi.position.z += DRUM_OUT
				if String(mi.name).begins_with("shell_"):      # lit at every level, but player._weapon_look only paints them at level 5
					var was := mi.get_active_material(0) as StandardMaterial3D
					if was: mi.set_surface_override_material(0, glow(was.emission, SHELL_GLOW))
		"thump_lobber":
			(gun.find_child("lip_glow", true, false) as Node3D).position.z += 0.012
		"arc_lancer":
			var brass := _paint(gun.find_child("prong_1", true, false))
			var at := Vector3(0, 0.02, 0.535)
			_part(gun, "g784_ring", _ring, brass, Transform3D(Basis(Vector3.UP, -PI / 2), at))
			_part(gun, "g784_arm_r", _arm, brass, Transform3D(Basis.IDENTITY, at))
			_part(gun, "g784_arm_l", _arm, brass, Transform3D(Basis(Vector3.UP, PI), at))

## A gun grows with its level; the hand doesn't, so the handle keeps its size and place.
static func fit(holder: Node3D) -> void:
	var hand := holder.get_node_or_null("g784_hand") as Node3D
	if hand == null: return
	var k: float = 1.0 / float(holder.get_meta("scale", 1.0))
	hand.scale = Vector3.ONE * k; hand.position = HAND * k

## Where the extra rings of an upgraded Arc Lancer go (they hung over the hand, beside the gun).
static func coils(holder: Node3D) -> Transform3D:
	return holder.global_transform.scaled_local(Vector3.ONE * 1.2)

## g840: the upgrade screen floats its own copy of the gun and still showed the old grip, the loose prongs and the drum behind the
## shell. It gets the same parts, in a frame that can be turned and scaled as one; the Arc Lancer's extra rings are in it too.
static func copy(gun: Node3D, id: String) -> Node3D:
	if not ON or OS.get_cmdline_user_args().has("--no-g840") or not preload("res://scripts/hero_pick.gd").dome(): return gun
	var holder := Node3D.new(); holder.add_child(gun)
	finish(holder, gun, id); gun.scale = Vector3.ONE * SUIT
	if id == "arc_lancer":
		var ring := TorusMesh.new(); ring.inner_radius = 0.06; ring.outer_radius = 0.085; ring.rings = 32; ring.ring_segments = 12
		for i in 2:      # player.gd's lancer_fx, where coils() puts it
			_part(holder, "g784_coil_%d" % i, ring, null, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.02, 0.3 + i * 0.16)).scaled(Vector3.ONE * 1.2))
	return holder

## the copy at a level, `size` times as large: the handle stays, the rings come with level 2
static func copy_look(holder: Node3D, c: Color, level: int, size: float) -> void:
	holder.set_meta("scale", size); fit(holder)
	for i in 2:
		var ring := holder.get_node_or_null("g784_coil_%d" % i) as MeshInstance3D
		if ring: ring.visible = level >= 2; ring.material_override = glow(c, 1.5 + level)

static func glow(c: Color, energy: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = GLOW
	m.set_shader_parameter("tint", c); m.set_shader_parameter("energy", energy)
	return m

static func _paint(mi: MeshInstance3D) -> Material: return mi.get_active_material(0)

static func _part(to: Node3D, n: String, mesh: Mesh, mat: Material, t := Transform3D.IDENTITY) -> void:
	var mi := MeshInstance3D.new(); mi.name = n; mi.mesh = mesh; mi.material_override = mat; mi.transform = t; to.add_child(mi)

static func _build() -> void:
	var rows := [[0.095, 0.024]]
	for i in 33:                                       # four soft swells for the fingers, then a knob
		var u := i / 32.0
		rows.append([0.1 + 0.19 * u, 0.0295 - 0.0032 * cos(u * TAU * 4.0)])
	rows.append_array([[0.293, 0.033], [0.297, 0.036], [0.308, 0.037], [0.315, 0.034], [0.319, 0.026]])
	_handle = _solid(rows, 2.0, 1.0, 20)
	_mount = _solid([[-0.06, 0.03], [-0.054, 0.04], [-0.045, 0.045], [0.09, 0.045], [0.099, 0.042], [0.105, 0.034]], 5.0, 1.15, 32)
	_ring = _solid([[-0.016, 0.056], [-0.013, 0.064], [-0.008, 0.067], [0.008, 0.067], [0.013, 0.064], [0.016, 0.056]], 2.0, 1.0, 24)
	_arm = _solid([[0.05, 0.013], [0.094, 0.013], [0.1, 0.01]], 5.0, 1.0, 16)

## g1116 (`--no-g1116` = as before): _sweep winds every triangle the wrong way round for its normals, so the near side was left out and
## one looked into the handle, the mount, the brass ring and the arm at the inside of their far walls. Turned here, not in _sweep.
static func _solid(rows: Array, power: float, deep: float, sides: int) -> ArrayMesh:
	var m := _sweep(rows, power, deep, sides)
	if OS.get_cmdline_user_args().has("--no-g1116"): return m
	var a := m.surface_get_arrays(0); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3): var q := ix[i]; ix[i] = ix[i + 1]; ix[i + 1] = q
	a[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

## A closed solid along x: rows of [x, radius]; the cross-section is a circle at power 2 and a rounded square above it, `deep` times
## as long in z as in y. Positions and normals only, the same layout as the gun models.
static func _sweep(rows: Array, power: float, deep: float, sides: int) -> ArrayMesh:
	var v := PackedVector3Array(); var nm := PackedVector3Array(); var ix := PackedInt32Array()
	var ring := PackedVector2Array(); var out := PackedVector2Array()
	for s in sides:
		var a := TAU * s / sides; var c := cos(a); var d := sin(a)
		var p := Vector2(signf(c) * pow(absf(c), 2.0 / power), signf(d) * pow(absf(d), 2.0 / power))
		ring.append(Vector2(p.x, p.y * deep))
		out.append(Vector2(signf(p.x) * pow(absf(p.x), power - 1.0), signf(p.y) * pow(absf(p.y), power - 1.0) / deep).normalized())
	for r in rows.size():
		var lo: Array = rows[maxi(r - 1, 0)]; var hi: Array = rows[mini(r + 1, rows.size() - 1)]
		var slope: float = (hi[1] - lo[1]) / (hi[0] - lo[0])
		for s in sides:
			v.append(Vector3(rows[r][0], ring[s].x * rows[r][1], ring[s].y * rows[r][1]))
			nm.append(Vector3(-slope, out[s].x, out[s].y).normalized())
	for r in rows.size() - 1:
		for s in sides:
			var a := r * sides + s; var b := r * sides + (s + 1) % sides
			ix.append_array([a, b, a + sides, b, b + sides, a + sides])
	for end: int in [0, rows.size() - 1]:              # flat caps
		var first := v.size(); var n := Vector3(-1.0 if end == 0 else 1.0, 0, 0)
		for s in sides: v.append(v[end * sides + s]); nm.append(n)
		for s in range(1, sides - 1):
			ix.append_array([first, first + s + 1, first + s] if end == 0 else [first, first + s, first + s + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nm; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
