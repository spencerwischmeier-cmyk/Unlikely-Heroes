extends RefCounted
## g1061 (`--no-g1061` leaves it out; PC only): the Scatter Bloom's muzzle up close.
##  - its brass horn was a sheet with one side: seen from the front it was not there, the glowing ring hung in the air and from the
##    side the horn was cut to slivers. It is a solid horn now, with a rolled lip and a dish the ring and the petals sit in.
##  - the white drum was so coarse that gun506's worn edges came out as a saw blade round its rim and as stripes along it. Same
##    size and same bevel, finer.
##  - pellets were eight-sided dots; they are round. The ball a shot starts with was a flat white octagon over half a metre wide, in
##    front of the petals and sparks of the flash. It only fills the bore now; its light is the same.
##  - the Seeker Hive's pod, its yellow band, the seven tubes and the rockets' tips were all modelled turned 30 degrees to the side: three
##    tubes were inside the pod, the band stood out on one side and the glowing tips did not show. All are straight now, the tubes are
##    hollow and a tip looks out of each.
##  - every burst of sparks (hits, muzzles, a Seeker drone's tail) has one glow card, and so have the muzzle flash and the pop of a hit.
##    Their light fell off so slowly that, bright as they are, they drew as flat pale discs with an edge. Same size and brightness in the
##    middle, but the light now falls off quickly and has no edge, and the wall that was hit no longer cuts the card in half.
##  - Thump Lobber: the same saw blade edges on its drum, its band and the lip of its barrel. Same sizes, finer.
## The muzzles, the shots and their hits are where they were.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1061") and preload("res://scripts/device.gd").tier() == "pc"
static var BALL := 1.2 if ON else 4.0      # the ball a shot starts with, in pellets (0.14 m)
const SIDES := 48
static var _made := {}           # gun -> { part: mesh }

## g784.finish, once per gun
static func finish(gun: Node3D, id: String) -> void:
	if not ON or not id in ["scatter_bloom", "seeker_hive", "thump_lobber"]: return
	if not _made.has(id): _made[id] = _build(id, gun)
	for part: String in _made[id]: _swap(gun, part, _made[id][part])

static func pellet(m: SphereMesh) -> void:
	if ON: m.radial_segments = 16; m.rings = 8

static var _glow: GradientTexture2D
static var _halos := {}          # a burst's material -> the same with the glow's texture
static func soft(old: Texture2D) -> Texture2D:
	if not ON: return old
	if _glow == null:
		var g := Gradient.new(); var at := PackedFloat32Array(); var c := PackedColorArray()
		for i in 9:
			var r := i / 8.0
			at.append(r); c.append(Color(1, 1, 1, pow(1.0 - r, 3.0)))
		g.offsets = at; g.colors = c
		_glow = GradientTexture2D.new(); _glow.gradient = g; _glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5); _glow.fill_to = Vector2(1.0, 0.5); _glow.width = 64; _glow.height = 64
	return _glow

static var shift := Vector3.ZERO      # how far the cards of the burst being made now were moved (for the bursts fx498 joins)
## the card turns to the lens, so a wall or a bot's side cut it off in a straight line: it stands half its width nearer
static func off_wall(fx: Node, p: Vector3) -> Vector3:
	if not ON or not fx.is_inside_tree(): return p
	var cam := fx.get_viewport().get_camera_3d()
	if cam == null: return p
	var d := cam.global_position - p
	return p + d.normalized() * minf(0.3, d.length() * 0.2)

static func halo(m: StandardMaterial3D) -> StandardMaterial3D:
	if not ON: return m
	var k := m.get_instance_id()      # (FX keeps its materials for good)
	if not _halos.has(k):
		var h := m.duplicate() as StandardMaterial3D
		h.albedo_texture = soft(null); _halos[k] = h
	return _halos[k]

## the same node, place and paint (the surface keeps the model's own material: gun506 and the level colours go by its name)
static func _swap(gun: Node3D, part: String, mesh: ArrayMesh) -> void:
	var mi := gun.find_child(part, true, false) as MeshInstance3D
	if mi == null: return
	var paint := mi.get_active_material(0)
	if mesh.surface_get_material(0) == null: mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
	mi.mesh = mesh; mi.set_surface_override_material(0, paint)

static func _build(id: String, gun: Node3D) -> Dictionary:
	match id:
		"scatter_bloom": return { bell = _lathe(_horn()), drum = _lathe(_can(0.109, 0.1, 0.0135)) }
		"thump_lobber": return { drum = _lathe(_can(0.129, 0.07, 0.0135)), drum_band = _lathe(_hoop(0.13, 0.02)), lip = _lathe(_hoop(0.08, 0.021)) }
	var r := {}
	r.pod = _straight((gun.find_child("pod", true, false) as MeshInstance3D).mesh, 0.0)
	r.pod_ring = _straight((gun.find_child("pod_ring", true, false) as MeshInstance3D).mesh, -0.008)      # (its face lay in the pod's)
	var tube := _lathe([[-0.025, 0.034], [0.021, 0.034], [0.0245, 0.0325], [0.0245, 0.029], [0.021, 0.0275], [0.002, 0.0275], [0.001, 0.026], [0.001, 0.0]])
	var tip := _lathe([[-0.01, 0.0215], [0.008, 0.0215], [0.017, 0.0195], [0.025, 0.015], [0.031, 0.0085], [0.034, 0.0]])
	for i in 7: r["tube_%d" % i] = tube; r["tip_%d" % i] = tip
	return r

# outlines: [z, radius] in the part's own space, from the back round the outside to the front (and back in)
static func _horn() -> Array:
	var h := []
	for i in 13:                                 # the flare
		var u := i / 12.0
		h.append([-0.045 + 0.075 * u, 0.0805 + 0.045 * u * u])
	for i in 9:                                  # the rolled lip
		var a := -0.35 * PI + 1.25 * PI * i / 8.0
		h.append([0.0335 + 0.0075 * sin(a), 0.1235 + 0.0075 * cos(a)])
	for i in 7:                                  # the dish, down to the bore
		var u := i / 6.0
		h.append([0.031 - 0.011 * sin(u * PI * 0.5), 0.115 - 0.047 * u])
	h.append_array([[0.018, 0.066], [0.01, 0.0655], [-0.029, 0.0655]])
	return h

static func _can(r: float, half: float, bevel: float) -> Array:
	var d := [[-half, 0.0], [-half, r * 0.5], [-half, r - bevel - 0.001]]
	for i in 9: d.append([-half + bevel - bevel * cos(PI * i / 16.0), r - bevel + bevel * sin(PI * i / 16.0)])
	d.append([0.0, r])
	for i in 9: d.append([half - bevel + bevel * sin(PI * i / 16.0), r - bevel + bevel * cos(PI * i / 16.0)])
	d.append_array([[half, r - bevel - 0.001], [half, r * 0.5], [half, 0.0]])
	return d

static func _hoop(r: float, thick: float) -> Array:
	var d := []
	for i in 21: d.append([thick * sin(TAU * i / 20.0 - PI), r + thick * cos(TAU * i / 20.0 - PI)])
	return d

## the pod's parts were built 30 degrees round the vertical
static func _straight(mesh: Mesh, dz: float) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0); var b := Basis(Vector3.UP, PI / 6.0)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var v: PackedVector3Array = a[k]
		for i in v.size(): v[i] = b * v[i] + (Vector3(0, 0, dz) if k == Mesh.ARRAY_VERTEX else Vector3.ZERO)
		a[k] = v
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## a turned shape round z; positions and normals only, as in the gun models
static func _lathe(rows: Array) -> ArrayMesh:
	var v := PackedVector3Array(); var nm := PackedVector3Array(); var ix := PackedInt32Array()
	var n := rows.size()
	for r in n:
		var p := Vector2(rows[r][0], rows[r][1])
		var a := p - Vector2(rows[maxi(r - 1, 0)][0], rows[maxi(r - 1, 0)][1]); var b := Vector2(rows[mini(r + 1, n - 1)][0], rows[mini(r + 1, n - 1)][1]) - p
		var t := (a.normalized() + b.normalized()).normalized()       # along the outline; outside is to its left
		for s in SIDES:
			var q := Vector2.from_angle(TAU * s / SIDES)
			v.append(Vector3(q.x * p.y, q.y * p.y, p.x)); nm.append(Vector3(q.x * t.x, q.y * t.x, -t.y))
	for r in n - 1:
		for s in SIDES:
			var a := r * SIDES + s; var b := r * SIDES + (s + 1) % SIDES
			ix.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nm; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
