extends RefCounted
## blast393: late file. Explosions and slams push the air round them (flags, cloth, lamps, plants, grass, smoke,
## litter, props): scripts/level/blast393/blast393.gd. `--no-blast393` turns it off; `--blast393-log` prints each
## blast and what it moved; `--blast393-shots=<prefix>` saves before/after stills; `--blast393-cost` paired timing.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var B = load("res://scripts/level/blast393/blast393.gd")
	if B.on():
		var n: Node = B.new(); n.name = "Blast393"; n.L = L; L.add_child(n)
	for a in args:
		if a.begins_with("--blast393-shots=") or a == "--blast393-cost":
			var T: Node = load("res://scripts/level/blast393/blast393_shots.gd").new(); T.name = "Blast393Shots"; T.L = L; L.add_child(T)
			break
