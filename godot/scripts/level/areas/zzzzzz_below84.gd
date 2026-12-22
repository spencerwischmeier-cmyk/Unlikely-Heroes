extends RefCounted
## below84: what lies below and around the floating islands (scripts/level/below84/below84.gd).
## Late file. `--no-below84` leaves it out; `--below84-shots=<prefix>` [--below84-only=a,b] saves stills and quits.
const Below := preload("res://scripts/level/below84/below84.gd")
const Shots := "res://scripts/level/terrace/market_shots.gd"   # mem616: a dev script, loaded only when its flag is given
## [name, player position, look-at, pitch, free camera position]
const SPOTS := [
	["plaza_s", Vector3(-22, 0.1, 14), Vector3(-22, -30, -40), 0.0, Vector3(-22, 2.2, 14)],
	["plaza_out", Vector3(-22, 0.1, 14), Vector3(60, -8, -90), 0.0, Vector3(-22, 2.2, 14)],
	["docks_down", Vector3(70, 0.1, 16), Vector3(110, -30, 60), 0.0, Vector3(70, 3, 16)],
	["docks_out", Vector3(86, 0.1, 10), Vector3(250, -5, 120), 0.0, Vector3(86, 3, 10)],
	["junk_down", Vector3(-18, 0.1, 113), Vector3(-10, -35, 190), 0.0, Vector3(-18, 3, 113)],
	["terrace_down", Vector3(-80, 0.1, 40), Vector3(-130, -30, 60), 0.0, Vector3(-80, 3, 40)],
	["gardens_out", Vector3(-70, 8.9, -14), Vector3(-160, -5, -80), 0.0, Vector3(-70, 12, -14)],
	["mast_down", Vector3(16, 20.1, -52), Vector3(40, -35, -90), 0.0, Vector3(16, 23, -52)],
	["yard_out", Vector3(-22, 0.1, -154), Vector3(0, -15, -300), 0.0, Vector3(-22, 3, -154)],
	["rock9", Vector3(-30, 0.1, 80), Vector3(-97, -17, 107), 0.0, Vector3(-38, 3.5, 84)],
	["rock6", Vector3(125, 0.1, 18), Vector3(250, -26, -75), 0.0, Vector3(222, -10, -42)],   # rock95: free cam out in the open (was inside a wall)
	["rock4", Vector3(-8, 0.1, 131), Vector3(-41, -2, 233), 0.0, Vector3(-8, 3.5, 131)],
	["under_up", Vector3(-22, 0.1, 14), Vector3(-8, -1.5, 18), 0.0, Vector3(-10, -9, -2)],   # rock95: from below the plaza rim
	["under_side", Vector3(-22, 0.1, 14), Vector3(-12, -2, 30), 0.0, Vector3(-36, -7, -8)],
	["under", Vector3(-22, 0.1, 14), Vector3(-22, -10, 40), 0.0, Vector3(-60, -30, 70)],
	["r95_4", Vector3(-22, 0.1, 14), Vector3(203, -13, 169), 0.0, Vector3(176, -4, 140)],
	["r95_14", Vector3(-22, 0.1, 14), Vector3(44, -5, 356), 0.0, Vector3(30, 0, 322)],
	["r95_10", Vector3(-22, 0.1, 14), Vector3(-129, -20, 193), 0.0, Vector3(-105, -8, 165)],
	["r95_1", Vector3(-22, 0.1, 14), Vector3(143, -22, 143), 0.0, Vector3(118, -8, 120)],
	["r95_7", Vector3(-22, 0.1, 14), Vector3(48, -10, 291), 0.0, Vector3(40, -2, 258)],
]

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-below84"):
		var b: Node3D = Below.new(); b.name = "Below84"
		L.add_child(b)
		b.build(L)
	for a in args:
		if a.begins_with("--below84-shots="):
			var s: Node = load(Shots).new(); s.prefix = a.substr(16); s.name = "Below84Shots"
			s.spots = SPOTS; s.tag = "below84-shots"
			for b in args: if b.begins_with("--below84-only="): s.only = Array(b.substr(15).split(","))
			L.add_child(s)
			var tm := Timer.new(); tm.wait_time = 0.4; tm.autostart = true
			tm.timeout.connect(func(): for c in L.get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false)
			L.add_child(tm)
