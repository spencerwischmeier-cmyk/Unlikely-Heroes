extends RefCounted
## spool610 (PC only, `--no-spool610` leaves it out): the big cable spools (models/docks/cable_spool: Dock Plaza, the docks,
## the Junkyard, the Crane Yard, the mast) and the roped bollards on the piers (models/docks/bollard) up close. Both had
## corners all the way round and cable and rope cut in flat facets. Now: drum sides sawn from boards with a hub plate and
## bolts, the cable wound turn by turn and laid in rings on the floor, a turned iron post with laid rope round it.
## Same places, sizes, colours and colliders. Called where the models are placed: docks_dressing.place(), yard_kit.model()
## and plaza.gd model().
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spool610") and preload("res://scripts/device.gd").tier() == "pc"
const V558 := preload("res://scripts/level/volt558/volt558.gd")
const Tall := preload("res://scripts/level/tall532/tall532.gd")
const M := preload("res://scripts/mats.gd")

static var _made := {}

## `n`: a fresh copy of the model `name_`; its one mesh is swapped (the places keep the size they took from the model)
static func dress(n: Node3D, name_: String) -> void:
	if not ON or name_ not in ["cable_spool", "bollard"]: return
	if not _made.has(name_):
		var b := Tall.Build.new(ArrayMesh.new())
		if name_ == "cable_spool": _spool(b)
		else: _bollard(b)
		_made[name_] = b.done()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.mesh = _made[name_]

static func _spool(b: Tall.Build) -> void:
	for m in ["k_wood_a9622d", "k_rubber_22252a", "k_wood_41322a", "k_metal_4a535c"]: b.add(M.kit(m))
	const WOOD := 0; const CABLE := 1; const DARK := 2; const STEEL := 3
	const R := 0.695
	var c := Vector3(-0.2, -0.012, 0)
	var side := Transform3D(Basis(Vector3.RIGHT, PI / 2), c)      # y runs along the axle (+z)
	for sg: float in [-1.0, 1.0]:
		V558._boards_round(b, WOOD, c + Vector3(0, 0, sg * 0.367), R, 0.056, 7)
		var ring := [Vector2(0.0, 0.3), Vector2(R - 0.012, 0.3), Vector2(R - 0.012, 0.34), Vector2(0.0, 0.34)]
		if sg < 0: ring = ring.map(func(p: Vector2) -> Vector2: return Vector2(p.x, -p.y)); ring.reverse()
		b.lathe(DARK, ring, 40, side)
		var plate := [Vector2(0.2, 0.394), Vector2(0.2, 0.404), Vector2(0.185, 0.414), Vector2(0.075, 0.414), Vector2(0.075, 0.398), Vector2(0.0, 0.398)]
		if sg < 0: plate = plate.map(func(p: Vector2) -> Vector2: return Vector2(p.x, -p.y)); plate.reverse()
		b.lathe(STEEL, plate, 28, side)
		for i in 8:
			var d := Vector3(sin(i * TAU / 8.0 + 0.2), cos(i * TAU / 8.0 + 0.2), 0)
			b.bolt(STEEL, c + Vector3(0, 0, sg * 0.394) + d * 0.42, Vector3(0, 0, sg), 0.024)
			if i % 2 == 0: b.bolt(STEEL, c + Vector3(0, 0, sg * 0.413) + d * 0.135, Vector3(0, 0, sg), 0.017)
	# wound cable: one round per turn, a second, looser layer part of the way
	const TURNS := 8
	var prof: Array = []
	for i in TURNS:
		var z0 := -0.3 + i * 0.6 / TURNS
		for k in 4:
			var t := (k + 0.5) / 4.0
			prof.append(Vector2((0.565 if i < 5 else 0.5) + sin(t * PI) * 0.036, z0 + t * 0.6 / TURNS))
	V558._turned(b, CABLE, prof, 32, side)
	# the free end comes off the drum and lies in rings round it
	var pts: Array = [c + Vector3(0.4, 0.42, 0.05), c + Vector3(0.62, 0.1, 0.02), c + Vector3(0.82, -0.24, -0.04), Vector3(0.75, -0.44, -0.05), Vector3(0.82, -0.55, 0.05)]
	for i in 15 * 4 + 1:
		var a := 0.3 + i * TAU / 15.0; var t := i / 60.0
		var r := 0.76 + 0.13 * sin(t * 11.0) * (1.0 - t * 0.4)
		pts.append(Vector3(cos(a) * r, -0.665 + 0.085 * (1.0 - smoothstep(0.0, 0.45, t)) + 0.02 * absf(sin(a * 1.5)) * (1.0 - t), sin(a) * r))
	pts.append(Vector3(0.93, -0.665, 0.42))
	V558._tube(b, CABLE, V558._smooth(pts, 3), 0.045, 8)

static func _bollard(b: Tall.Build) -> void:
	for m in ["k_metal_2e2f33", "k_soil_a98766"]: b.add(M.kit(m))
	const IRON := 0; const ROPE := 1
	var at := Transform3D(Basis.IDENTITY, Vector3(0.09, 0, -0.04))
	V558._turned(b, IRON, [Vector2(0.66, -0.952), Vector2(0.66, -0.9), Vector2(0.645, -0.875), Vector2(0.52, -0.86), Vector2(0.44, -0.83), Vector2(0.425, -0.78), Vector2(0.42, -0.7), Vector2(0.405, -0.665),
		Vector2(0.33, -0.64), Vector2(0.312, -0.58), Vector2(0.305, 0.0), Vector2(0.305, 0.6), Vector2(0.315, 0.66), Vector2(0.37, 0.69), Vector2(0.385, 0.71), Vector2(0.385, 0.8), Vector2(0.37, 0.825),
		Vector2(0.26, 0.885), Vector2(0.12, 0.935), Vector2(0.0, 0.946)], 36, at)
	for i in 6:
		var a := (i + 0.5) * TAU / 6.0
		b.bolt(IRON, at.origin + Vector3(sin(a) * 0.57, -0.868, cos(a) * 0.57), Vector3.UP, 0.04)
	# mooring rope: from the deck up, three and a half times round, the end tucked under
	var pts: Array = [Vector3(-0.72, -0.88, 0.52), Vector3(-0.56, -0.875, 0.6), Vector3(-0.42, -0.83, 0.5), Vector3(-0.36, -0.55, 0.36), Vector3(-0.31, -0.32, 0.27)]
	for i in 43:
		var a := 2.5 + i * TAU / 12.0; var t := i / 42.0
		pts.append(at.origin + Vector3(cos(a) * 0.385, -0.13 + t * 0.55 + 0.03 * sin(a + 0.8), sin(a) * 0.385))
	pts.append_array([at.origin + Vector3(cos(2.5 + 42 * TAU / 12.0 + 0.45) * 0.43, 0.34, sin(2.5 + 42 * TAU / 12.0 + 0.45) * 0.43), at.origin + Vector3(cos(2.5 + 42 * TAU / 12.0 + 0.7) * 0.47, 0.12, sin(2.5 + 42 * TAU / 12.0 + 0.7) * 0.47), at.origin + Vector3(cos(2.5 + 42 * TAU / 12.0 + 0.75) * 0.45, -0.2, sin(2.5 + 42 * TAU / 12.0 + 0.75) * 0.45)])
	_laid(b, ROPE, V558._smooth(pts, 4), 0.076)

## a rope along `pts`: three strands twisted round each other, so the grooves are real
static func _laid(b: Tall.Build, s: int, pts: Array, r: float) -> void:
	var even: Array = [pts[0]]; var step := r * 0.78; var left := step
	for i in pts.size() - 1:
		var p: Vector3 = pts[i]; var q: Vector3 = pts[i + 1]; var l := p.distance_to(q); var u := left
		while u <= l: even.append(p.lerp(q, u / l)); u += step
		left = u - l
	var strands := [[], [], []]; var side := Vector3.ZERO
	for i in even.size():
		var d: Vector3 = ((even[mini(i + 1, even.size() - 1)] as Vector3) - (even[maxi(i - 1, 0)] as Vector3)).normalized()
		side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() if i == 0 else (side - d * side.dot(d)).normalized()
		var up := d.cross(side)
		for k in 3:
			var a := i * 0.8 + k * TAU / 3.0
			strands[k].append((even[i] as Vector3) + (side * cos(a) + up * sin(a)) * r * 0.5)
	for k in 3: V558._tube(b, s, strands[k], r * 0.54, 6)
