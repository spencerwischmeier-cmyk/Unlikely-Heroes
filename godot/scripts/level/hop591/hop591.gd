extends RefCounted
## hop591 (`--no-hop591` leaves it out; PC only): the two low walls a new player hops first, by the Junkyard porch, were bare
## rust boxes (step560 dresses the blocks one can stand on and leaves out anything this narrow). Now they are put together
## from scrap: posts, a top and a foot rail, and between them ribbed sheet, bolted patches, slats and a vent. Same size,
## place, collider and glowing lip.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hop591") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const POST := 0.13
const KINDS := [0, 1, 0, 2, 0, 3]      # ribbed sheet, patch, slats, vent

## `wall` is a box about its middle, long in X or in Z.
static func wall(wall_: MeshInstance3D, seed_: int) -> void:
	if not ON or not wall_.mesh is BoxMesh: return
	var sz: Vector3 = (wall_.mesh as BoxMesh).size; var along_x := sz.x > sz.z
	var len_ := maxf(sz.x, sz.z); var t := minf(sz.x, sz.z); var h := sz.y
	var st := J535._tool()
	J535._box(st, Vector3(len_ - 0.12, h - 0.06, t - 0.16), Vector3(0, -0.02, 0), 0.02)                 # core
	J535._box(st, Vector3(len_, 0.09, t), Vector3(0, h * 0.5 - 0.045, 0), 0.015)
	J535._box(st, Vector3(len_ - 0.02, 0.12, t - 0.03), Vector3(0, -h * 0.5 + 0.06, 0), 0.02)
	var bays := maxi(2, roundi(len_ / 1.5)); var w := (len_ - POST) / bays
	for i in bays + 1:
		var x := -len_ * 0.5 + POST * 0.5 + i * w
		J535._box(st, Vector3(POST, h - 0.08, t - 0.01), Vector3(x, -0.03, 0), 0.02)
		for s in [-1.0, 1.0]:
			for y in [-h * 0.5 + 0.2, h * 0.5 - 0.17]: J535._bolt(st, Vector3(x, y, s * (t * 0.5 - 0.005)), 0.024, 0.018, Vector3(0, 0, s))
	var y0 := -h * 0.5 + 0.13; var y1 := h * 0.5 - 0.1; var mid := (y0 + y1) * 0.5; var tall := y1 - y0; var wide := w - POST
	for i in bays:
		for s in [-1.0, 1.0]:
			var x := -len_ * 0.5 + POST + i * w + wide * 0.5; var z: float = s * (t * 0.5 - 0.08)
			match KINDS[(i * 2 + seed_ + (3 if s > 0.0 else 0)) % KINDS.size()]:
				0:
					var n := int(wide / 0.13)
					for k in n: J535._box(st, Vector3(0.065, tall, 0.06), Vector3(x + (k - (n - 1) * 0.5) * wide / n, mid, z + s * 0.005), 0.018)
				1:
					J535._box(st, Vector3(wide * 0.98, tall, 0.03), Vector3(x, mid, z), 0.008)
					J535._box(st, Vector3(wide * 0.56, tall * 0.68, 0.03), Vector3(x + wide * 0.1, mid - tall * 0.05, z + s * 0.025), 0.01)
					for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
						J535._bolt(st, Vector3(x + wide * 0.1 + c.x * wide * 0.24, mid - tall * 0.05 + c.y * tall * 0.27, z + s * 0.04), 0.022, 0.016, Vector3(0, 0, s))
				2:
					for k in 4: J535._box(st, Vector3(wide * (0.97 - 0.03 * (k % 2)), tall * 0.22, 0.045), Vector3(x + (0.012 if k % 2 else -0.008), y0 + tall * (0.125 + k * 0.25), z + s * (0.012 if k != 2 else 0.0)), 0.012)
				3:
					J535._box(st, Vector3(wide * 0.98, tall, 0.025), Vector3(x, mid, z - s * 0.01), 0.008)
					for f in [[Vector3(wide * 0.7, 0.05, 0.05), Vector3(0, tall * 0.4, 0)], [Vector3(wide * 0.7, 0.05, 0.05), Vector3(0, -tall * 0.4, 0)], [Vector3(0.05, tall * 0.8, 0.05), Vector3(-wide * 0.35, 0, 0)], [Vector3(0.05, tall * 0.8, 0.05), Vector3(wide * 0.35, 0, 0)]]:
						J535._box(st, f[0], Vector3(x, mid, z + s * 0.015) + f[1], 0.012)
					for k in 5:
						var one := J535._tool(); J535._box(one, Vector3(wide * 0.66, 0.012, 0.07), Vector3.ZERO, 0.003)
						st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.RIGHT, s * 0.6), Vector3(x, mid + tall * (k - 2) * 0.15, z + s * 0.01)))
	for s in [-1.0, 1.0]:      # the ends: a bolted plate
		J535._box(st, Vector3(0.03, tall * 0.8, t * 0.56), Vector3(s * (len_ * 0.5 - 0.005), mid, 0), 0.008)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: J535._bolt(st, Vector3(s * (len_ * 0.5 + 0.008), mid + c.y * tall * 0.31, c.x * t * 0.2), 0.022, 0.014, Vector3(s, 0, 0))
	var m := st.commit()
	if not along_x:
		var turned := J535._tool(); turned.append_from(m, 0, Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)); m = turned.commit()
	m.set_meta("made556", true)      # junk556: takes the Junkyard's worn finish
	wall_.mesh = m
