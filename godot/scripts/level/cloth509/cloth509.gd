extends RefCounted
## cloth509: the washing on the lines over the streets is washing (PC tier only; `--no-cloth509` = as before).
## The market's lines (terrace/tkit.gd laundry) and the ones on house fronts (env361_kit.gd laundry) carried plain
## one-colour rectangles, and the bunting was a bare flat triangle. Each piece keeps its place, size, colour and wind; only
## the mesh changes: shirts, trousers, dresses and towels with folds, hems and pegs, picked by the piece's proportions,
## and pennants with a stitched band and a crease. The shade is painted on the mesh. No textures, no colliders.
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-cloth509")
static var LOG := OS.get_cmdline_user_args().has("--cloth509-log")     # prints where each line hangs
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## a hanging panel: rows of [y, left x, right x, shade], `cols` cells across, pleated by `fold` metres
static func _panel(st: SurfaceTool, rows: Array, cols: int, fold: float, waves: float, phase: float, drop: float) -> void:
	var at := func(r: Array, i: int) -> Vector3:
		var t := float(i) / cols
		var hang := clampf(-float(r[0]) * 2.0, 0.15, 1.0)       # flat at the line, loose at the hem
		return Vector3(lerpf(r[1], r[2], t), float(r[0]) + drop, sin((t * waves + phase + float(r[0]) * 0.12) * TAU) * fold * hang)
	var nrm := func(r: Array, i: int) -> Vector3:
		var t := float(i) / cols
		var hang := clampf(-float(r[0]) * 2.0, 0.15, 1.0)
		var w := maxf(absf(float(r[2]) - float(r[1])), 0.05) * 0.55         # about the metres across, for the slope of the fold
		return Vector3(-cos((t * waves + phase + float(r[0]) * 0.12) * TAU) * fold * hang * TAU * waves / w, 0.0, 1.0).normalized()
	for j in rows.size() - 1:
		var a: Array = rows[j]; var b: Array = rows[j + 1]
		if is_equal_approx(a[0], b[0]): continue                 # two rows at one height = a sharp change of shade
		for i in cols:
			for c in [[a, i], [b, i + 1], [b, i], [a, i], [a, i + 1], [b, i + 1]]:
				var p: Vector3 = at.call(c[0], c[1])
				var g := float(c[0][3]) * (0.86 + 0.14 * clampf(p.z / maxf(fold, 0.001), -1.0, 1.0))
				st.set_color(Color(g, g, g)); st.set_normal(nrm.call(c[0], c[1])); st.add_vertex(p)

## a peg over the line at x: a thin dark clip
static func _peg(st: SurfaceTool, x: float, drop: float) -> void:
	for z: float in [0.012, -0.012]:
		var q := [Vector3(x - 0.02, 0.05 + drop, z), Vector3(x + 0.02, 0.05 + drop, z), Vector3(x + 0.02, -0.06 + drop, z), Vector3(x - 0.02, -0.06 + drop, z)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(0.42, 0.42, 0.42)); st.set_normal(Vector3(0, 0, signf(z))); st.add_vertex(q[k])

## a garment in the cloth card's unit space: x -0.5..0.5, top edge at y 0, hem at -1. `centred` puts the middle at y 0.
## `aspect` = width / height, `pick` any number that tells neighbours apart
static func garment(aspect: float, pick: int, centred := false) -> ArrayMesh:
	var kind := "towel"
	if aspect < 0.62: kind = ["trousers", "dress", "towel"][absi(pick) % 3]
	elif aspect < 1.25: kind = ["shirt", "shirt", "dress", "towel"][absi(pick) % 4]
	var key := "%s%s" % [kind, centred]
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 0.5 if centred else 0.0
	match kind:
		"shirt":
			_panel(st, [[0.0, -0.24, -0.1, 0.95], [-0.09, -0.27, -0.03, 1.0]], 2, 0.01, 1.0, 0.0, d)       # shoulders, either side of the neck
			_panel(st, [[0.0, 0.1, 0.24, 0.95], [-0.09, 0.03, 0.27, 1.0]], 2, 0.01, 1.0, 0.5, d)
			_panel(st, [[-0.005, -0.1, 0.1, 0.5], [-0.09, -0.04, 0.04, 0.45]], 2, 0.0, 1.0, 0.0, d)          # inside of the collar
			_panel(st, [[-0.09, -0.27, 0.27, 1.0], [-0.3, -0.27, 0.27, 1.0], [-0.65, -0.26, 0.26, 0.98], [-0.93, -0.29, 0.29, 0.98],
				[-0.93, -0.29, 0.29, 0.74], [-0.95, -0.29, 0.29, 0.74], [-0.95, -0.29, 0.29, 1.0], [-1.0, -0.29, 0.29, 1.0]], 8, 0.035, 2.0, 0.1, d)
			for s: float in [-1.0, 1.0]:                                        # sleeves, hanging out and down
				var q := [Vector3(0.23 * s, 0.0, 0.0), Vector3(0.5 * s, -0.3, 0.02), Vector3(0.39 * s, -0.42, 0.03), Vector3(0.265 * s, -0.24, 0.0)]
				var cuff := [q[1].lerp(q[0], 0.12), q[1], q[2], q[2].lerp(q[3], 0.18)]
				for e in [[q, 0.92], [cuff, 0.7]]:
					var z := 0.0 if e[0] == q else 0.004
					for f: float in ([1.0, -1.0] if e[0] != q else [1.0]):
						for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
							var g: float = e[1] * (0.86 if k == 3 else 1.0)
							st.set_color(Color(g, g, g)); st.set_normal(Vector3(0.25 * s, 0.1, 0.95).normalized())
							st.add_vertex((e[0][k] as Vector3) + Vector3(0, d, z * f))
			_peg(st, -0.2, d); _peg(st, 0.2, d)
		"trousers":
			_panel(st, [[0.0, -0.3, 0.3, 0.72], [-0.06, -0.3, 0.3, 0.72], [-0.06, -0.3, 0.3, 1.0], [-0.34, -0.36, 0.36, 0.96]], 6, 0.02, 1.0, 0.25, d)
			for s: float in [-1.0, 1.0]:
				var x0 := 0.015; var x1 := 0.36
				var rows := [[-0.34, x0, x1, 0.96], [-0.65, 0.07, 0.37, 1.0], [-0.94, 0.1, 0.38, 1.0], [-0.94, 0.1, 0.38, 0.72], [-1.0, 0.1, 0.38, 0.72]]
				if s < 0.0: for r in rows: var t: float = r[1]; r[1] = -float(r[2]); r[2] = -t
				_panel(st, rows, 4, 0.03, 1.0, 0.1 + 0.3 * s, d)
			_peg(st, -0.24, d); _peg(st, 0.24, d)
		"dress":
			for s: float in [-1.0, 1.0]:                                        # straps
				_panel(st, [[0.0, 0.13 * s - 0.045, 0.13 * s + 0.045, 0.9], [-0.12, 0.15 * s - 0.05, 0.15 * s + 0.05, 1.0]], 1, 0.0, 1.0, 0.0, d)
				_peg(st, 0.13 * s, d)
			_panel(st, [[-0.12, -0.24, 0.24, 1.0], [-0.36, -0.2, 0.2, 0.98], [-0.36, -0.2, 0.2, 0.66], [-0.41, -0.2, 0.2, 0.66],
				[-0.41, -0.21, 0.21, 1.0], [-0.7, -0.36, 0.36, 1.0], [-0.95, -0.48, 0.48, 1.0], [-0.95, -0.48, 0.48, 0.76], [-1.0, -0.5, 0.5, 0.76]], 12, 0.05, 3.0, 0.0, d)
		_:
			_panel(st, [[0.0, -0.5, 0.5, 0.9], [-0.03, -0.5, 0.5, 0.9], [-0.03, -0.5, 0.5, 1.0], [-0.35, -0.49, 0.49, 1.0], [-0.72, -0.485, 0.485, 1.0],
				[-0.72, -0.485, 0.485, 0.66], [-0.78, -0.485, 0.485, 0.66], [-0.78, -0.485, 0.485, 1.0], [-0.82, -0.485, 0.485, 1.0], [-0.82, -0.485, 0.485, 0.66],
				[-0.85, -0.485, 0.485, 0.66], [-0.85, -0.485, 0.485, 1.0], [-0.97, -0.49, 0.49, 1.0], [-0.97, -0.49, 0.49, 0.8], [-1.0, -0.49, 0.49, 0.8]], 10, 0.04, 2.5, 0.3, d)
			_peg(st, -0.45, d); _peg(st, 0.45, d)
	var m := st.commit(); m.resource_name = "cloth509_" + key
	_made[key] = m
	return m

## the bunting triangle with a stitched band along the line and a crease down the middle
static func pennant() -> ArrayMesh:
	if _made.has("pennant"): return _made.pennant
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := func(y: float) -> float: return 0.5 * (1.0 + y)
	for s: float in [-1.0, 1.0]:
		for r in [[0.0, -0.12, 0.64], [-0.12, -0.55, 1.0], [-0.55, -1.0, 0.94]]:
			var y0: float = r[0]; var y1: float = r[1]; var g: float = r[2] * (1.0 if s > 0.0 else 0.88)
			var q := [Vector3(0, y0, 0.03 * -y0), Vector3(s * float(hw.call(y0)), y0, 0), Vector3(s * float(hw.call(y1)), y1, 0), Vector3(0, y1, 0.03 * -y1)]
			for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_color(Color(g, g, g)); st.set_normal(Vector3(0.3 * s, 0, 0.95).normalized()); st.add_vertex(q[k])
	var m := st.commit(); m.resource_name = "cloth509_pennant"
	_made["pennant"] = m
	return m
