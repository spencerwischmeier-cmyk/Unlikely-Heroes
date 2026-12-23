extends RefCounted
## g845 (`--no-g845` = off): g662's drips and streaks, put right after all 181 places were measured and photographed. Numbers are
## places in g662_spots.gd's lists (which make.py writes).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g845")
## the damp beside a puddle: at 0.8 it looked like soot on pale containers
const DAMP := 0.5
## left out: 0 is on a lit window, 7 is wider than its post, 49 runs over paper posters, 53 down a shop sign
const NO_LEDGE: Array[int] = [0, 7, 49, 53]
## left out: 17 is half on a lawn, 55 runs under a bush
const NO_LINE: Array[int] = [17, 55]
## moved along the wall, off a corner, a drainpipe, a banner or ivy
const LEDGE := {
	2: Vector3(-68.56, 13.98, -65.09), 3: Vector3(-69.05, 8.49, -14.00), 14: Vector3(-22.01, 4.12, 27.05), 17: Vector3(-20.54, 4.40, 20.49),
	20: Vector3(-18.55, 4.40, 37.49), 41: Vector3(21.27, 4.12, 44.35), 45: Vector3(29.00, 7.45, -56.41),
}
## moved out from under a wall, a container or a planter, or in from the platform's edge
const LINE := {
	15: Vector3(-73.08, 0.00, 25.32), 19: Vector3(-58.00, 0.00, -122.08), 27: Vector3(-36.01, 0.00, -133.03), 32: Vector3(-16.09, 0.00, -17.82),
	51: Vector3(11.51, 0.00, -101.03), 56: Vector3(14.20, 0.00, -110.00), 60: Vector3(16.46, 0.00, -110.70), 62: Vector3(32.04, 3.00, -47.00),
	68: Vector3(73.57, 0.00, 24.63), 70: Vector3(86.81, 0.00, 44.93), 76: Vector3(90.35, 2.40, 16.67), 78: Vector3(95.00, 0.00, 36.77),
	80: Vector3(95.07, 0.00, 39.07), 81: Vector3(95.27, 0.00, 46.87), 82: Vector3(95.08, 0.00, 41.73), 86: Vector3(102.65, 0.00, 22.52),
}
