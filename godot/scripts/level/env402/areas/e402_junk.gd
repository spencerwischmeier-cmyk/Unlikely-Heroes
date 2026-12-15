extends RefCounted
## env402 junk: the Sorting Works crusher (w_routes.gd _sorting_works, final coordinates): yellow posts 1.0 x 6 x 0.8 at
## (-23.5, z 89.2 / 92.8), the head beam at y 5.8..6.6, the ram box (x -24.5..-22.5, y 2.4..4.0, z 89.7..92.3) stuck over
## the belt's east end. It is seen from the east and south-east (the Scrapline Halt and the plank bridge at z 102), so
## the parts go on the east and south faces. The SHIFT CANCELLED sign on top is left alone. Also the press's dust and
## drifting sparks (emitters named E402_near_*, woken by env402_air.gd while Vesk is within ~60 m).
## `--no-env402-junk` leaves it out.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K2 := preload("res://scripts/level/env402/env402_kit.gd")
const Air := preload("res://scripts/level/env402/env402_air.gd")

const CX := -23.5
const CZ := 91.0

static func build(L, B, host: Node3D) -> void:
	var e := Vector3(1, 0, 0)
	var P = Kit.Wall.new(Vector3(CX + 0.5, 0, CZ), e, 4.4, 6.6, 4021)      # the posts' east faces (a = 91 - z)
	var H = Kit.Wall.new(Vector3(CX + 1.0, 0, CZ), e, 4.4, 6.6, 4022)      # the ram box's east face
	var S = Kit.Wall.new(Vector3(CX, 0, CZ + 2.2), Vector3(0, 0, 1), 1.0, 6.0, 4023)   # the south post's south face (a = x - CX)
	# the hydraulic rams between the head and the stuck ram box (centred under the head, c = -0.5 from the post faces)
	for a in [0.7, -0.7]:
		K2.hyd_ram(B, P, a, 4.0, 5.8, -0.5, 0.16)
	# hoses from fittings on the head down to the ram box
	var fit := Kit.paint("hyd_fit", Color(0.3, 0.32, 0.34), 0.45, 0.6)
	for a in [1.0, -1.0]:
		Kit.slab(B, P, "hyd_fit", fit, a, 6.0, 0.22, 0.22, 0.12, 0.3)
		Kit.cable(B, H, a, 6.0, a * 0.45, 3.75, 0.2, 7, 0.14 + 0.0, 0.07)
	# chevrons on the posts' east faces and on the south post's south face, low
	for a in [1.8, -1.8]:
		K2.chevrons(B, P, a, 0.75, 0.78, 1.1)
	K2.chevrons(B, S, 0.0, 0.5, 0.98, 0.7)
	# the controls on the south post: gauge over a control box, a pipe up to the head
	K2.gauge(B, S, 0.0, 1.95, 0.34)
	K2.control_box(B, S, 0.0, 1.2)
	Kit.pipe_v(B, S, 0.36, 1.5, 5.7, 0.04, Kit.paint("hyd_body", Color(0.24, 0.26, 0.3), 0.45, 0.5))
	# amber warning lamps high on both posts (they pulse: env402_air.gd)
	for a in [1.8, -1.8]:
		K2.warn_lamp(B, P, a, 5.3)
	# the press's breath: dust kicked up round the belt's end and slow sparks drifting off the ram with the wind
	host.add_child(Air.press_dust(Vector3(CX - 0.4, 1.4, CZ)))
	host.add_child(Air.press_sparks(Vector3(CX + 0.2, 2.5, CZ + 0.6)))
	if OS.get_cmdline_user_args().has("--env402-edges"):   # dev: the junk deck-edge faces env361 hangs its tarps on
		for f in preload("res://scripts/level/env361/env361_walls.gd").edge_faces(L, ["junk_works", "junk_hull", "junk_heap", "junk_halt", "junk_lookout"]):
			print("[env402] edge ", f[3], " c ", (f[0] as Vector3).snapped(Vector3.ONE * 0.1), " n ", f[1], " w %.1f" % f[2])
