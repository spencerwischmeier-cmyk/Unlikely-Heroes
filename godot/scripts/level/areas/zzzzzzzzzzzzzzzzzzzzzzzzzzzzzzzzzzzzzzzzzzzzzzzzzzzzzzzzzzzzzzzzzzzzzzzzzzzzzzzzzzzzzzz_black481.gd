extends RefCounted
## black481: late file. Level particle emitters preprocess a whole lifetime, so after a restart no unborn slot is drawn
## as a full-size black sprite at the emitter (scripts/level/black481/black481.gd). `--no-black481` = off.
## Dev: `--black481-probe` (black481_probe.gd).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if not a.has("--no-black481"):
		var n: Node = load("res://scripts/level/black481/black481.gd").new(); n.name = "Black481"; n.set("L", L); L.add_child(n)
	if a.has("--black481-probe"):
		var p: Node = load("res://scripts/level/black481/black481_probe.gd").new(); p.name = "Black481Probe"; L.add_child(p)
