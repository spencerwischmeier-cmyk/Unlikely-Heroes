extends RefCounted
## bird513: the birds look like birds up close. PC only; `--no-bird513` = off.
## The sparrows, pigeons and gulls birds377 flies were a ball for a body, a ball for a head and two boards for wings. Each
## now has a shaped body that runs from beak to tail, eyes, legs with toes, feathered wings and its own plumage (pigeon: a
## green sheen on the neck and two wing bars; sparrow: dark back, pale breast; gull: white, grey wings, black tips).
## A sitting bird has its wings folded along its sides; a flying one its neck forward, legs away and wings spread, on the same
## wing pivots, so every beat, glide, bank, hop and peck is birds377's as before. One vertex-coloured material for all.
## Hooks: birds377.gd _init_bird, _wings, _idle (perched birds) and _adopt (circling ones).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-bird513") and Device.tier() == "pc"
static var _mat: StandardMaterial3D
static var _cache := {}
const K := preload("res://scripts/level/load614/load614_mesh.gd")

## back, belly, head, neck, wing, wing tip, bar, beak, legs
const LOOK := {
	pigeon = [Color("8b94a1"), Color("a3abb5"), Color("66717f"), Color("5a8a78"), Color("a0a8b3"), Color("4a525d"), Color("3d444e"), Color("4d4a4c"), Color("c8606a")],
	dove = [Color("cbc4b4"), Color("ece6da"), Color("dcd5c6"), Color("b9a9a4"), Color("d6cfbf"), Color("94897b"), Color("a79c8c"), Color("5a5250"), Color("c8606a")],
	sparrow = [Color("7a5c42"), Color("cdbda3"), Color("8a5a3a"), Color("b59c80"), Color("73543c"), Color("4a382b"), Color("dccdb2"), Color("4c4038"), Color("a87a5c")],
	gull = [Color("d8dcdf"), Color("f2f1ec"), Color("f4f3ee"), Color("f2f1ec"), Color("97a2ae"), Color("2b2f35"), Color("eceae4"), Color("f0a436"), Color("e8a060")],
	dark = [Color("4b4346"), Color("5a5154"), Color("463e42"), Color("4d5058"), Color("4b4347"), Color("2f2a2d"), Color("4b4347"), Color("37302f"), Color("5a4a44")],
}

static func mat() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new(); _mat.vertex_color_use_as_albedo = true; _mat.vertex_color_is_srgb = true
		_mat.roughness = 0.82; _mat.metallic_specular = 0.35
	return _mat

# ---------------------------------------------------------------- shapes (forward -Z, feet at the origin, 0.4 m long)
class Hide513:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	## rings of points (each ring the same length, closed: first point repeated last), smooth over the whole sheet
	func sheet(rows: Array, cols: Array, closed := true) -> void:
		var w: int = rows[0].size(); var b := v.size()
		var ns := PackedVector3Array(); ns.resize(w * rows.size())
		for i in rows.size() - 1:
			for j in w - 1:
				var p: Vector3 = rows[i][j]; var q: Vector3 = rows[i + 1][j]; var r: Vector3 = rows[i][j + 1]; var s: Vector3 = rows[i + 1][j + 1]
				for tr in [[i * w + j, (i + 1) * w + j, i * w + j + 1, p, q, r], [(i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1, q, s, r]]:
					var fn: Vector3 = (tr[5] - tr[3]).cross(tr[4] - tr[3])
					if fn.length_squared() < 1e-16: continue
					for k in 3: ns[tr[k]] += fn; ix.append(b + int(tr[k]))
		for i in rows.size():
			if closed:
				var m := ns[i * w] + ns[i * w + w - 1]; ns[i * w] = m; ns[i * w + w - 1] = m
			for j in w:
				v.append(rows[i][j]); n.append(ns[i * w + j].normalized() if ns[i * w + j].length_squared() > 0.0 else Vector3.UP); c.append(cols[i][j])
	## a body along a line of [centre, half width, half height], coloured by paint(ring, angle: 0 = top)
	func loft(line: Array, paint: Callable, seg := 14) -> void:
		var rows := []; var cols := []
		for i in line.size():
			var a: Vector3 = line[maxi(i - 1, 0)][0]; var z: Vector3 = line[mini(i + 1, line.size() - 1)][0]
			var d := (z - a).normalized()
			var side := d.cross(Vector3.UP); side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
			var up := side.cross(d)
			var r := []; var k := []
			for j in seg + 1:
				var t := TAU * (j % seg) / seg
				r.append(line[i][0] + side * sin(t) * float(line[i][1]) + up * cos(t) * float(line[i][2]))
				k.append(paint.call(i, t if t <= PI else TAU - t))
			rows.append(r); cols.append(k)
		sheet(rows, cols)
	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

static func _head(s: Hide513, L: Array, at: Vector3, gull: bool) -> void:
	var bl := 0.052 if gull else 0.034
	s.loft([[at + Vector3(0, -0.004, 0.052), 0.0, 0.0], [at + Vector3(0, -0.002, 0.044), 0.03, 0.03], [at + Vector3(0, 0, 0.02), 0.05, 0.049], [at, 0.054, 0.052], [at + Vector3(0, -0.002, -0.026), 0.045, 0.043],
		[at + Vector3(0, -0.006, -0.046), 0.026, 0.026], [at + Vector3(0, -0.008, -0.055), 0.013, 0.014]], func(_i, _t): return L[2])
	s.loft([[at + Vector3(0, -0.008, -0.046), 0.016, 0.014], [at + Vector3(0, -0.01, -0.055 - bl * 0.5), 0.011, 0.011], [at + Vector3(0, -0.015, -0.055 - bl * 0.9), 0.006, 0.008], [at + Vector3(0, -0.022, -0.055 - bl), 0.0, 0.0]], func(_i, _t): return L[7], 8)
	for sd in [-1.0, 1.0]:
		var e := at + Vector3(sd * 0.041, 0.008, -0.02)
		var o := Vector3(sd * 0.9, 0.12, -0.42).normalized()
		s.loft([[e - o * 0.004, 0.011, 0.011], [e + o * 0.004, 0.009, 0.009], [e + o * 0.007, 0.004, 0.004], [e + o * 0.0075, 0.0, 0.0]], func(_i, _t): return Color(0.05, 0.045, 0.05), 8)

static func _tail(s: Hide513, L: Array, y: float, z: float) -> void:
	for sd in [1.0, -1.0]:      # upper and under side
		var rows := []; var cols := []
		for i in 5:
			var r := []; var k := []
			for j in 7:
				var u: float = (1.0 - j / 6.0 * 2.0) * sd
				r.append(Vector3(u * (0.03 + 0.032 * i / 4.0), y + 0.004 * sd * (1.0 - i / 5.0) - 0.006 * u * u, z + 0.034 * i - (0.012 * u * u if i == 4 else 0.0)))
				k.append((L[5] if i >= 3 else L[0]) if sd > 0.0 else L[1])
			rows.append(r); cols.append(k)
		s.sheet(rows, cols, false)

static func _legs(s: Hide513, L: Array, y: float) -> void:
	for sd in [-1.0, 1.0]:
		var x: float = sd * 0.034
		s.loft([[Vector3(x, y, 0.005), 0.012, 0.012], [Vector3(x, y * 0.5, 0.012), 0.006, 0.006], [Vector3(x, 0.004, 0.0), 0.006, 0.006]], func(_i, _t): return L[8], 6)
		for a in [-0.5, 0.0, 0.5, PI]:
			var d := Vector3(sin(a), 0, -cos(a)) * (0.032 if a != PI else 0.016)
			s.loft([[Vector3(x, 0.006, 0), 0.006, 0.006], [Vector3(x, 0.005, 0) + d * 0.6, 0.005, 0.005], [Vector3(x, 0.003, 0) + d, 0.0, 0.0]], func(_i, _t): return L[8], 5)

## sitting: chest up, head over it, wings folded, legs. Flying: stretched level
static func body(look: String, pose: String, with_head := true) -> ArrayMesh:
	var key := "%s|%s|%s" % [look, pose, with_head]
	if not _cache.has(key): _cache[key] = K.mesh("b513 " + key, _body.bind(look, pose, with_head))     # load614: kept on disk
	return _cache[key]
static func _body(look: String, pose: String, with_head: bool) -> ArrayMesh:
	var s := Hide513.new(); var L: Array = LOOK[look]; var gull := look == "gull"
	var sheen := look == "pigeon"
	var feather := func(t: float, _i: int) -> Color: return (L[0] as Color).lerp(L[1], smoothstep(1.2, 2.0, t))
	if pose == "fly":
		var line := [[Vector3(0, 0.12, 0.17), 0.0, 0.0], [Vector3(0, 0.12, 0.165), 0.028, 0.01], [Vector3(0, 0.116, 0.11), 0.05, 0.03], [Vector3(0, 0.11, 0.04), 0.073, 0.056], [Vector3(0, 0.108, -0.03), 0.078, 0.066],
			[Vector3(0, 0.115, -0.09), 0.068, 0.06], [Vector3(0, 0.128, -0.135), 0.05, 0.048], [Vector3(0, 0.14, -0.17), 0.043, 0.043], [Vector3(0, 0.146, -0.2), 0.036, 0.036]]
		s.loft(line, func(i, t): return L[3] if i >= 6 else feather.call(t, i))
		_head(s, L, Vector3(0, 0.148, -0.205), gull)
		_tail(s, L, 0.121, 0.11)
	else:
		var line := [[Vector3(0, 0.1, 0.17), 0.0, 0.0], [Vector3(0, 0.1, 0.165), 0.028, 0.01], [Vector3(0, 0.1, 0.11), 0.05, 0.03], [Vector3(0, 0.1, 0.05), 0.074, 0.056], [Vector3(0, 0.106, -0.02), 0.086, 0.075],
			[Vector3(0, 0.125, -0.08), 0.078, 0.075], [Vector3(0, 0.16, -0.115), 0.056, 0.056], [Vector3(0, 0.195, -0.13), 0.044, 0.044], [Vector3(0, 0.22, -0.138), 0.04, 0.04]]
		s.loft(line, func(i, t):
			if i >= 6: return (L[3] as Color).lerp(Color("7d6a94"), 0.55) if sheen and i == 6 else L[3]
			return feather.call(t, i))
		if with_head: _head(s, L, Vector3(0, 0.232, -0.15), gull)
		_tail(s, L, 0.1, 0.11)
		if pose == "sit":
			_legs(s, L, 0.05)
			for sd in [-1.0, 1.0]:      # the folded wing, its tip crossing over the tail
				var w := [[Vector3(sd * 0.066, 0.14, -0.1), 0.0, 0.0], [Vector3(sd * 0.071, 0.138, -0.092), 0.012, 0.026], [Vector3(sd * 0.079, 0.13, -0.05), 0.016, 0.046], [Vector3(sd * 0.08, 0.124, 0.0), 0.015, 0.05], [Vector3(sd * 0.07, 0.12, 0.05), 0.013, 0.044],
					[Vector3(sd * 0.063, 0.12, 0.07), 0.012, 0.04], [Vector3(sd * 0.055, 0.118, 0.09), 0.011, 0.034], [Vector3(sd * 0.038, 0.115, 0.135), 0.008, 0.02], [Vector3(sd * 0.016, 0.114, 0.19), 0.004, 0.008], [Vector3(sd * 0.012, 0.114, 0.2), 0.0, 0.0]]
				s.loft(w, func(i, _t): return L[5] if i >= 6 else (L[6] if i == 5 or (sheen and i == 3) else L[4]))
	return s.mesh()

## one spread wing out to side sd, root at the pivot, span 1: the arm bows forward to the wrist, then the hand sweeps back to
## the tip; the trailing edge is cut into feathers
static func wing(look: String, sd: float) -> ArrayMesh:
	var key := "w%s|%s" % [look, sd]
	if not _cache.has(key): _cache[key] = K.mesh("b513 " + key, _spread.bind(look, sd))     # load614: kept on disk
	return _cache[key]
static func _spread(look: String, sd: float) -> ArrayMesh:
	var s := Hide513.new(); var L: Array = LOOK[look]
	var gull := look == "gull"
	const NU := 22; const NV := 6
	for face in [1.0, -1.0]:
		var rows := []; var cols := []
		for i in NU + 1:
			var out := lerpf(-0.17, 1.0, float(i) / NU); var u := maxf(out, 0.0)      # (starts inside the body)
			var lead: float = -0.16 - 0.17 * sin(minf(u / 0.45, 1.0) * PI / 2.0) + maxf(u - 0.45, 0.0) * (0.75 if gull else 0.62)
			var chord: float = lerpf(0.5, 0.46, minf(u / 0.45, 1.0)) if u < 0.45 else 0.46 * pow(maxf(1.0 - (u - 0.45) / 0.55, 0.0), 0.62 if gull else 0.5)
			if i % 2 == 1: chord *= 0.9 if u > 0.4 else 0.95
			var r := []; var k := []
			for j in NV + 1:
				var q := float(j) / NV
				var th: float = 0.045 * (1.0 - u * 0.8) * sin(PI * pow(q, 0.55)) * 0.5
				var y: float = 0.05 * sin(PI * minf(u * 1.15, 1.0)) + 0.035 * sin(PI * q) * (1.0 - u) + th * face
				r.append(Vector3(out * sd, y, lead + chord * q))
				var col: Color = L[4]
				if u > (0.8 if gull else 0.62) and q > 0.15: col = L[5]
				elif q > 0.8: col = L[6] if gull else L[5]
				elif not gull and q > 0.5 and q < 0.62 and u < 0.6: col = L[6]
				if face < 0.0: col = col.lerp(L[1], 0.45)
				k.append(col)
			rows.append(r); cols.append(k)
		if face * sd < 0.0:
			for r in rows: r.reverse()
			for k in cols: k.reverse()
		s.sheet(rows, cols, false)
	return s.mesh()

static func _lone_head(look: String) -> ArrayMesh:
	var key := "head|" + look
	if not _cache.has(key):
		_cache[key] = K.mesh("b513 " + key, func() -> Mesh: var sk := Hide513.new(); _head(sk, LOOK[look], Vector3.ZERO, true); return sk.mesh())
	return _cache[key]

## first615: every shape the birds below take, with the level instead of when they come
static func draw_all() -> void:
	if not ON: return
	for look: String in ["gull", "pigeon", "dove", "sparrow", "dark"]:
		if look != "dark": body(look, "sit")
		body(look, "fly"); wing(look, -1.0); wing(look, 1.0)
	body("gull", "sit", false); body("gull", "stand", false); _lone_head("gull")

# ---------------------------------------------------------------- putting them on
static func _hide(n: Node, keep: Array = []) -> void:      # (hidden, not freed: their own systems may still know them)
	for c in n.get_children():
		if c is MeshInstance3D and not (c in keep): c.visible = false
		_hide(c, keep)

static func _put(to: Node3D, m: Mesh, sc: Vector3, turn: bool, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = "B513"; mi.mesh = m; mi.material_override = mat()
	mi.transform = Transform3D(Basis(Vector3.UP, PI if turn else 0.0) * Basis.from_scale(sc), Vector3.ZERO)
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi); return mi

## the spread wing on pivot p (sd: the side it is on, in its parent), facing +Z when turn
static func _wing(p: Node3D, look: String, sd: float, span: float, turn: bool) -> void:
	_put(p, wing(look, -sd if turn else sd), Vector3(span, span * 0.8, span * 0.62), turn, false)

static func _side(p: Node3D) -> float: return -1.0 if p.position.x < 0.0 else 1.0

## a perched bird birds377 has just taken over (or made)
static func perched(b: Dictionary) -> void:
	if not ON or b.wl == null or b.wr == null: return
	var n: Node3D = b.n
	var look := "gull"; var s := 1.0; var span := 0.36
	match b.sys:
		"Life48", "Life70", "Life102":
			look = "pigeon"
			for c in n.get_children():
				if c is MeshInstance3D and c.material_override is StandardMaterial3D:
					var a: Color = c.material_override.albedo_color
					look = "dove" if a.v > 0.7 else ("sparrow" if a.r > a.b + 0.03 else "pigeon"); break
			if look == "sparrow": s = 0.86; span = 0.3
		"Pigeons": look = "pigeon"; s = 1.02; span = 0.34
		"Life163": s = 1.24; span = 0.46
		"SkyPolish": s = 1.08; span = 0.4
	var turn: bool = b.fwd > 0.0
	_hide(n)
	var own_head: bool = b.sys == "Life163"
	b.b513_sit = _put(n, body(look, "sit", not own_head), Vector3.ONE * s, turn, true)
	b.b513_fly = _put(n, body(look, "stand" if own_head else "fly", not own_head), Vector3.ONE * s, turn, true)
	if own_head:
		(b.d.head as Node3D).position = Vector3(0, 0.232, -0.15) * s
		_put(b.d.head, _lone_head(look), Vector3.ONE * s, false, true)
	_wing(b.wl, look, _side(b.wl), span, turn); _wing(b.wr, look, _side(b.wr), span, turn)
	b.b513_up = 2
	show(b, true)

## a bird placed a little over the floor comes down onto it (now that it has feet)
static func stand(n: Node3D, mask: int) -> void:
	if not ON: return
	var p := n.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), p - Vector3(0, 0.15, 0)); q.collision_mask = mask
	var h := n.get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and (h.position as Vector3).y < p.y: n.global_position.y = h.position.y

## folded or spread
static func show(b: Dictionary, sitting: bool) -> void:
	if not b.has("b513_up") or b.b513_up == int(sitting): return
	b.b513_up = int(sitting)
	(b.b513_sit as Node3D).visible = sitting; (b.b513_fly as Node3D).visible = not sitting
	(b.wl as Node3D).visible = not sitting; (b.wr as Node3D).visible = not sitting

## a circling bird (c: birds377's entry)
static func circling(c: Dictionary) -> void:
	if not ON or c.wl == null or c.wr == null: return
	var n: Node3D = c.n
	var look := "gull"; var s := 1.7; var span := 0.85; var turn := false
	match c.sys:
		"PlazaFlock":
			look = "dark"; s = 1.1; span = 0.55; turn = true
			for w in [c.wl, c.wr]: w.mesh = null; w.position.x = signf(w.position.x) * 0.05      # beat from the shoulder
		"GardenLife": s = 1.9; span = 1.0
		"TerraceLife": s = 1.6; span = 0.8
	_hide(n, [c.wl, c.wr])
	var bd := _put(n, body(look, "fly"), Vector3.ONE * s, turn, false)
	bd.position.y = -0.12 * s
	_wing(c.wl, look, -1.0, span, turn); _wing(c.wr, look, 1.0, span, turn)

## one of life48's and life70's birds that birds377 is flying: their rule that hides anything 24 m above or below Vesk
## would make it vanish out of the air on a high climb
static func aloft(it: Dictionary) -> bool:
	return ON and it.k == "bird" and it.get("b377", false) and int(it.state) == 1
