extends RefCounted
## g1086 (`--no-g1086` leaves it out; PC only): the wrench. The hints, the HUD and Dodger all speak of Vesk's wrench, but none was ever
## drawn: he swung whichever gun he was holding. Now it slides out of his fist for a swing, the slam and a wrench vault, and back in at
## the end; the gun is out of sight meanwhile. A shot fired in the middle of a swing brings the gun straight back.
## g1114 (2026-12-24, Spencer's pick "Pipe Wrench Rig"): a heavy pipe wrench with toothed jaws and a worn steel handle, a small power cell
## strapped to it and cables from the cell to the jaws. On the last blow of a combo a short cyan arc jumps between the teeth. His hand has
## no finger bones, so it stayed open round the handle: while the wrench is out he wears a copy of his skin with the fist closed (fist.gd).
## f1143 (`--no-f1143`): one shot fired in a swing hid the wrench in every later swing, slam and vault as well (`shot` was only cleared while
## the wrench was still sliding in, and a shot puts it away at once). Now it is cleared when the swing ends, and the recoil of the last shot
## BEFORE a swing (about 0.1 s) no longer counts as a shot fired in it.
## Only what is drawn: reach, damage, timing, the muzzle and the swings are the same (the gun's holder stays where it was, unseen).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1086") and preload("res://scripts/device.gd").tier() == "pc"
static var F1143: bool = not OS.get_cmdline_user_args().has("--no-f1143")
const G784 := preload("res://scripts/level/g784/g784.gd")
const Gun506 := preload("res://scripts/level/gun506/gun506.gd")
const A11Y := preload("res://scripts/level/a11y495/a11y495.gd")
const Fist := preload("res://scripts/level/g1086/fist.gd")
const OUT := 0.05           # s to slide out, and back in
const LONG := 0.8           # m from his fist to the top of the hook
const HELMET := Vector2(0.12, 0.27)      # how far above the head's bone the middle of the helmet is, and how far from it the wrench stays
const TILT := 0.6           # rad, the most it tips aside for the helmet
static var _head := -1
const ARC := 0.24           # s the arc between the teeth lasts
const HEAD := Transform3D(Basis(Vector3(1.16, 0, 0), Vector3(0, 1.16, 0), Vector3(0, 0, 1.16)), Vector3(0, 0, -0.0528))      # everything past the cell a sixth bigger: a heavy head
static var _parts: Array = []       # [name, mesh, material]
static var _arcs: Array = []        # the arc in three shapes
static var _arc_mat: StandardMaterial3D

## player._build_weapons, dome hero only
static func build(p: Node3D) -> void:
	if not ON: return
	if _parts.is_empty(): _make()
	var w := Node3D.new(); w.name = "Wpn_wrench"; w.top_level = true; w.visible = false
	for part: Array in _parts:
		var mi := MeshInstance3D.new(); mi.name = part[0]; mi.mesh = part[1]; mi.material_override = part[2]; w.add_child(mi)
	var arc := MeshInstance3D.new(); arc.name = "arc"; arc.mesh = _arcs[0]; arc.material_override = _arc_mat; arc.visible = false
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; w.add_child(arc)
	p.body.add_child(w); p.set_meta("g1086", w); w.set_meta("k", 0.0); w.set_meta("shot", false); w.set_meta("arc", -1.0); w.set_meta("kick", INF)
	Fist.build(p)

## every part with its material, for the drawing behind the title (o727)
static func looks() -> Array:
	if _parts.is_empty(): _make()
	return _parts + [["arc", _arcs[0], _arc_mat]]

## player._update_weapon, after the gun was placed
static func step(p: Node3D, dt: float) -> void:
	if not ON or not p.has_meta("g1086"): return
	var w: Node3D = p.get_meta("g1086")
	var busy: bool = p.melee_t > OUT or p.slam != 0 or p.vault_dur > 0.0
	var k: float = w.get_meta("k")
	var was: float = w.get_meta("kick") if F1143 else 0.0      # the recoil a step ago: only a new shot makes it grow
	if busy: w.set_meta("kick", p.weapon_kick)
	else: w.set_meta("kick", INF)
	if not busy and F1143: w.set_meta("shot", false)
	if not busy and k <= 0.0: return
	if not busy: w.set_meta("shot", false)
	elif p.weapon_kick > 0.3 and p.weapon_kick > was: w.set_meta("shot", true)
	var shot: bool = w.get_meta("shot")
	k = move_toward(k, 1.0 if busy and not shot else 0.0, dt / OUT) if not shot else 0.0
	w.set_meta("k", k)
	var gun: Node3D = p.weapon_models.get(p.held_weapon)
	w.visible = k > 0.0 and gun != null and gun.visible
	for id: String in p.weapon_models:
		for c: Node3D in p.weapon_models[id].get_children(): c.visible = k <= 0.0 or not w.visible
	Fist.close(p, w.visible)
	_arc_step(p, w, dt)
	if not w.visible: return
	if p.lancer_fx.visible: p.lancer_fx.visible = false
	var sk: Skeleton3D = p.skel
	var h := (sk.global_transform * sk.get_bone_global_pose(sk.get_bone_parent(p.gun_bone))).orthonormalized()
	var out := _clear(p, h * Fist.GRIP, h.basis * Fist.DIR)
	var flat := (h.basis * Vector3(0, 0, -1)).slide(out).normalized()
	w.global_transform = Transform3D(Basis(flat.cross(out), flat, out * lerpf(0.3, 1.0, k)), h * Fist.GRIP)

## in the wind-up of the first swing his fist passes close by his helmet, and in the finisher close to the floor: the wrench tips aside in
## his fist just enough to miss them
static func _clear(p: Node3D, at: Vector3, out: Vector3) -> Vector3:
	var sk: Skeleton3D = p.skel
	if _head < 0: _head = sk.find_bone("head")
	var to := (sk.global_transform * sk.get_bone_global_pose(_head)).origin + Vector3(0, HELMET.x, 0) - at
	var far := to.length()
	if far > 0.01 and far < LONG + HELMET.y:
		var turn := minf(asin(minf(HELMET.y / far, 1.0)) - out.angle_to(to), TILT)
		var axis := to.cross(out)
		if turn > 0.0 and axis.length() > 0.001: out = out.rotated(axis.normalized(), turn * clampf((LONG + HELMET.y - far) / 0.2, 0.0, 1.0))
	if p.grounded:
		var low: float = (p.global_position.y + 0.07 - at.y) / LONG
		if out.y < low: out = (Vector3(out.x, 0, out.z).normalized() * sqrt(1.0 - low * low) + Vector3(0, low, 0)) if low < 0.5 else out
	return out

## the last blow of a combo: one arc between the teeth from the moment the blow can land, up at once and out again. A single swell a
## combo (they are over a second apart), so no flicker; with FLASHING LIGHTS on REDUCED it is dimmer and keeps one shape.
static func _arc_step(p: Node3D, w: Node3D, dt: float) -> void:
	var t: float = w.get_meta("arc")          # s since it jumped; -1 = ready, -2 = this swing had its own
	if p.combo != 3 or p.melee_t <= 0.0 or p.melee_hit > 0.0: t = -1.0
	elif t == -1.0: t = 0.0
	elif t >= 0.0: t += dt
	if t > ARC: t = -2.0
	w.set_meta("arc", t)
	var arc: MeshInstance3D = w.get_node("arc")
	arc.visible = t >= 0.0 and w.visible
	if not arc.visible: return
	var calm := A11Y.calm()
	arc.mesh = _arcs[0 if calm else mini(int(t / ARC * 3.0), 2)]
	_arc_mat.albedo_color = Color(1.5, 1.5, 1.5, (0.45 if calm else 1.0) * minf(1.0, 0.5 + t / 0.04) * clampf((ARC - t) / 0.12, 0.0, 1.0))

static func _paint(n: String, c: Color, metal: float, rough: float, look: Array) -> Material:
	var m := StandardMaterial3D.new(); m.resource_name = n; m.albedo_color = c; m.metallic = metal; m.roughness = rough
	return Gun506._mat(m, look) if Gun506.ON else m

# ---- the shapes, metres; z runs from his fist to the jaws, x to the side the jaws bite on, y is up through the flat of the wrench
static func _make() -> void:
	var steel := _paint("wrench_steel", Color(0.4, 0.42, 0.45), 0.85, 0.45, [0.9, 0.0, 1.0])
	var dark := _paint("wrench_dark", Color(0.17, 0.18, 0.2), 0.7, 0.5, [1.0, 0.0, 1.0])
	var bright := _paint("wrench_bright", Color(0.72, 0.74, 0.76), 0.9, 0.32, [0.4, 0.0, 1.0])
	var brass := _paint("wrench_brass", Color(0.66, 0.43, 0.17), 0.8, 0.42, [0.35, 0.0, 1.0])
	var strap := _paint("wrench_strap", Color(0.86, 0.34, 0.08), 0.1, 0.55, [0.8, 0.0, 1.0])
	var rubber := _paint("wrench_grip", Color(0.06, 0.065, 0.075), 0.0, 0.8, [0.0, 0.0, 0.2])
	var glow := StandardMaterial3D.new(); glow.resource_name = "wrench_cell"; glow.albedo_color = Color(0.05, 0.3, 0.35); glow.roughness = 0.25
	glow.emission_enabled = true; glow.emission = Color(0.12, 0.75, 0.9); glow.emission_energy_multiplier = 1.5
	# the handle: a worn steel bar, a wrapped grip in the fist, a heavy foot with an eye to hang it by
	var bar := _along([[0.1, 0.024], [0.108, 0.029], [0.2, 0.028], [0.34, 0.031], [0.4, 0.034], [0.408, 0.03]], 5.0, 1.3)
	var rows := [[-0.15, 0.027]]
	for i in 43:
		var u := i / 42.0
		rows.append([-0.145 + 0.25 * u, 0.0335 - 0.0022 * absf(cos(u * PI * 9.0))])
	rows.append([0.11, 0.027])
	var foot := _along([[-0.2, 0.02], [-0.195, 0.03], [-0.186, 0.036], [-0.16, 0.036], [-0.15, 0.031], [-0.145, 0.026]], 4.0, 1.2)
	# the fixed jaw, forged in one with the neck
	var heel := _slab(_soft(PackedVector2Array([Vector2(-0.036, 0.33), Vector2(0.036, 0.33), Vector2(0.044, 0.395), Vector2(0.072, 0.42), Vector2(0.106, 0.428), Vector2(0.116, 0.445),
		Vector2(0.114, 0.482), Vector2(-0.018, 0.482), Vector2(-0.02, 0.44), Vector2(-0.036, 0.42)])), 0.036, 0.008)
	# the sliding jaw: a shank behind the neck and the hook over it
	var back := PackedVector2Array()
	for q: Vector3 in _curve([Vector3(0.126, 0, 0.602), Vector3(0.124, 0, 0.635), Vector3(0.098, 0, 0.68), Vector3(0.046, 0, 0.711), Vector3(-0.014, 0, 0.714), Vector3(-0.06, 0, 0.685),
		Vector3(-0.08, 0, 0.63), Vector3(-0.078, 0, 0.56)]): back.append(Vector2(q.x, q.z))
	var hook := _slab(_soft(PackedVector2Array([Vector2(-0.078, 0.31), Vector2(-0.032, 0.31), Vector2(-0.032, 0.57), Vector2(-0.012, 0.592), Vector2(0.112, 0.592)]) + back), 0.031, 0.009)
	heel = _moved(heel, HEAD); hook = _moved(hook, HEAD)
	# the housing that guides it: two bands with the adjusting nut between
	var bands := []
	for z: float in [0.345, 0.43]: bands.append(_moved(_shift(_along([[-0.014, 0.038], [-0.011, 0.042], [0.011, 0.042], [0.014, 0.038]], 6.0, 1.62), Vector3(-0.022, 0, z)), HEAD))
	var nut := _moved(_shift(_nut(0.046, 0.028, 30), Vector3(-0.055, 0, 0.3875)), HEAD)
	# the power cell on the back of the handle: two caps, a glowing core behind four rods, two straps round it and the bar
	var c := Vector3(-0.071, 0, 0.0)
	var core := _shift(_along([[0.196, 0.02], [0.2, 0.0235], [0.296, 0.0235], [0.3, 0.02]], 2.0, 1.0), c)
	var caps := []
	for z: Vector2 in [Vector2(0.168, 0.202), Vector2(0.294, 0.328)]:
		caps.append(_shift(_along([[z.x, 0.022], [z.x + 0.006, 0.031], [z.y - 0.006, 0.031], [z.y, 0.027]], 2.0, 1.0), c))
	var rods := []
	for i in 4:
		var q := Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 0.0265
		rods.append(_tube([c + Vector3(q.x, q.y, 0.195), c + Vector3(q.x, q.y, 0.301)], 0.0042))
	var straps := []
	for z: float in [0.186, 0.31]: straps.append(_shift(_along([[-0.009, 0.0355], [-0.0075, 0.0375], [0.0075, 0.0375], [0.009, 0.0355]], 3.2, 1.98), Vector3(-0.033, 0, z)))
	# the cables: from the cell's cap, one to each jaw, held by a brass boss at the end
	var cables := []; var bosses := []
	var ends := [[Vector3(-0.076, 0.012, 0.322), Vector3(-0.108, 0.03, 0.39), Vector3(-0.122, 0.028, 0.48), Vector3(-0.108, 0.018, 0.56), Vector3(-0.07, 0.024, 0.6), Vector3(-0.036, 0.03, 0.628)],
		[Vector3(-0.076, -0.012, 0.322), Vector3(-0.104, -0.036, 0.37), Vector3(-0.092, -0.052, 0.43), Vector3(-0.044, -0.056, 0.462), Vector3(0.012, -0.05, 0.468), Vector3(0.046, -0.034, 0.46)],
		[Vector3(-0.082, 0.0, 0.322), Vector3(-0.118, 0.002, 0.4), Vector3(-0.128, -0.006, 0.49), Vector3(-0.112, -0.016, 0.57), Vector3(-0.072, -0.026, 0.612), Vector3(-0.036, -0.03, 0.628)]]
	for e: Array in ends:
		for i in range(2, e.size()): e[i] = HEAD * (e[i] as Vector3)
		cables.append(_tube(_curve(e), 0.0078))
		var tip: Vector3 = e[-1]; var side := signf(tip.y)
		bosses.append(_shift(_turned(_along([[0.0, 0.018], [0.004, 0.0195], [0.01, 0.0195], [0.013, 0.015]], 2.0, 1.0), Basis(Vector3.RIGHT, -PI * 0.5 * side)), Vector3(tip.x, side * (0.039 if tip.z < 0.5 else 0.033), tip.z)))
	var teeth := [_moved(_slab(_teeth(-0.012, 0.112, 0.474, 0.0135), 0.029, 0.0015), HEAD), _moved(_slab(_teeth(-0.004, 0.116, 0.6, -0.0135), 0.025, 0.0015), HEAD)]
	_parts = [["bar", _join([bar, foot, heel]), steel], ["hook", _join([hook] + rods), dark], ["bands", _join(bands), steel], ["teeth", _join(teeth), bright],
		["brass", _join([nut] + caps + bosses), brass], ["straps", _join(straps), strap], ["rubber", _join([_along(rows, 2.4, 1.08)] + cables), rubber], ["cell", core, glow]]
	_arc_mat = StandardMaterial3D.new(); _arc_mat.resource_name = "wrench_arc"; _arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED; _arc_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new(); rng.seed = 1114
	for i in 3: _arcs.append(_arc(rng))

static func _join(ms: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for m: ArrayMesh in ms: st.append_from(m, 0, Transform3D.IDENTITY)
	return st.commit()

static func _shift(m: ArrayMesh, by: Vector3) -> ArrayMesh: return _moved(m, Transform3D(Basis.IDENTITY, by))
static func _turned(m: ArrayMesh, b: Basis) -> ArrayMesh: return _moved(m, Transform3D(b, Vector3.ZERO))
static func _moved(m: ArrayMesh, x: Transform3D) -> ArrayMesh:
	var st := SurfaceTool.new(); st.append_from(m, 0, x); return st.commit()

## an outline with its corners rounded a little, inner ones too
static func _soft(o: PackedVector2Array) -> PackedVector2Array:
	var s := o
	if Geometry2D.is_polygon_clockwise(s): s.reverse()
	for by: float in [0.01, -0.02, 0.01]: s = Geometry2D.offset_polygon(s, by, Geometry2D.JOIN_ROUND)[0]
	var r := PackedVector2Array()                   # no crumbs
	for q in s: if r.is_empty() or r[-1].distance_to(q) > 0.0025: r.append(q)
	if r[0].distance_to(r[-1]) < 0.0025: r.remove_at(r.size() - 1)
	if Geometry2D.is_polygon_clockwise(r): r.reverse()
	return r

## a row of saw teeth from x0 to x1; they stand up from z by `tall` (below zero: down)
static func _teeth(x0: float, x1: float, z: float, tall: float) -> PackedVector2Array:
	var n := 7; var o := PackedVector2Array([Vector2(x1, z), Vector2(x0, z)])
	for i in n:
		var a := lerpf(x0, x1, float(i) / n); var w := (x1 - x0) / n
		for q in [Vector2(a, z + tall * 0.55), Vector2(a + w * 0.62, z + tall * 1.45), Vector2(a + w * 0.74, z + tall * 1.45)]: o.append(q)
	o.append(Vector2(x1, z + tall * 0.55))
	if Geometry2D.is_polygon_clockwise(o): o.reverse()
	return o

## the knurled nut: a ring of flat ridges round z
static func _nut(r: float, half: float, ridges: int) -> ArrayMesh:
	var o := PackedVector2Array()
	for i in ridges:
		for q: Array in [[0.0, 1.0], [0.5, 1.0], [0.62, 0.9], [0.88, 0.9]]: o.append(Vector2.from_angle(TAU * (i + float(q[0])) / ridges) * r * float(q[1]))
	return _turned(_slab(o, half, 0.004), Basis(Vector3.RIGHT, PI * 0.5))

static func _curve(e: Array) -> Array:
	var out := []; var n := e.size()
	for i in n - 1:
		for k in 6: out.append((e[i] as Vector3).cubic_interpolate(e[i + 1], e[maxi(i - 1, 0)], e[mini(i + 2, n - 1)], k / 6.0))
	out.append(e[-1]); return out

static func _tube(pts: Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.UP; var n := pts.size(); const S := 10
	for i in n:
		var t: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - pts[maxi(i - 1, 0)]).normalized()
		side = side.slide(t).normalized() if absf(side.dot(t)) < 0.98 else Vector3.RIGHT.slide(t).normalized()
		var up := t.cross(side)
		for s in S:
			var nn := side * cos(TAU * s / S) + up * sin(TAU * s / S)
			st.set_normal(nn); st.add_vertex((pts[i] as Vector3) + nn * r)
	for i in n - 1:
		for s in S:
			var a := i * S + s; var b := i * S + (s + 1) % S
			for q in [a, a + S, b, b, a + S, b + S]: st.add_index(q)
	return st.commit()

## one arc from the lower teeth to the upper ones: a bright thread in a soft sleeve, each drawn in two planes so that it shows from every side
static func _arc(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bolt in 2:
		var x := rng.randf_range(0.05, 0.1) if bolt == 0 else rng.randf_range(0.0, 0.05)
		var a := Vector3(x, rng.randf_range(-0.012, 0.012), 0.492); var b := Vector3(x + rng.randf_range(-0.02, 0.02), rng.randf_range(-0.012, 0.012), 0.582)
		var pts := [a]
		for i in range(1, 7): pts.append(a.lerp(b, i / 7.0) + Vector3(rng.randf_range(-0.017, 0.017), rng.randf_range(-0.014, 0.014), 0))
		pts.append(b)
		for look: Array in [[0.026, Color(0.05, 0.75, 1.0, 0.5)], [0.0055, Color(0.6, 1.0, 1.0, 1.0)]]:
			for across: Vector3 in [Vector3.RIGHT, Vector3.UP]:
				for i in pts.size() - 1:
					var p: Vector3 = pts[i]; var q: Vector3 = pts[i + 1]; var s := across * float(look[0]); var c: Color = look[1]; var o := Color(c, 0.0)
					for half: float in [-1.0, 1.0]:
						for v: Array in [[p, c], [p + s * half, o], [q + s * half, o], [p, c], [q + s * half, o], [q, c]]: st.set_color(v[1]); st.add_vertex(v[0])
	return _moved(st.commit(), HEAD)

static func _along(rows: Array, power: float, wide: float) -> ArrayMesh:
	var a := G784._sweep(rows, power, wide, 28).surface_get_arrays(0)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var v: PackedVector3Array = a[k]
		for i in v.size(): v[i] = Vector3(-v[i].z, v[i].y, v[i].x)
		a[k] = v
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]              # (g784's solids are wound the other way round, so one looked into them)
	for i in range(0, ix.size(), 3): var q := ix[i]; ix[i] = ix[i + 1]; ix[i + 1] = q
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## a flat piece `half` thick each way with rounded edges
static func _slab(o: PackedVector2Array, half: float, round_: float) -> ArrayMesh:
	var n := o.size()
	var en := PackedVector2Array(); var vn := PackedVector2Array()
	for i in n: var e := (o[(i + 1) % n] - o[i]).normalized(); en.append(Vector2(e.y, -e.x))       # outward, the outline runs anticlockwise
	for i in n: vn.append((en[i] + en[(i + n - 1) % n]).normalized())
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := []                                   # [inset, height, normal out, normal up]
	for i in 6: var a := PI * 0.5 * i / 5.0; prof.append([round_ * (1.0 - sin(a)), half - round_ + round_ * cos(a), sin(a), cos(a)])
	for i in range(5, -1, -1): prof.append([prof[i][0], -prof[i][1], prof[i][2], -prof[i][3]])
	for r in prof.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var q := []
			for c: Array in [[r, i], [r, j], [r + 1, j], [r + 1, i]]:
				var f: Array = prof[c[0]]; var w: Vector2 = o[c[1]] - vn[c[1]] * f[0]
				var nn: Vector2 = vn[c[1]] if vn[c[1]].dot(en[i]) > 0.85 else en[i]
				q.append([Vector3(w.x, f[1], w.y), Vector3(nn.x * f[2], f[3], nn.y * f[2]).normalized()])
			for c in [0, 2, 1, 0, 3, 2]: st.set_normal(q[c][1]); st.add_vertex(q[c][0])
	var inner := PackedVector2Array()
	for i in n: inner.append(o[i] - vn[i] * round_)
	var tri := Geometry2D.triangulate_polygon(o)       # (the inner line may cross itself by a hair, which it refuses)
	for side in [1.0, -1.0]:
		for t in range(0, tri.size(), 3):
			var v := [inner[tri[t]], inner[tri[t + 1]], inner[tri[t + 2]]]
			var cw: bool = (v[1] - v[0]).cross(v[2] - v[0]) > 0.0
			if cw != (side > 0.0): v.reverse()
			for q: Vector2 in v: st.set_normal(Vector3(0, side, 0)); st.add_vertex(Vector3(q.x, half * side, q.y))
	st.index(); return st.commit()
