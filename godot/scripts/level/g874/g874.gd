extends RefCounted
## g874: what a player sees from below (areas/gardens.gd, gond527/gond527.gd). PC only; `--no-g874` = off.
##   canopies  the leaf roofs over the Sky Tree and the Lookout Tree hung in the air four metres above their decks: boughs grow
##             from under each deck's rim up into every clump. They have no collider and leave the ways on and off the deck open.
##   gondolas  the cable gondolas' bellies were one flat black: a frame, ribs, two worn skids and a hatch (gond527.gdshader)
##   containers  the cargo containers riding the yard's overhead chain pass right over Vesk with flat painted bottoms: cross members
##             and forklift tunnels (sharp182/container_crisp.gdshader)
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const G1075 := preload("res://scripts/level/g1075/g1075.gd")      # boughs that end in twigs
const T549 := preload("res://scripts/level/tree549/tree549.gd")
static var FAR := not OS.get_cmdline_user_args().has("--no-o1019")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g874") and preload("res://scripts/device.gd").tier() == "pc"

## boughs per tree: the angle they leave the deck at, and how far they turn on the way up (degrees; 0 = +x, 90 = +z).
## Sky Tree: the pad comes in at 150, the zipline leaves at 30, the bridge at -90. Lookout Tree: bridge at 90, hooks at 0.
const SKY := [[-8.0, -8.0], [82.0, -10.0], [196.0, -20.0], [232.0, 6.0]]
const LOOKOUT := [[-46.0, 6.0], [44.0, -12.0], [158.0, 12.0], [226.0, 16.0]]

static func canopies(K, sky: Vector3, sky_r: float, look: Vector3, look_r: float) -> void:
	if not ON or not T549.ON: return
	_boughs(K, sky, sky_r, SKY, 1.0)
	_boughs(K, look, look_r, LOOKOUT, 0.88)

## `at` = the deck's middle, its top; `k` = thickness
static func _boughs(K, at: Vector3, r: float, list: Array, k: float) -> void:
	var sh := J500.Shapes500.new()
	for i in list.size():
		var a := deg_to_rad(list[i][0]); var b := a + deg_to_rad(list[i][1]); var up := 0.25 * sin(i * 2.3)
		var foot := _ring(a, r * 0.72, -0.62); var rim := _ring(a, r + 0.16, 0.1); var knee := _ring(lerpf(a, b, 0.4), r + 0.42, 2.0 + up)
		var fork := _ring(lerpf(a, b, 0.75), r + 0.3, 3.7 + up); var tip := _ring(b, r + 0.1, 6.0)
		T549.limb(sh, "b", [foot, rim, knee, fork, tip], [0.3 * k, 0.27 * k, 0.21 * k, 0.16 * k, G1075.tip(0.08 * k)], 18)
		G1075.twigs(sh, fork, tip, 0.16 * k)
		# one arm goes in over the deck and holds the middle clump, two spread to the neighbours in the ring
		T549.limb(sh, "b", [_ring(lerpf(a, b, 0.7), r + 0.33, 3.4 + up), _ring(b, r * 0.7, 4.9), _ring(b + 0.2, r * 0.25, 6.9)], [0.13 * k, 0.1 * k, G1075.tip(0.05 * k)], 14)
		G1075.twigs(sh, _ring(b, r * 0.7, 4.9), _ring(b + 0.2, r * 0.25, 6.9), 0.1 * k)
		for s: float in [-1.0, 1.0]:
			T549.limb(sh, "b", [_ring(lerpf(a, b, 0.6), r + 0.36, 3.0 + up + s * 0.25), _ring(b + s * 0.28, r + 0.6, 4.4 + up), _ring(b + s * 0.55, r + 0.35, 5.7)], [0.12 * k, 0.085 * k, G1075.tip(0.045 * k)], 14)
			G1075.twigs(sh, _ring(b + s * 0.28, r + 0.6, 4.4 + up), _ring(b + s * 0.55, r + 0.35, 5.7), 0.085 * k)
	var m: ArrayMesh = sh.meshes()["b"]
	if FAR: preload("res://scripts/level/o834/o834.gd").far(m)      # o1019: 27,000 triangles a tree from everywhere, and in the shadow
	var mi: MeshInstance3D = K.mesh(m, K.bark_mat, at); mi.name = "G874Boughs"

static func _ring(a: float, r: float, y: float) -> Vector3: return Vector3(cos(a) * r, y, sin(a) * r)
