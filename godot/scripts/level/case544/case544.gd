extends RefCounted
## case544 (`--no-case544` leaves it out; PC only): the suitcases evacuating citizens hug were a plain box with a strap
## box round it. They are cases now: rounded shell, rim round the split, corner caps, handle and latches. Same size, place
## and colours; one mesh for the shell and one for the trim, as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-case544") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")

## Swaps the shared box and strap meshes for the shell and the trim (0.62 x 0.42 x 0.26, handle up, +Z away from the body).
static func dress(bag: Dictionary) -> void:
	if not ON: return
	var st := J535._tool()
	J535._box(st, Vector3(0.62, 0.42, 0.26), Vector3.ZERO, 0.045)
	for z in [-0.131, 0.131]:      # pressed panels on both faces
		for x in [-0.2, 0.0, 0.2]: J535._box(st, Vector3(0.15, 0.3, 0.012), Vector3(x, 0, z), 0.005)
	bag.box = st.commit()
	st = J535._tool()
	for s in [-1.0, 1.0]:
		J535._box(st, Vector3(0.6, 0.014, 0.05), Vector3(0, s * 0.21, 0), 0.005); J535._box(st, Vector3(0.014, 0.4, 0.05), Vector3(s * 0.31, 0, 0), 0.005)
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: J535._box(st, Vector3(0.085, 0.085, 0.085), Vector3(s * 0.273, y * 0.173, z * 0.093), 0.03)
		J535._box(st, Vector3(0.05, 0.05, 0.03), Vector3(s * 0.17, 0.2, 0.0), 0.008); J535._box(st, Vector3(0.05, 0.02, 0.075), Vector3(s * 0.17, 0.215, 0.0), 0.006)
		J535._box(st, Vector3(0.026, 0.055, 0.03), Vector3(s * 0.085, 0.235, 0), 0.008)
	J535._rod(st, Vector3(-0.092, 0.262, 0), Vector3(0.092, 0.262, 0), 0.015)
	bag.band = st.commit()
	for m: StandardMaterial3D in bag.mats: m.roughness = 0.45
