extends RefCounted
## g656: stairs, ramps and kerbs of the routes and the Market Terrace up close (PC only; `--no-g656` = as before).
##   stairs  every step was a sharp box under a flat brass strip. Now a stone tread with a rounded nose, worn hollow where people
##           walk, chipped along the edge and laid in three stones; the brass is a ribbed grip strip that follows the wear.
##   ramp    the Scrapline Halt's ramp was one solid slab. Now a steel gangway: grip lines on the plate, bolted cleats rubbed
##           down in the middle, side channels and cross beams under it.
##   kerbs   one long box a side. The terrace's stone ones are cut into kerb stones with joints and chips, the halt's are rusty
##           steel lengths lapped and bolted, the market decks' brass trim comes in ribbed, screwed lengths.
## Shape only: the same materials, places and heights (nothing stands higher than 1.5 cm over the old faces), and no collider
## changes: Vesk walks the same invisible slopes. No random draws, so no other dressing moves.
const Device := preload("res://scripts/device.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const G811 := preload("res://scripts/level/g811/g811.gd")      # g811: the nose keeps one stone
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g656") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g656-log")
const Kept := preload("res://scripts/level/load614/load614_mesh.gd")   # o739
static var _made := {}

static func _h(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## a smooth wave of noise along x, 0..1
static func _n(x: float, s: float) -> float:
	var i := floorf(x); var f := x - i; f = f * f * (3.0 - 2.0 * f)
	return lerpf(_h(i, s), _h(i + 1.0, s), f)

## Pulls the outline `prof` (x = how far out, y = height; the way round that keeps the solid on its right) along +x through `xs`.
## `mod` moves each corner; both ends are closed. Corners round softly where faces meet at under 50 degrees.
static func sweep(st: SurfaceTool, xs: Array, prof: Array, mod: Callable, closed := false) -> void:
	var v: Array[Vector3] = []; var np := prof.size(); var nx := xs.size()
	for x: float in xs:
		for p: Vector2 in prof: v.append(mod.call(Vector3(x, p.y, p.x)))
	var tris: Array[Vector3i] = []
	for i in nx - 1:
		for j in (np if closed else np - 1):
			var a := i * np + j; var b := i * np + (j + 1) % np
			tris.append(Vector3i(a, b, b + np)); tris.append(Vector3i(a, b + np, a + np))
	for e in 2:      # the ends
		var o := e * (nx - 1) * np
		for j in range(1, np - 1): tris.append(Vector3i(o, o + j + 1, o + j) if e == 0 else Vector3i(o, o + j, o + j + 1))
	var fn: Array[Vector3] = []; var at: Array = []; at.resize(v.size())
	for i in v.size(): at[i] = []
	for k in tris.size():
		var t := tris[k]; fn.append((v[t.z] - v[t.x]).cross(v[t.y] - v[t.x]))      # Godot's front faces run clockwise
		for c in 3: at[t[c]].append(k)
	var one := J535._tool()
	for k in tris.size():
		if fn[k].length_squared() < 1e-14: continue
		var own := fn[k].normalized()
		for c in 3:
			var n := Vector3.ZERO
			for q: int in at[tris[k][c]]:
				if fn[q].normalized().dot(own) > 0.64: n += fn[q]
			one.set_normal(n.normalized()); one.set_uv(Vector2(v[tris[k][c]].x, v[tris[k][c]].z)); one.add_vertex(v[tris[k][c]])
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## the tool's mesh, with lighter versions for further off
static func _done(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); im.generate_lods(40.0, 25.0, [])
	return im.get_mesh()

# ------------------------------------------------------------------ stairs
const SLAB := 0.14      # the tread's thickness: the old block under it ends this much lower
const OUT := 0.03       # how far its nose stands out
const KINDS := 3

## how much lower the tread is at x (from the middle), z (from the nose inwards): 2.2 cm at the worst
static func _wear(x: float, z: float, w: float, k: int) -> float:
	var off := (float(k) - 1.0) * 0.07 * w
	return 0.022 * (0.7 + 0.15 * k) * exp(-pow((x - off) / (w * 0.23), 2.0)) * lerpf(1.0, 0.2, smoothstep(0.0, 0.45, z))

## one tread w wide, d deep, its top at y 0, its nose at -z
static func tread(w: float, d: float, k: int) -> Mesh:
	var key := "tread%.2f_%.2f_%d" % [w, d, k]
	if not _made.has(key): _made[key] = Kept.kept("g656 tread " + var_to_str([w, d, k]), _tread.bind(w, d, k))
	return _made[key]
static func _tread(w: float, d: float, k: int) -> Mesh:
	var hw := w * 0.5 + 0.015; var nose := -d * 0.5 - OUT
	var joints := [-hw / 3.0 + (k - 1) * 0.11, hw / 3.0 + (k - 1) * 0.08]
	var xs := [-hw, -hw + 0.015]; var m := 34
	for i in range(1, m):
		var x := lerpf(-hw, hw, float(i) / m)
		if joints.all(func(j: float) -> bool: return absf(j - x) > 0.03): xs.append(x)
	for j: float in joints: xs.append_array([j - 0.009, j, j + 0.009])
	var slot := w * 0.5 - 0.062      # the brass lies in a slot this long either way
	xs.append_array([-slot - 0.006, -slot, slot, slot + 0.006, hw - 0.015, hw]); xs.sort()
	var prof := [Vector2(d * 0.5, 0), Vector2(0.0, 0), Vector2(nose + 0.17, 0), Vector2(nose + 0.15, 0), Vector2(nose + 0.144, -0.001), Vector2(nose + 0.046, -0.001), Vector2(nose + 0.04, 0), Vector2(nose + 0.032, -0.003), Vector2(nose + 0.01, -0.013),
		Vector2(nose, -0.034), Vector2(nose, -0.108), Vector2(nose + 0.01, -0.13), Vector2(nose + 0.035, -SLAB), Vector2(d * 0.5, -SLAB)]
	var mod := func(p: Vector3) -> Vector3:
		var dn := p.z - nose
		var bed := absf(p.y + 0.001) < 0.0002 and absf(p.x) < slot + 0.001
		if p.y > -0.05: p.y -= _wear(p.x, dn, w, k)
		if bed: p.y -= 0.013
		var stone := 0.0      # each of the three stones lies a hair lower or higher than the next
		for j: float in joints: if p.x > j: stone += 1.0
		if p.y > -0.1: p.y -= 0.004 * _h(stone, k + 3.0)
		if dn < 0.05:
			var chip := maxf(0.0, _n(p.x * 13.0, k * 7.0 + 2.0) - 0.62) * 0.065      # knocked off here and there
			if dn > 0.02: chip *= 0.25      # the brass keeps its bed
			if p.y > -0.07: p.y -= chip * 0.7; p.z += chip
			p.z += (_n(p.x * 5.0, k + 11.0) - 0.5) * 0.006
		for j: float in joints:
			if absf(p.x - j) < 0.002: p.y -= 0.012 if p.y > -0.1 else 0.0; p.z += 0.012 if dn < 0.05 else 0.0
		if absf(p.x) > hw - 0.002:      # soft ends
			if p.y > -0.05: p.y -= 0.01
			if dn < 0.05: p.z += 0.01
		return p
	var st := J535._tool(); sweep(st, xs, prof, mod); st = G811.lip(st, nose)
	return _done(st)

## the brass strip let into it: a flat bed with four ribs, lying in the same hollow
static func strip(w: float, d: float, k: int) -> Mesh:
	var key := "strip%.2f_%.2f_%d" % [w, d, k]
	if not _made.has(key): _made[key] = Kept.kept("g656 strip " + var_to_str([w, d, k]), _strip.bind(w, d, k))
	return _made[key]
static func _strip(w: float, d: float, k: int) -> Mesh:
	var nose := -d * 0.5 - OUT; var hw := w * 0.5 - 0.07
	var prof := [Vector2(nose + 0.142, -0.02), Vector2(nose + 0.14, 0.004)]
	for r in 4:
		var z := nose + 0.125 - r * 0.02
		prof.append_array([Vector2(z + 0.007, 0.004), Vector2(z + 0.003, 0.0095), Vector2(z - 0.003, 0.0095), Vector2(z - 0.007, 0.004)])
	prof.append_array([Vector2(nose + 0.05, 0.004), Vector2(nose + 0.048, -0.02)])
	var xs := []
	for i in 25: xs.append(lerpf(-hw, hw, i / 24.0))
	var mod := func(p: Vector3) -> Vector3:
		var worn := exp(-pow(p.x / (w * 0.23), 2.0))
		if p.y > 0.005: p.y -= 0.0035 * worn      # the ribs are rubbed down in the middle
		p.y -= _wear(p.x, p.z - nose, w, k)
		return p
	var st := J535._tool(); sweep(st, xs, prof, mod)
	for s in [-1.0, 1.0]:
		var x: float = s * (hw - 0.03); J535._bolt(st, Vector3(x, 0.004 - _wear(x, 0.1, w, k), nose + 0.095), 0.011, 0.006, Vector3.UP)
	return _done(st)

## TK.stairs(): one step's tread and strip, `top` = the middle of its walking face
static func step(TK, i: int, top: Vector3, w: float, d: float, yaw: float, mat: String) -> void:
	var k := (i * 2 + int(_h(i, w) * 3.0)) % KINDS; var x := Transform3D(Basis(Vector3.UP, yaw), top)
	TK.add(tread(w, d, k), TK.mat(mat), x)
	TK.add(strip(w, d, k), TK.mat("brass"), x, false)

# ------------------------------------------------------------------ the ramp
## the slab (w x 0.3 x len, a ramp by its rotation) as a gangway: the same outline, open underneath
static func ramp(slab: MeshInstance3D, w: float, len: float) -> void:
	if not ON: return
	var st := J535._tool(); var T := 0.15
	J535._box(st, Vector3(w - 0.02, 0.05, len), Vector3(0, T - 0.025, 0), 0.006)
	for s in [-1.0, 1.0]:      # the side channels: a web and two flanges turned inwards
		J535._box(st, Vector3(0.03, 0.3, len), Vector3(s * (w * 0.5 - 0.015), 0, 0), 0.006)
		J535._box(st, Vector3(0.11, 0.025, len), Vector3(s * (w * 0.5 - 0.07), -T + 0.0125, 0), 0.006)
	var n := maxi(2, roundi(len / 1.6))
	for i in n + 1:
		var z := lerpf(-len * 0.5 + 0.06, len * 0.5 - 0.06, float(i) / n)
		J535._box(st, Vector3(w - 0.08, 0.14, 0.06), Vector3(0, T - 0.12, z), 0.006)
		for s in [-1.0, 1.0]:
			for y in [0.05, -0.05]: J535._bolt(st, Vector3(s * w * 0.5, y, z), 0.022, 0.014, Vector3(s, 0, 0))
	# grip lines between the cleats (which stand every len / int(len / 0.5) metres)
	var c := int(len / 0.5); var gap := len / c; var line := J535._tool()
	sweep(line, [-w * 0.5 + 0.2, -w * 0.18, w * 0.18, w * 0.5 - 0.2], [Vector2(0.012, 0), Vector2(0.006, 0.009), Vector2(-0.006, 0.009), Vector2(-0.012, 0)],
		func(p: Vector3) -> Vector3: return p - Vector3(0, 0.003 if absf(p.x) < w * 0.2 and p.y > 0.0 else 0.0, 0))
	line.index(); var lm := line.commit()
	for i in c:
		for q in 3: st.append_from(lm, 0, Transform3D(Basis.IDENTITY, Vector3(0, T, -len * 0.5 + (i + 0.25 * q - 0.0) * gap + (0.25 * gap if q > 1 else 0.0))))
	slab.mesh = _done(st)

## a cleat: the old bar (w x 0.04 x 0.08) with its shoulders sloped, worn low in the middle, bolted at both ends
static func cleat(mi: MeshInstance3D, w: float) -> void:
	if not ON: return
	var key := "cleat%.2f" % w
	if not _made.has(key):
		var xs := []
		for i in 13: xs.append(lerpf(-w * 0.5, w * 0.5, i / 12.0))
		var st := J535._tool()
		sweep(st, xs, [Vector2(0.046, -0.02), Vector2(0.04, 0.006), Vector2(0.026, 0.019), Vector2(-0.026, 0.019), Vector2(-0.04, 0.006), Vector2(-0.046, -0.02)],
			func(p: Vector3) -> Vector3:
				if p.y > 0.0: p.y -= 0.009 * exp(-pow(p.x / (w * 0.2), 2.0)) + 0.003 * _h(p.x * 9.0, 1.0); p.z *= 1.0 + 0.1 * (_h(p.x * 7.0, 2.0) - 0.5)
				return p)
		for s in [-1.0, 1.0]: J535._bolt(st, Vector3(s * (w * 0.5 - 0.09), 0.018, 0), 0.02, 0.012, Vector3.UP)
		_made[key] = _done(st); _made[key].set_meta("made556", true)      # y_junk_retrofit.gd: the yard's worn finish takes it
	mi.mesh = _made[key]

# ------------------------------------------------------------------ kerbs
## ground.gd, once it has given an island's edging its finish: `island` is the one it belongs to
static func kerb(g: MeshInstance3D, island: String) -> void:
	if not ON: return
	var steel := island == "junk_halt"
	if not steel and not (island == "terrace" or island.begins_with("tier")): return
	var s: Vector3 = (g.mesh as BoxMesh).size; var along_x := s.x >= s.z; var len := maxf(s.x, s.z)
	var w := minf(s.x, s.z); var h := s.y
	if len < 1.0 or w > 0.5: return
	var key := "kerb%s%s%.2f_%.2f_%.2f" % [steel, along_x, len, w, h]
	if not _made.has(key):
		var n := maxi(1, roundi(len / (2.4 if steel else 0.92))); var l := len / n
		var xs := []; var hw := w * 0.5; var hh := h * 0.5; var sd := 1.0 if along_x else 7.0
		for i in n:
			var a := -len * 0.5 + i * l
			if steel: xs.append_array([a, a + 0.006, a + l * 0.33, a + l * 0.66, a + l - 0.006])
			else:
				var c := a + l * (0.2 + 0.6 * _h(i, sd + 3.0))      # where this stone is chipped
				xs.append_array([a, a + 0.007, a + 0.03, c - 0.05, c - 0.018, c + 0.012, c + 0.04, a + l - 0.03, a + l - 0.007])
		xs.append(len * 0.5)
		var r := 0.008 if steel else 0.022
		var prof := [Vector2(hw, -hh), Vector2(hw, hh - r), Vector2(hw - r * 0.3, hh - r * 0.3), Vector2(hw - r, hh), Vector2(-hw + r, hh), Vector2(-hw + r * 0.3, hh - r * 0.3),
			Vector2(-hw, hh - r), Vector2(-hw, -hh)]
		var mod := func(p: Vector3) -> Vector3:
			var u := (p.x + len * 0.5) / l; var i := clampf(floorf(u + 0.0001), 0.0, n - 1.0); var at := (u - i) * l
			var up := p.y > hh - r - 0.001; var joint := at < 0.002 and i > 0.0
			if steel:
				if up: p.y -= 0.005 * fposmod(i, 2.0) + 0.002 * sd / 7.0      # lapped plates
				if joint: p.y -= 0.004 if up else 0.0; p.z *= 0.97
				return p
			if up: p.y -= 0.007 * _h(i, sd) + 0.0015 * _h(i, sd + 1.0) * at / l
			p.z += (_h(i, sd + 2.0) - 0.5) * 0.008
			if joint: p.y -= 0.014 if up else 0.0; p.z *= 0.92
			elif up and absf(p.z) > hw - r * 1.6 and (p.z > 0.0) == (_h(i, sd + 4.0) > 0.5):      # one knock a stone, on one side
				var d := at - l * (0.2 + 0.6 * _h(i, sd + 3.0))
				var c := (0.012 + 0.016 * _h(i, sd + 5.0)) * (1.0 if absf(d) < 0.02 else 0.0)
				p.y -= c * 0.7; p.z -= signf(p.z) * c
			return p
		var st := J535._tool(); sweep(st, xs, prof, mod, true)
		if steel:
			for i in n:
				for e in [0.09, l - 0.09]: for z in [-0.07, 0.07]:
					J535._bolt(st, Vector3(-len * 0.5 + i * l + e, hh - 0.007 * (i % 2), z), 0.018, 0.012, Vector3.UP)
		var m := _done(st)
		if not along_x:      # the row runs along z
			var t := J535._tool(); t.append_from(m, 0, Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)); m = _done(t)
		_made[key] = m
	g.mesh = _made[key]
	if LOG: print("[g656] kerb %s %.1f m at %s" % [island, len, g.global_position])

## terrace_layout._deck(): the brass edge trim (a box `size` at `at`) in ribbed lengths of about 1.5 m, two screws each
static func trim(TK, at: Vector3, size: Vector3) -> void:
	const LEN := 1.5
	if not _made.has("trim"):
		var prof := [Vector2(0.1, -0.08), Vector2(0.1, 0.066), Vector2(0.096, 0.076), Vector2(0.086, 0.08)]
		for r in 3:
			var z := 0.052 - r * 0.026
			prof.append_array([Vector2(z + 0.008, 0.08), Vector2(z + 0.004, 0.0745), Vector2(z - 0.004, 0.0745), Vector2(z - 0.008, 0.08)])
		prof.append_array([Vector2(-0.086, 0.08), Vector2(-0.096, 0.076), Vector2(-0.1, 0.066), Vector2(-0.1, -0.08)])
		var st := J535._tool()
		sweep(st, [-LEN * 0.5, -LEN * 0.5 + 0.005, LEN * 0.5 - 0.005, LEN * 0.5], prof, func(p: Vector3) -> Vector3:
			if absf(p.x) > LEN * 0.5 - 0.001: p.y -= 0.006 if p.y > 0.0 else 0.0; p.z *= 0.95
			return p, true)
		for s in [-1.0, 1.0]: J535._bolt(st, Vector3(s * 0.62, 0.08, -0.055), 0.012, 0.005, Vector3.UP)
		_made["trim"] = _done(st)
	var along_x := size.x > size.z; var len := maxf(size.x, size.z); var n := maxi(1, roundi(len / LEN))
	for i in n:
		var o := -len * 0.5 + (i + 0.5) * len / n; var turn := (PI if i % 2 == 1 else 0.0) + (0.0 if along_x else PI / 2)
		TK.add(_made["trim"], TK.mat("brass"), Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(len / n / LEN, 1, 1)), at + (Vector3(o, 0, 0) if along_x else Vector3(0, 0, o))), false)
