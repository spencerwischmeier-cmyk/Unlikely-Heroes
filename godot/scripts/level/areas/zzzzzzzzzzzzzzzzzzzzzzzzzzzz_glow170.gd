extends RefCounted
## glow170: late file. Calms the neon rail/edge strips and the white-hot lamp cores (material energies only, no
## environment change; scripts/level/glow170/glow170.gd). `--no-glow170` leaves it out.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--glow170-shots="):
			var sh: Node = load("res://scripts/level/glow170/glow170_shots.gd").new(); L.add_child(sh)
	if args.has("--no-glow170"): return
	var G: Node = load("res://scripts/level/glow170/glow170.gd").new(); G.name = "Glow170"; L.add_child(G)
