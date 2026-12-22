extends RefCounted
## g635: the Crane Yard's cranes and gantries hold up close (areas/yard.gd, yard/row_look52.gd, yard/yard_look.gd). PC only;
## `--no-g635` = off. truss550 and pen551 did the lattice, the trolleys and the hooks; this is what they hang on and run on:
##   legs      the square legs of the Row's gantry and the causeway's portals get corner angles, splice plates, a base plate
##             with ribs and anchor bolts, and a head plate; the plain foot blocks of the portals are cast feet
##   beams     flanges, stiffeners and bolted end plates on the portals' cross beams and the pallet crane's
##   runway    the arena crane's end trucks were two dark blocks: wheels, side plates, motor and buffers, and a rail on sleepers
##   ladders   round rungs; the Row gantry's knee braces are rolled sections with bolted gussets
##   goliath   the lattice legs over the lift bridge are round tubes (tower593's), its box girder has ribs, flanges and rivets
## Same places, sizes, colours, colliders and motion; the added plates stand a few centimetres proud and can't be touched.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const G634 := preload("res://scripts/level/g634/g634.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")
const T586 := preload("res://scripts/level/truss586/truss586.gd")
const T593 := preload("res://scripts/level/tower593/tower593.gd")
const AL := preload("res://scripts/level/yard/arena_look.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g635") and preload("res://scripts/device.gd").tier() == "pc"
const NEAR := 45.0
const FAR := 120.0
static var _cache := {}

static func _turned(at: Vector3, yaw := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), at)

## a plate or block, its edges taken off, from its middle
static func _pl(k, at: Vector3, size: Vector3, r := 0.012) -> void: k.box("a", at, size, r, 1)

static func _keep(key: String, make: Callable) -> Mesh:
	if not _cache.has(key):
		var k := P532.Kit532.new(); make.call(k); _cache[key] = k.meshes().a
	return _cache[key]

static func _add(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D, far: float, nm: String) -> void:
	var mi := MeshInstance3D.new(); mi.name = "G635" + nm; mi.mesh = mesh; mi.material_override = mat; mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far; mi.visibility_range_end_margin = far * 0.1; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)

# ------------------------------------------------------------------ legs
## a square leg `w` wide and `h` tall standing at `foot`; `plate` = half the width of its base plate (0 = it has a foot already)
static func leg(parent: Node3D, foot: Vector3, w: float, h: float, plate: float, yellow: Material, dark: Material) -> void:
	if not ON: return
	var key := "leg %.2f %.2f %.2f" % [w, h, plate]
	_add(parent, _keep(key, _leg.bind(w, h)), yellow, _turned(foot), FAR, "Leg")
	_add(parent, _keep(key + "b", _leg_bolts.bind(w, h, plate)), dark, _turned(foot), NEAR, "LegBolts")

static func _splices(h: float) -> Array: return [h * 0.33, h * 0.67]

static func _leg(k, w: float, h: float) -> void:
	var a := w / 2; var t := 0.014; var f := 0.1
	for i in 4:      # an angle down every corner
		var b := Basis(Vector3.UP, i * PI / 2)
		k.boxt("a", Transform3D(b, b * Vector3(a - f / 2 + t, h / 2, a + t / 2)), Vector3(f, h - 0.02, t), 0.005)
		k.boxt("a", Transform3D(b, b * Vector3(a + t / 2, h / 2, a - f / 2 + t)), Vector3(t, h - 0.02, f), 0.005)
		for y: float in _splices(h): k.boxt("a", Transform3D(b, b * Vector3(0, y, a + t * 1.5)), Vector3(w * 0.94, 0.62, t), 0.006)
		k.boxt("a", Transform3D(b, b * Vector3(0, h - 0.05, a + 0.04)), Vector3(w + 0.16, 0.05, 0.08), 0.008)      # head plate's lip

static func _leg_bolts(k, w: float, h: float, plate: float) -> void:
	var a := w / 2; var I := Transform3D.IDENTITY
	for i in 4:
		var b := Basis(Vector3.UP, i * PI / 2); var out := b * Vector3(0, 0, 1)
		for y: float in _splices(h):
			for dy: float in [-0.22, -0.08, 0.08, 0.22]:
				for x: float in [-0.32, 0.32]: G634._bolt(k, I, b * Vector3(x * w, y + dy, a + 0.028), out, 0.028)
		var n := int(minf(h, 6.0) / 0.55)      # rivets down the angles, as far up as anyone gets near
		for j in n:
			var y := 0.3 + j * 0.55
			if absf(y - h * 0.33) < 0.34 or absf(y - h * 0.67) < 0.34: continue
			for x: float in [-1.0, 1.0]: G634._bolt(k, I, b * Vector3(x * (a - 0.04), y, a + 0.013), out, 0.016)
		if plate <= 0.0: continue
		for x: float in [-0.3, 0.3]:      # ribs from the leg to the plate
			_rib(k, Transform3D(b, b * Vector3(x * w, 0.05, a)), plate - a - 0.05, 0.42)
		k.turn("a", [[0.075, 0.05], [0.075, 0.062], [0.045, 0.066], [0.045, 0.1], [0.024, 0.104], [0.024, 0.15], [0.0, 0.155]],
			Transform3D(Basis.IDENTITY, b * Vector3(plate - 0.12, 0, plate - 0.12)), 6)      # anchor bolts
	if plate > 0.0: _pl(k, Vector3(0, 0.025, 0), Vector3(plate * 2, 0.05, plate * 2), 0.012)

## a three-cornered rib standing against a leg's face: `d` out along xf's z, `h` up
static func _rib(k, xf: Transform3D, d: float, h: float) -> void:
	G634._run(k, xf * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO), [Vector2(0, 0), Vector2(d, 0), Vector2(d, 0.06), Vector2(0.05, h), Vector2(0, h)], 0.022)

## the causeway portals' foot blocks (1.0 x 0.3) become cast feet
static func foot(block: MeshInstance3D) -> MeshInstance3D:
	if ON: block.mesh = T550._keep("g635 foot", T550._foot.bind(1.0, 0.3))
	return block

# ------------------------------------------------------------------ beams
## a box beam `size` long along x at `at`: flanges, stiffeners, bolted end plates
static func beam(parent: Node3D, at: Vector3, size: Vector3, yellow: Material, dark: Material, yaw := 0.0) -> void:
	if not ON: return
	var key := "beam %s" % size
	_add(parent, _keep(key, _beam.bind(size)), yellow, _turned(at, yaw), FAR, "Beam")
	_add(parent, _keep(key + "b", _beam_bolts.bind(size)), dark, _turned(at, yaw), NEAR, "BeamBolts")

static func _ribs(s: Vector3) -> Array:
	var n := maxi(2, roundi(s.x / 1.1)); var out := []
	for i in range(1, n): out.append(-s.x / 2 + s.x * i / n)
	return out

static func _beam(k, s: Vector3) -> void:
	for y: float in [-1.0, 1.0]: _pl(k, Vector3(0, y * (s.y / 2 - 0.02), 0), Vector3(s.x + 0.02, 0.05, s.z + 0.1), 0.012)
	for x: float in _ribs(s):
		for z: float in [-1.0, 1.0]: _pl(k, Vector3(x, 0, z * (s.z / 2 + 0.02)), Vector3(0.03, s.y - 0.08, 0.05), 0.006)
	for x: float in [-1.0, 1.0]: _pl(k, Vector3(x * (s.x / 2 + 0.012), 0, 0), Vector3(0.03, s.y + 0.06, s.z + 0.12), 0.008)

static func _beam_bolts(k, s: Vector3) -> void:
	var I := Transform3D.IDENTITY
	for x: float in [-1.0, 1.0]:
		for y: float in [-0.32, 0.32]:
			for z: float in [-0.4, 0.4]: G634._bolt(k, I, Vector3(x * (s.x / 2 + 0.027), y * s.y, z * s.z), Vector3(x, 0, 0), 0.03)
	var rs := [-s.x / 2] + _ribs(s) + [s.x / 2]
	for i in rs.size() - 1:      # rivets along both flanges, under the edge
		for j in 3:
			var x := lerpf(rs[i], rs[i + 1], (j + 0.5) / 3.0)
			for z: float in [-1.0, 1.0]:
				for y: float in [-1.0, 1.0]: G634._bolt(k, I, Vector3(x, y * (s.y / 2 - 0.1), z * s.z / 2), Vector3(0, 0, z), 0.018)

# ------------------------------------------------------------------ the arena crane's runway
## the bridge's end truck: `box` is the dark block (1.6 x 1.8 x 2.4, long along the runway), the rail 0.28 over the bridge's middle
static func truck(box: MeshInstance3D) -> void:
	if ON: box.mesh = _keep("truck", _truck)

static func _truck(k) -> void:
	var rail := -0.32      # the rail's top, from the block's middle
	for x: float in [-1.0, 1.0]:      # two side plates with a dropped middle, held apart by three spreaders
		G634._run(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x * 0.42, 0, 0)), [Vector2(-1.2, -0.12), Vector2(-1.12, -0.22), Vector2(1.12, -0.22), Vector2(1.2, -0.12), Vector2(1.2, 0.3),
			Vector2(0.75, 0.62), Vector2(-0.75, 0.62), Vector2(-1.2, 0.3)], 0.06)
		_pl(k, Vector3(x * 0.42, 0.62, 0), Vector3(0.2, 0.05, 1.5)); _pl(k, Vector3(x * 0.42, -0.2, 0), Vector3(0.18, 0.05, 2.2))
		for z: float in [-0.78, 0.78]:      # bearing housings
			k.turn("a", [[0.2, 0.0], [0.2, 0.05], [0.15, 0.08], [0.15, 0.14], [0.06, 0.16], [0.0, 0.16]], Transform3D(Basis(Vector3.BACK, -x * PI / 2), Vector3(x * 0.45, 0.06, z)), 18)
			for i in 5: G634._bolt(k, Transform3D.IDENTITY, Vector3(x * 0.5, 0.06 + cos(i * TAU / 5) * 0.17, z + sin(i * TAU / 5) * 0.17), Vector3(x, 0, 0), 0.02)
	for z: float in [-0.78, 0.78]:      # wheels with a flange either side of the rail
		k.turn("a", [[0.0, -0.13], [0.4, -0.13], [0.46, -0.115], [0.46, -0.085], [0.38, -0.07], [0.38, 0.07], [0.46, 0.085], [0.46, 0.115], [0.4, 0.13], [0.0, 0.13]],
			Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, rail + 0.38, z)), 28)
		k.turn("a", [[0.07, -0.42], [0.07, 0.42]], Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, rail + 0.38, z)), 12)
	for z: float in [-1.0, 1.0]:
		_pl(k, Vector3(0, 0.1, z * 1.17), Vector3(0.86, 0.36, 0.06))
		k.turn("a", [[0.12, 0.0], [0.12, 0.1], [0.09, 0.12], [0.09, 0.2], [0.13, 0.21], [0.13, 0.27], [0.1, 0.3], [0.0, 0.31]], Transform3D(Basis(Vector3.RIGHT, z * PI / 2), Vector3(0, 0.1, z * 1.18)), 18)      # buffers
	# the seat the bridge girder bolts to, and the drive on top: gearbox and a finned motor
	_pl(k, Vector3(0, 0.66, 0), Vector3(1.2, 0.08, 1.5), 0.02)
	_pl(k, Vector3(0, 0.8, -0.3), Vector3(0.5, 0.26, 0.5), 0.04)
	k.turn("a", [[0.0, -0.4], [0.16, -0.39], [0.19, -0.33], [0.19, 0.32], [0.14, 0.36], [0.0, 0.37]], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.82, 0.35)), 18)
	for i in 8:
		k.turn("a", [[0.19, -0.012], [0.225, -0.012], [0.225, 0.012], [0.19, 0.012]], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.82, 0.1 + i * 0.07)), 18)
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.62, -0.2, 0.2, 0.62]: G634._bolt(k, Transform3D.IDENTITY, Vector3(x, 0.7, z), Vector3.UP, 0.03)

## the rail the trucks run on: from a to b (along z) on sleepers across the runway girder's two top chords, `a.y` = the chords' top
static func rail(parent: Node3D, a: Vector3, b: Vector3, steel: Material, dark: Material) -> void:
	if not ON: return
	var len := a.distance_to(b); var mid := (a + b) * 0.5; var key := "rail %.1f" % len
	_add(parent, _keep(key, func(k): 
		G634._run(k, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), [Vector2(-0.075, 0), Vector2(0.075, 0), Vector2(0.075, 0.018), Vector2(0.018, 0.034), Vector2(0.018, 0.07), Vector2(0.045, 0.082),
			Vector2(0.045, 0.1), Vector2(0.035, 0.11), Vector2(-0.035, 0.11), Vector2(-0.045, 0.1), Vector2(-0.045, 0.082), Vector2(-0.018, 0.07), Vector2(-0.018, 0.034), Vector2(-0.075, 0.018)], len)), steel, _turned(mid), FAR, "Rail")
	_add(parent, _keep(key + "s", func(k):
		var n := roundi(len / 1.3)
		for i in n + 1:
			var z := lerpf(-len / 2 + 0.2, len / 2 - 0.2, float(i) / n)
			G634._run(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, z)), G634._flat(0.18, 0.05), 1.16)
			for s: float in [-1.0, 1.0]:
				_pl(k, Vector3(s * 0.095, 0.068, z), Vector3(0.09, 0.035, 0.09), 0.008); G634._bolt(k, Transform3D.IDENTITY, Vector3(s * 0.11, 0.085, z), Vector3.UP, 0.02)
				G634._bolt(k, Transform3D.IDENTITY, Vector3(s * 0.45, 0.05, z), Vector3.UP, 0.024)), dark, _turned(mid), FAR * 0.6, "Sleepers")

# ------------------------------------------------------------------ the Row gantry's ladders and braces (row_look52's batches)
## a round rung from a to b; false = add the square one
static func rung(S, a: Vector3, b: Vector3) -> bool:
	if not ON: return false
	S.add("g_rung", T586._mesh("r"), AL.steel_mat("dark", false), Transform3D(_along(b - a, 0.042), (a + b) * 0.5))
	return true

## a knee brace as a rolled section, with a bolted gusset where it meets the leg; false = add the square one
static func knee(S, a: Vector3, b: Vector3, w: float) -> bool:
	if not ON: return false
	S.add("g_knee", T586._mesh("h"), AL.steel_mat("yellow", false), Transform3D(_along(b - a, w), (a + b) * 0.5))
	var flat := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	S.add("g_gusset", _keep("gusset", _gusset), AL.steel_mat("dark", false), Transform3D(Basis(flat, Vector3.UP, flat.cross(Vector3.UP)), a + flat * 0.3 + Vector3(0, 0.35, 0)))
	return true

static func _along(d: Vector3, w: float) -> Basis:
	var y := d.normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	return Basis(x * w, d, x.cross(y) * w)

## two plates either side of the brace, against the leg's face (x = 0), reaching along +x
static func _gusset(k) -> void:
	for z: float in [-1.0, 1.0]:
		G634._run(k, Transform3D(Basis.IDENTITY, Vector3(0, 0, z * 0.115)), [Vector2(0, -0.3), Vector2(0.14, -0.3), Vector2(0.5, 0.3), Vector2(0.42, 0.52), Vector2(0, 0.52)], 0.022)
		for p in [Vector2(0.08, -0.18), Vector2(0.08, 0.1), Vector2(0.08, 0.4), Vector2(0.24, 0.12), Vector2(0.34, 0.32)]:
			G634._bolt(k, Transform3D.IDENTITY, Vector3(p.x, p.y, z * 0.126), Vector3(0, 0, z), 0.024)

# ------------------------------------------------------------------ the goliath gantry
## the model's sticks (routes_look.kit)
static func dress(path: String, am: ArrayMesh) -> ArrayMesh:
	if not ON or am == null or not path.get_file().begins_with("yd_goliath.") : return am
	return T593.dress(path, am, ["yd_goliath"], 5.0)

## its box girder: 24.5 x 2.4 x 2.2 m with its middle at (0, 21.2, 0) in the model, a sign board across the front
static func goliath(parent: Node3D, x: Transform3D, model: Mesh) -> void:
	if not ON or model == null: return
	var yellow := model.surface_get_material(0); var dark := model.surface_get_material(1)
	_add(parent, _keep("gol", _gol), yellow, x, 200.0, "Goliath")
	_add(parent, _keep("golb", _gol_bolts), dark, x, 60.0, "GoliathBolts")

const GOL := Vector3(24.5, 2.4, 2.2)
static func _gol(k) -> void:
	var c := Vector3(0, 21.2, 0)
	for y: float in [-1.0, 1.0]: _pl(k, c + Vector3(0, y * (GOL.y / 2 + 0.01), 0), Vector3(GOL.x + 0.1, 0.07, GOL.z + 0.34), 0.015)
	for i in 13:
		var u := lerpf(-GOL.x / 2 + 0.3, GOL.x / 2 - 0.3, i / 12.0)
		if absf(u) < 6.1: continue      # the boards with the yard's name
		for z: float in [-1.0, 1.0]: _pl(k, c + Vector3(u, 0.16, z * (GOL.z / 2 + 0.03)), Vector3(0.05, GOL.y - 0.42, 0.1), 0.01)
	for s: float in [-1.0, 1.0]:
		_pl(k, c + Vector3(s * (GOL.x / 2 + 0.03), 0, 0), Vector3(0.06, GOL.y + 0.1, GOL.z + 0.3), 0.012)
		_pl(k, Vector3(s * 10.25, 19.93, 0), Vector3(3.1, 0.12, 3.9), 0.03)      # the saddle the beam rests in, on the four legs' caps
		for dx: float in [-1.04, 1.04]:
			for dz: float in [-1.44, 1.44]:
				k.turn("a", [[0.37, 0.0], [0.41, 0.05], [0.47, 0.3], [0.47, 0.36], [0.0, 0.36]], Transform3D(Basis.IDENTITY, Vector3(s * 10.25 + dx, 19.52, dz)), 20)
		# the knee brace ran up from thin air between the legs: a cross tube carries it, with a collar at either end
		k.turn("a", [[0.13, -1.44], [0.13, 1.44]], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 9.21, 16.42, 0)), 16)
		for dz: float in [-1.44, 1.44]: k.turn("a", [[0.36, -0.2], [0.42, -0.18], [0.42, 0.18], [0.36, 0.2]], Transform3D(Basis.IDENTITY, Vector3(s * 9.21, 16.42, dz)), 20)

static func _gol_bolts(k) -> void:
	var c := Vector3(0, 21.2, 0); var I := Transform3D.IDENTITY
	for z: float in [-1.0, 1.0]:
		for i in 48:
			var u := lerpf(-GOL.x / 2 + 0.55, GOL.x / 2 - 0.55, i / 47.0)
			G634._bolt(k, I, c + Vector3(u, 1.06, z * GOL.z / 2), Vector3(0, 0, z), 0.03)
			G634._bolt(k, I, c + Vector3(u, -1.235, z * (GOL.z / 2 + 0.08)), Vector3.DOWN, 0.03)
	for s: float in [-1.0, 1.0]:
		for y: float in [-0.95, -0.3, 0.3, 0.95]:
			for z: float in [-0.95, 0.95]: G634._bolt(k, I, c + Vector3(s * (GOL.x / 2 + 0.06), y, z), Vector3(s, 0, 0), 0.04)
