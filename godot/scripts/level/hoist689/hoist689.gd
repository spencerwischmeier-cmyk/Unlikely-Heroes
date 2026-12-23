extends RefCounted
## hoist689 (PC only, `--no-hoist689` = off): the cargo hoist that swings a crate about beside the Sky Berth's ramp (life43).
## It was a plain tube on a bare block with a square bar on top and a square stick for a rope. Now: a bolted foot with
## gussets and rungs, a slewing ring, a lattice boom held by stays, a winch whose cable runs over the wheel at the tip, and a
## hook with four slings. Same sizes, colours, motion and sounds; as before nothing here has a collider.
## Three things were wrong and are put right. All its crates floated half a metre off the deck (life.gd _crate). It stood
## against the ramp, one stack sticking out through it: it now stands on the clear deck north of the ramp (PUT). And the
## crate it carries had the rope running through it and never came down to the stack: it now hangs under the hook.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const B574 := preload("res://scripts/level/berth574/berth574.gd")
const K614 := preload("res://scripts/level/load614/load614_mesh.gd")
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hoist689") and preload("res://scripts/device.gd").tier() == "pc"
const PUT := Vector3(147.6, 0.0, 24.4)
const TIP := -4.2          # where the rope hangs, along the boom
const SHEAVE := 0.13
const CRATE := 1.05        # its height
const SLING := 0.45        # hook to crate
const BLOCK := 0.26        # hook block, rope end to hook
static var _made := {}

static func _t(at: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), at)

## p = life43's parts of the hoist (boom, rope, rope_n, crate, pile, pile_b), just built
static func dress(mast: MeshInstance3D, bar: MeshInstance3D, p: Dictionary) -> void:
	if not ON: return
	if not _made.has("sling"): _build()
	_put(mast, _made.mast); _put(bar, _made.boom); _put(p.rope, _made.rope)
	var hook := Node3D.new(); p.rope_n.add_child(hook); p.hook689 = hook
	_put(hook, _made.hook); _put(p.crate, _made.sling)
	for c: Node3D in [p.crate, p.pile, p.pile_b]:      # a hanging crate without a shadow seems to float
		for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## every frame, after life43 has placed the crate `rl` below the boom
static func hang(p: Dictionary, rl: float) -> void:
	if not p.has("hook689"): return
	p.rope.scale.y = rl - SLING - BLOCK
	p.hook689.position.y = -(rl - SLING - BLOCK)
	p.crate.position.y = -rl - CRATE

## the shapes under `to`, which loses its own mesh if it had one
static func _put(to: Node3D, ms: Dictionary) -> void:
	if to is MeshInstance3D: to.mesh = null
	for m: String in ms:
		var mi := MeshInstance3D.new(); mi.name = "H689_" + m; mi.mesh = ms[m]; mi.material_override = _mat(m); to.add_child(mi)

static func _mat(k: String) -> StandardMaterial3D:
	if _made.has("m_" + k): return _made["m_" + k]
	var m := StandardMaterial3D.new(); _made["m_" + k] = m
	m.albedo_color = {a = Color(0.92, 0.7, 0.18), d = Color(0.3, 0.3, 0.32), s = Color(0.62, 0.63, 0.65), c = Color(0.35, 0.38, 0.42)}[k]
	m.roughness = {a = 0.5, d = 0.55, s = 0.35, c = 0.85}[k]; m.metallic = {a = 0.1, d = 0.4, s = 0.8, c = 0.0}[k]
	if k != "c": preload("res://scripts/level/metal507/metal507.gd").wear(m, 1.3)
	else:      # concrete: pitted, no chipped paint
		m.normal_enabled = true; m.normal_texture = load("res://textures/worn_normal.png"); m.normal_scale = 1.2
		m.roughness_texture = load("res://textures/worn_rough.png"); m.roughness = 1.4
		m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 1.6
	return m

static func _far(ms: Dictionary) -> Dictionary:
	for m: String in ms: ms[m] = L511.far(ms[m])
	return ms

## a straight bar from a to b, square or flat
static func _bar(k: P532.Kit532, m: String, a: Vector3, b: Vector3, w: float, h := 0.0) -> void:
	var z := (b - a).normalized(); var x := (Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).cross(z).normalized()
	k.boxt(m, Transform3D(Basis(x, z.cross(x), z), (a + b) / 2.0), Vector3(w, h if h > 0.0 else w, a.distance_to(b)), w * 0.2)

## o731: with the level, before the title, instead of when Vesk first walks up
static func draw_all() -> void:
	if ON and not _made.has("sling"): _build()

static func _build() -> void:
	_made.mast = _far(_kept("mast", "cdas", _mast)); _made.boom = _far(_kept("boom", "das", _boom))
	_made.rope = _kept("rope", "d", _rope); _made.hook = _kept("hook", "das", _hook); _made.sling = _kept("sling", "ds", _slings)

## the shapes `draw` makes, one per material in `ms`: from disk if load614 has them, else drawn (once for all of them)
static func _kept(id: String, ms: String, draw: Callable) -> Dictionary:
	var out := {}; var drawn := {}
	for m in ms:
		out[m] = K614.mesh("h689 %s %s" % [id, m], func() -> Mesh:
			if drawn.is_empty(): drawn.merge((draw.call() as P532.Kit532).meshes())
			return drawn[m])
	return out

static func _mast() -> P532.Kit532:
	var k := P532.Kit532.new()
	# the foot: a block with a steel plate let into it, the mast's flange bolted down, four gussets
	k.box("c", Vector3(0, 0.22, 0), Vector3(1.3, 0.44, 1.3), 0.05)
	k.box("d", Vector3(0, 0.45, 0), Vector3(0.9, 0.05, 0.9), 0.012, 1)
	k.turn("a", [[0.32, 0.47], [0.32, 0.505], [0.31, 0.515], [0.165, 0.515], [0.16, 0.54], [0.16, 2.26], [0.19, 2.27], [0.19, 2.41], [0.16, 2.42], [0.16, 3.82], [0.24, 3.9], [0.24, 3.98], [0.0, 3.98]], Transform3D.IDENTITY, 24)
	for i in 4:
		B574._gusset(k, _t(Vector3(0, 0.51, 0), Vector3(0, PI / 4 + i * PI / 2, 0)), 0.3, 0.42, 0.022)
		B574._bolt(k, "s", Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 0.25 + Vector3(0, 0.512, 0), Vector3.UP, 0.028)
		var s := Vector3(1 if i % 2 else -1, 0, 1 if i < 2 else -1)
		B574._bolt(k, "s", s * 0.38 + Vector3(0, 0.475, 0), Vector3.UP, 0.035)
	for i in 4: B574._bolt(k, "s", Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4)) * 0.19 + Vector3(0, 2.34, 0), Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4)), 0.022)
	for i in 8:      # rungs up the side away from the piles
		var y := 0.95 + i * 0.36
		if absf(y - 2.34) > 0.12: k.tube("d", [Vector3(-0.15, y, 0.04), Vector3(-0.15, y, 0.25), Vector3(-0.12, y, 0.28), Vector3(0.12, y, 0.28), Vector3(0.15, y, 0.25), Vector3(0.15, y, 0.04)], 0.013, 8)
	# the controls on the side: a box with two levers, its cable up the mast
	k.box("d", Vector3(0.24, 1.28, 0), Vector3(0.16, 0.34, 0.26), 0.02)
	for z in [-0.06, 0.06]:
		k.tube("s", [Vector3(0.3, 1.42, z), Vector3(0.36, 1.5, z), Vector3(0.4, 1.6, z + 0.02)], 0.009, 6)
		k.turn("a", [[0.0, -0.025], [0.02, -0.015], [0.026, 0.0], [0.02, 0.018], [0.0, 0.026]], _t(Vector3(0.4, 1.61, z + 0.02)), 10)
	k.tube("d", [Vector3(0.2, 1.44, -0.09), Vector3(0.175, 1.7, -0.06), Vector3(0.172, 2.2, -0.04)], 0.012, 6)
	k.tube("d", [Vector3(0.172, 2.44, -0.04), Vector3(0.172, 3.2, -0.04), Vector3(0.175, 3.86, -0.04)], 0.012, 6)
	return k

static func _boom() -> P532.Kit532:
	var k := P532.Kit532.new()      # from the pivot, 4.2 m up; the boom points along -z
	k.turn("d", [[0.0, -0.22], [0.25, -0.22], [0.25, -0.15], [0.0, -0.15]], Transform3D.IDENTITY, 24)
	for i in 20: k.boxt("d", _t(Vector3.ZERO, Vector3(0, TAU * i / 20, 0)) * _t(Vector3(0, -0.185, 0.255)), Vector3(0.04, 0.068, 0.04), 0.006)
	k.box("a", Vector3(0, -0.02, 0.02), Vector3(0.34, 0.26, 0.66), 0.03)
	var z0 := -0.3; var z1 := -3.9; var bays := 11; var w := 0.09
	for x in [-w, w]:
		for y in [-w, w]: k.box("a", Vector3(x, y, (z0 + z1) / 2), Vector3(0.036, 0.036, z0 - z1), 0.008, 1)
	for i in bays:
		var a := lerpf(z0, z1, float(i) / bays); var b := lerpf(z0, z1, float(i + 1) / bays); var f := 1.0 if i % 2 else -1.0
		for s in [-1.0, 1.0]:
			_bar(k, "a", Vector3(s * w, f * w, a), Vector3(s * w, -f * w, b), 0.016)
			_bar(k, "a", Vector3(f * w, s * w, a), Vector3(-f * w, s * w, b), 0.016)
	for s in [-1.0, 1.0]:      # the tip: two plates with the wheel between them
		k.box("d", Vector3(s * 0.055, 0.0, -4.0), Vector3(0.022, 0.24, 0.42), 0.01, 1)
		B574._bolt(k, "s", Vector3(s * 0.066, 0, TIP + SHEAVE), Vector3(s, 0, 0), 0.03)
	k.turn("s", [[0.0, -0.03], [SHEAVE + 0.02, -0.03], [SHEAVE + 0.02, -0.022], [SHEAVE - 0.01, -0.006], [SHEAVE - 0.01, 0.006], [SHEAVE + 0.02, 0.022], [SHEAVE + 0.02, 0.03], [0.0, 0.03]], _t(Vector3(0, 0, TIP + SHEAVE), Vector3(0, 0, PI / 2)), 24)
	for s in [-1.0, 1.0]:      # the post over the pivot, the stays forward and back
		_bar(k, "a", Vector3(s * 0.14, 0.1, -0.12), Vector3(s * 0.05, 0.72, -0.08), 0.045)
		_bar(k, "a", Vector3(s * 0.14, 0.1, 0.08), Vector3(s * 0.05, 0.72, -0.06), 0.03)
		k.tube("d", [Vector3(s * 0.05, 0.72, -0.07), Vector3(s * 0.07, 0.4, -1.94), Vector3(s * w, w, -3.8)], 0.011, 6)
		k.tube("d", [Vector3(s * 0.05, 0.72, -0.07), Vector3(s * 0.07, 0.4, -1.03), Vector3(s * w, w, -2.0)], 0.011, 6)
		k.tube("d", [Vector3(s * 0.05, 0.72, -0.07), Vector3(s * 0.1, 0.4, 0.13), Vector3(s * 0.15, 0.1, 0.33)], 0.011, 6)
	k.box("d", Vector3(0, 0.72, -0.07), Vector3(0.16, 0.06, 0.07), 0.012, 1)
	# the winch on the tail: drum with cable wound on it, motor at one end, plates either side
	var wz := _t(Vector3(0, 0.25, 0.2), Vector3(0, 0, PI / 2))
	var prof := [[0.0, -0.13], [0.13, -0.13], [0.13, -0.115]]
	for i in 7: prof.append_array([[0.078, -0.105 + i * 0.03 - 0.009], [0.092, -0.105 + i * 0.03], [0.078, -0.105 + i * 0.03 + 0.009]])
	prof.append_array([[0.13, 0.115], [0.13, 0.13], [0.0, 0.13]])
	k.turn("s", prof, wz, 20)
	for s in [-1.0, 1.0]: k.box("d", Vector3(s * 0.145, 0.2, 0.2), Vector3(0.018, 0.24, 0.2), 0.01, 1)
	k.turn("d", [[0.0, 0.15], [0.1, 0.15], [0.1, 0.17], [0.085, 0.18], [0.085, 0.36], [0.07, 0.38], [0.0, 0.38]], wz, 18)
	for i in 6: k.boxt("d", wz * _t(Vector3.ZERO, Vector3(0, TAU * i / 6, 0)) * _t(Vector3(0, 0.27, 0.088)), Vector3(0.012, 0.16, 0.02), 0.004)
	k.tube("d", [Vector3(0, 0.335, 0.19), Vector3(0, 0.235, -2.0), Vector3(0, SHEAVE + 0.004, TIP + SHEAVE)], 0.012, 6)
	k.tube("d", [Vector3(0, SHEAVE + 0.004, TIP + SHEAVE), Vector3(0, SHEAVE * 0.72, TIP + SHEAVE * 0.29), Vector3(0, 0.0, TIP)], 0.012, 6)
	return k

static func _rope() -> P532.Kit532:
	var k := P532.Kit532.new()      # one metre of cable, stretched to length
	k.turn("d", [[0.012, -1.0], [0.012, 0.0]], Transform3D.IDENTITY, 8)
	return k

static func _hook() -> P532.Kit532:
	var k := P532.Kit532.new()      # the hook block: from the rope's end down to the hook
	k.turn("d", [[0.0, -0.05], [0.022, -0.045], [0.026, 0.0], [0.016, 0.03], [0.0, 0.03]], Transform3D.IDENTITY, 12)
	k.box("a", Vector3(0, -0.1, 0), Vector3(0.09, 0.12, 0.13), 0.03)
	k.turn("s", [[0.0, -0.19], [0.022, -0.19], [0.022, -0.15], [0.0, -0.15]], Transform3D.IDENTITY, 12)
	var arc := [Vector3(0, -0.17, 0)]
	for i in 9: arc.append(Vector3(0, -BLOCK + 0.035 - cos(TAU * (i / 12.0 + 0.44)) * -0.045, sin(TAU * (i / 12.0 + 0.44)) * 0.045))
	k.tube("s", arc, 0.014, 8)
	return k

static func _slings() -> P532.Kit532:
	var k := P532.Kit532.new()      # the slings, from the hook to eyes on the crate's top corners
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var c := Vector3(x * 0.46, CRATE + 0.03, z * 0.46)
			_bar(k, "d", Vector3(0, CRATE + SLING - 0.01, 0), c, 0.018)
			k.turn("s", [[0.0, 0.0], [0.05, 0.0], [0.05, 0.012], [0.02, 0.018], [0.018, 0.045], [0.0, 0.05]], _t(Vector3(c.x, CRATE - 0.005, c.z)), 12)
	k.turn("s", [[0.03, -0.012], [0.045, 0.0], [0.03, 0.012], [0.018, 0.0], [0.03, -0.012]], _t(Vector3(0, CRATE + SLING, 0), Vector3(0, 0, PI / 2)), 14)
	return k
