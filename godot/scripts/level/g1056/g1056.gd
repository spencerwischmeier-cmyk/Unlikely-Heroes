extends RefCounted
## g1056 (`--no-g1056` = off, PC only): the Junkyard up close, worst spots. Looks only: no collider touched, and the random numbers the
## rest of the yard is built from are drawn exactly as before.
##   - heap()    the big mound behind the Scrap Heap was 150 pieces spread through an 8.5 m cone, most of them hanging in the air. Now
##               there is a dark core of pressed scrap, and the pieces lie on it, with more of the same kinds filling the gaps
##   - bare()    repair panels were bolted across the ship's cab door and the shack's window. Those two models keep their own skin
##   - glass()   the wreck's windows were one flat navy blue: now dusty glass with wiped arcs and a crack
##   - the oil tank's and the old blocks' rust stood out in lumps like orange peel: aaa_g1056.gd sets it flatter (kitbash.gdshader)
##   - the lookout's telescope: its tripod stood upside down (areas/junkyard.gd)
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1056") and preload("res://scripts/device.gd").tier() == "pc"
const OWN_SKIN := [[Vector3(33.4, 0, 88.0), Vector2(2.6, 6.0)], [Vector3(-3.0, 0, 98.7), Vector2(3.6, 3.2)]]      # ship and shack: middle (before Spread), half size
static var _glass: ShaderMaterial

static func on() -> bool:
	return ON and not preload("res://scripts/device.gd").lite()

## true where a wall belongs to a model with a skin of its own
static func bare(at: Vector3) -> bool:
	if not on(): return false
	var S := preload("res://scripts/level/layout/spread.gd")
	for b in OWN_SKIN:
		var d: Vector3 = at - S.at(b[0])
		if absf(d.x) < b[1].x and absf(d.z) < b[1].y: return true
	return false

static func glass() -> ShaderMaterial:
	if _glass == null: _glass = ShaderMaterial.new(); _glass.shader = load("res://scripts/level/g1056/glass.gdshader"); _glass.resource_name = "g1056_glass"
	return _glass

# ------------------------------------------------------------------ the mound
const FOOT := 3.9      # metres from the middle to where the heap meets the floor (its collider is 3.4 wide)

static func _lump(a: float, r: float) -> float:
	return 1.0 + 0.10 * sin(a * 3.0 + r * 1.1) + 0.07 * sin(a * 5.0 - r * 2.3 + 1.7) + 0.05 * sin(a * 9.0 + r * 3.1)

## the heap's height at angle `a`, `r` metres out
static func _top(a: float, r: float, height: float) -> float:
	var f := FOOT * _lump(a, 0.0)
	return height * pow(maxf(1.0 - r / f, 0.0), 0.85) * lerpf(1.0, _lump(a + 0.7, r), clampf(r, 0.0, 1.0))

static func _normal(a: float, r: float, height: float) -> Vector3:
	var out := Vector3(cos(a), 0, sin(a)); var slope := (_top(a, r + 0.15, height) - _top(a, maxf(r - 0.15, 0.0), height)) / 0.3
	return (Vector3.UP - out * slope).normalized()

## the pieces of `B` (one pile round `c`) laid on the heap; the ones beyond its foot on the floor
static func _settle(B, c: Vector3, height: float) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 1056
	for k: String in B.buckets:
		var xf: Array = B.buckets[k].xf
		for i in xf.size():
			var t: Transform3D = xf[i]; var d := t.origin - c; var r := Vector2(d.x, d.z).length(); var a := atan2(d.z, d.x)
			var size := t.basis.get_scale(); var e := t.basis.orthonormalized().get_euler(); var lift := rng.randf_range(0.0, 0.22)
			var on_heap := r < FOOT * _lump(a, 0.0) - 0.25
			var b := Basis.from_euler(Vector3(e.x * 0.45, e.y, e.z * 0.45) if on_heap else Vector3(e.x * 0.15, e.y, e.z * 0.15))
			if on_heap: b = Basis(Quaternion(Vector3.UP, _normal(a, r, height))) * b
			var y := _top(a, r, height) + lift if on_heap else 0.06 + lift * 0.5 + (0.3 if k.begins_with("drum") or k.begins_with("block") else 0.0)
			xf[i] = Transform3D(b.scaled_local(size), Vector3(t.origin.x, c.y + y, t.origin.z))

## the core: what shows between the pieces
static func _core(height: float) -> ArrayMesh:
	const SEG := 44; const RINGS := 16
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS + 1:
		for i in SEG + 1:
			var a := TAU * i / SEG; var f := FOOT * _lump(a, 0.0); var r := f * float(j) / RINGS
			var y := maxf(_top(a, r, height) - 0.12, 0.0) if j < RINGS else -0.05
			st.set_color(Color(0.17, 0.12, 0.09) * (0.8 + 0.4 * absf(sin(i * 2.7 + j * 1.9)))); st.set_uv(Vector2(a * maxf(r, 0.5), r)); st.set_uv2(Vector2(0.0, 0.8))
			st.add_vertex(Vector3(cos(a) * r, y, sin(a) * r))
	for j in RINGS:
		for i in SEG:
			var p := j * (SEG + 1) + i
			for q in [p, p + 1, p + SEG + 1, p + 1, p + SEG + 2, p + SEG + 1]: st.add_index(q)
	st.generate_normals(); st.generate_tangents()
	return st.commit()

## in place of JK.pile() for the mound
static func heap(L: Node3D, B, rng: RandomNumberGenerator, c: Vector3, radius: float, height: float, n: int) -> void:
	if not on(): JK.pile(B, rng, c, radius, height, n); return
	var mine := RandomNumberGenerator.new(); mine.seed = 41095
	var P := JK.Batch.new()
	JK.pile(P, rng, c, radius, height, n, false)
	JK.pile(P, mine, c, FOOT * 0.95, height, 130, false)
	_settle(P, c, height)
	for k: String in P.buckets:
		var parts := k.split("|"); var q: Dictionary = P.buckets[k]
		for i in q.xf.size(): B.add(parts[0], parts[1], q.xf[i], q.col[i])
	var mi := MeshInstance3D.new(); mi.name = "MoundCore"; mi.mesh = _core(height); mi.material_override = JK.mat("scrap"); mi.position = c
	L.add_child(mi)

# ------------------------------------------------------------------ the low step blocks
## The two knee-high steps (by the oil tank, by the ship) had bare sides like wet clay: two sheets of scrap over each side
static func clad(B, x: float, z: float, w: float, d: float, h: float) -> void:
	if not on(): return
	var rng := RandomNumberGenerator.new(); rng.seed = int(x * 10.0) + 1056
	for s in 4:
		var n := Vector3(0, 0, 1).rotated(Vector3.UP, s * PI / 2); var t := Vector3.UP.cross(n)
		var half := (d if s % 2 == 0 else w) * 0.5; var wide := w if s % 2 == 0 else d
		for i in 2:
			var pw := wide * 0.54; var side := -1.0 if i == 0 else 1.0
			var basis := Basis(t, n, t.cross(n)).rotated(n, rng.randf_range(-0.012, 0.012))
			if rng.randf() < 0.5: basis = basis.rotated(n, PI)
			var col: Color = JK.PALETTE[rng.randi() % JK.PALETTE.size()].lerp(JK.RUST, 0.45) * rng.randf_range(0.6, 0.85); col.a = 1.0
			var at := Vector3(x, h * 0.5 - 0.01, z) + n * (half + 0.012 + 0.018 * i) + t * side * (wide - pw) * 0.5
			B.add("plate", "scrap", Transform3D(basis.scaled_local(Vector3(pw, 0.32, h - 0.05)), at), col)
