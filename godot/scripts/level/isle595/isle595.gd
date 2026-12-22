extends RefCounted
## isle595 (`--no-isle595` leaves it out; PC only): the five floating islets round the Roof Gardens (gardens/garden_kit.gd
## islet()) were a smooth nine-sided cone with four smaller cones stuck in it and a flat green lid.
## Now: rock broken into layers with ledges and undercuts, turf that rolls over the edge in uneven tongues, tufts, a few
## hanging roots. Same places, sizes and colours; the trees and the waterfall are not touched, nor the kit's random draws.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-isle595") and preload("res://scripts/device.gd").tier() == "pc"
const L582 := preload("res://scripts/level/lily582/lily582.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
static var _kept := {}

## `cone` is 1.8 r high round its middle, the `chunks` 1.0 r, the `cap` a 0.4 m lid of radius r.
static func dress(cone: MeshInstance3D, chunks: Array, cap: MeshInstance3D, r: float) -> void:
	if not ON: return
	var rng := RandomNumberGenerator.new(); rng.seed = 5950 + int(r * 100.0)
	var stone := _paint("stone", cone.material_override); var turf := _paint("turf", cap.material_override)
	cone.mesh = _rock(rng, r, r * 0.12, r * 1.8, 26, 9); cone.material_override = stone
	for c: MeshInstance3D in chunks: c.mesh = _rock(rng, r * 0.35, r * 0.04, r, 11, 5); c.material_override = stone
	cap.mesh = _turf(rng, r); cap.material_override = turf
	preload("res://scripts/level/g653/g653.gd").lid(cap)   # g653: the turf throws its shadow on the rock (PC)
	var st := J535._tool()
	for i in 7:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 7.0; var o := Vector3(cos(a), 0, sin(a)); var ln := r * rng.randf_range(0.25, 0.55); var side := Vector3(-o.z, 0, o.x) * rng.randf_range(-0.12, 0.12) * r
		L582._tube(st, [o * r * 0.93, o * r * 0.99 + Vector3(0, -ln * 0.3, 0), o * r * 0.95 + side + Vector3(0, -ln * 0.7, 0), o * r * 0.9 + side * 0.4 + Vector3(0, -ln, 0)], [r * 0.018, r * 0.014, r * 0.009, r * 0.003])
	var roots := MeshInstance3D.new(); roots.mesh = st.commit(); roots.material_override = stone; roots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap.get_parent().add_child(roots)

## The kit's own material, coloured by the mesh.
static func _paint(key: String, from: Material) -> Material:
	if not _kept.has(key):
		var m := (from as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
		if key == "turf": m.albedo_color = Color.WHITE; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_kept[key] = m
	return _kept[key]

static func _rock(rng: RandomNumberGenerator, top: float, tip: float, h: float, sides: int, layers: int) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var ribs := []; var turn := []      # how far each side stands out, the same all the way down
	for i in sides: ribs.append(rng.randf_range(0.86, 1.08)); turn.append(TAU * (i + rng.randf_range(-0.28, 0.28)) / sides)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * top * 0.12
	var dip := rng.randf() * TAU; var step := []      # the layers lie at a slant and jump at a few cracks
	for i in sides: step.append(h * (0.035 * sin(turn[i] + dip) + 0.02 * sin(turn[i] * 3.0 + dip * 2.0) + (0.03 if posmod(i, 7) < 3 else 0.0)))
	var rings := []; var tones := []; var t := 0.0
	for k in layers:
		var next := 1.0 if k == layers - 1 else (k + 1.0 + rng.randf_range(-0.25, 0.25)) / layers
		var out := rng.randf_range(0.98, 1.09); var tone := rng.randf_range(0.78, 1.16)
		for e in [[t, out], [lerpf(t, next, 0.72), out * 1.03], [lerpf(t, next, 0.97), out * 0.9]]:
			var ring := []
			for i in sides:
				var rr: float = lerpf(top, tip, pow(e[0], 0.88)) * (e[1] if k > 0 or e[0] > 0.0 else 1.0) * (ribs[i] if k > 0 or e[0] > 0.0 else 0.98) * rng.randf_range(0.955, 1.045)
				ring.append(Vector3(cos(turn[i]) * rr, h * (0.5 - e[0]) + (0.0 if k == 0 and e[0] == 0.0 else rng.randf_range(-0.012, 0.012) * h + float(step[i]) * minf(1.0, e[0] * 5.0) * (1.0 - e[0])), sin(turn[i]) * rr) + lean * e[0] * e[0])
			rings.append(ring); tones.append([tone, tone * 0.98, tone * 0.62])
		t = next
	for k in rings.size() - 1:
		var part: int = k % 3; var deep := lerpf(1.0, 0.62, float(k) / rings.size())
		for i in sides:
			var j := (i + 1) % sides
			var g: float = tones[k][part] * deep * rng.randf_range(0.9, 1.08)
			if part == 2: g = tones[k][0] * deep * 1.2      # the top of the next ledge catches the light
			_quad(st, rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], Color(g, g * 0.985, g * 0.96))
	var last: Array = rings[-1]; var end := Vector3(0, -h * 0.53, 0) + lean
	for i in sides: _tri(st, last[i], last[(i + 1) % sides], end, Color(0.5, 0.48, 0.46))
	st.generate_normals(); return st.commit()

## Top at +0.2 as the lid had it, edge hanging down in tongues.
static func _turf(rng: RandomNumberGenerator, r: float) -> Mesh:
	const SIDES := 44
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	var hang := []; var w := rng.randf() * TAU
	for i in SIDES:
		var a := TAU * i / SIDES
		hang.append(r * (0.075 + 0.05 * sin(a * 5.0 + w) + 0.035 * sin(a * 11.0 + w * 2.0) + rng.randf_range(0.0, 0.05)))
	var nz := FastNoiseLite.new(); nz.seed = 595; nz.frequency = 0.55
	var rows := []; var tone := []
	for e in [[0.16, 0.32], [0.32, 0.3], [0.48, 0.29], [0.62, 0.27], [0.75, 0.25], [0.87, 0.22], [0.97, 0.16], [1.03, 0.02], [1.05, -1.0], [0.97, -1.2]]:
		var row := []; var tn := []
		for i in SIDES:
			var a := TAU * i / SIDES; var y: float = e[1] + (rng.randf_range(-0.05, 0.05) if e[1] > 0.2 else 0.0)
			if e[1] < 0.0: y = float(hang[i]) * float(e[1])
			var rr: float = r * e[0] * (1.0 + 0.012 * sin(a * 7.0 + w))
			row.append(Vector3(cos(a) * rr, y, sin(a) * rr)); tn.append(1.0 + 0.16 * nz.get_noise_2d(cos(a) * rr, sin(a) * rr) if e[1] >= 0.0 else rng.randf_range(0.66, 0.8))
		rows.append(row); tone.append(tn)
	var green := Color(0.36, 0.66, 0.3); var light := Color(0.5, 0.74, 0.32)
	var col := func(k: int, i: int) -> Color: return green.lerp(light, clampf(0.3 + nz.get_noise_2d(rows[k][i].x + 40.0, rows[k][i].z) * 1.4, 0.0, 1.0)) * float(tone[k][i])
	for i in SIDES:
		var j := (i + 1) % SIDES
		_smooth(st, [Vector3(0, 0.33, 0), rows[0][i], rows[0][j]], [green, col.call(0, i), col.call(0, j)])
		for k in rows.size() - 1:
			_smooth(st, [rows[k][i], rows[k + 1][i], rows[k + 1][j]], [col.call(k, i), col.call(k + 1, i), col.call(k + 1, j)])
			_smooth(st, [rows[k][i], rows[k + 1][j], rows[k][j]], [col.call(k, i), col.call(k + 1, j), col.call(k, j)])
	st.generate_normals()
	for i in int(r * 60.0):      # tufts, thicker towards the edge
		var a := rng.randf() * TAU; var d := r * (rng.randf_range(0.9, 1.02) if i % 2 == 0 else sqrt(rng.randf()) * 0.9)
		var at := Vector3(cos(a) * d, 0.1 if d > r * 0.9 else 0.22, sin(a) * d); var c := green.lerp(light, rng.randf()) * rng.randf_range(0.8, 1.15)
		for b in 4:
			var f := rng.randf() * TAU; var out := Vector3(cos(f), 0, sin(f)); var hi := rng.randf_range(0.22, 0.42); var wd := Vector3(-out.z, 0, out.x) * 0.045
			for v in [[at - wd, 0.7], [at + out * hi * 0.45 + Vector3(0, hi, 0), 1.15], [at + wd, 0.7]]:
				st.set_normal((Vector3.UP + out * 0.4).normalized()); st.set_color(Color(c.r * v[1], c.g * v[1], c.b * v[1])); st.add_vertex(v[0])
	return st.commit()

static func _smooth(st: SurfaceTool, p: Array, c: Array) -> void:
	for i in 3: st.set_color(Color(c[i].r, c[i].g, c[i].b)); st.add_vertex(p[i])

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col); _tri(st, a, c, d, col)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for v in [a, c, b]: st.set_color(col); st.add_vertex(v)
