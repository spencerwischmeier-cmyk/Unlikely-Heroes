extends RefCounted
## yard501: the finish on the freight checkpoint's booth (see yard501.gd). PC only.
const YK := preload("res://scripts/level/yard/yard_kit.gd")
const M := preload("res://scripts/mats.gd")

static func build(L: Node3D) -> void:
	var n: Node3D = YK.node(L, Vector3(-13, 0, -13), 0.0, "Yard501Booth")   # walls at +-1.5, floor to 2.75
	var dark: Material = YK.mat("dark")
	var seam := M.paint(Color(0.55, 0.37, 0.07), true)
	var pane := M.std(Color(0.05, 0.08, 0.1), 0.2, 0.25)
	var add := func(pos: Vector3, size: Vector3, m: Material) -> void: YK.part(n, YK.box_mesh(size), m, pos)
	for sx in [-1, 1]:
		for sz in [-1, 1]: add.call(Vector3(sx * 1.48, 1.375, sz * 1.48), Vector3(0.14, 2.75, 0.14), dark)
	for s in [-1, 1]:                                          # skirting
		add.call(Vector3(s * 1.5, 0.14, 0), Vector3(0.06, 0.28, 2.82), dark)
		add.call(Vector3(0, 0.14, s * 1.5), Vector3(2.82, 0.28, 0.06), dark)
	for z in [-0.47, 0.47]: add.call(Vector3(-1.5, 1.515, z), Vector3(0.03, 2.47, 0.05), seam)   # west wall seams
	for x in [-0.47, 0.47]: add.call(Vector3(x, 1.515, -1.5), Vector3(0.05, 2.47, 0.03), seam)   # north wall seams
	add.call(Vector3(-1.5, 1.15, 0), Vector3(0.028, 0.05, 2.82), seam)
	add.call(Vector3(0, 1.15, -1.5), Vector3(2.82, 0.05, 0.028), seam)
	# east: the counter window (the old glass sits at x 1.52..1.58, y 1.2..2.2, z -1.1..1.1)
	add.call(Vector3(1.505, 1.7, 0), Vector3(0.02, 1.0, 2.2), pane)
	var bar := 0.108 if preload("res://scripts/level/g1027/g1027.gd").ON else 0.1      # g1027: 4 mm clear of the notice frame beside it
	for y in [1.16, 2.24]: add.call(Vector3(1.54, y, 0), Vector3(bar, 0.08, 2.36), dark)
	for z in [-1.14, 0.0, 1.14]: add.call(Vector3(1.54, 1.7, z), Vector3(bar if z != 0.0 else 0.09, 1.0, 0.08 if z != 0.0 else 0.05), dark)
	add.call(Vector3(1.545, 1.1, 0), Vector3(0.12, 0.04, 2.5), seam)
	# south: the door, with a small window, a kick plate and a handle
	add.call(Vector3(0.35, 1.21, 1.5), Vector3(1.12, 2.14, 0.03), dark)
	add.call(Vector3(0.35, 1.2, 1.51), Vector3(0.96, 2.0, 0.04), YK.mat("yellow"))
	add.call(Vector3(0.35, 1.72, 1.525), Vector3(0.56, 0.6, 0.02), dark)
	add.call(Vector3(0.35, 1.72, 1.53), Vector3(0.46, 0.5, 0.022), pane)
	add.call(Vector3(0.35, 0.42, 1.525), Vector3(0.88, 0.28, 0.024), seam)
	add.call(Vector3(-0.02, 1.14, 1.55), Vector3(0.05, 0.22, 0.05), dark)
