extends RefCounted
## contact434: late file. Shadows and contact cues under everything that moves (scripts/level/contact434/contact434.gd has
## the list). `--no-contact434` leaves it all out. The probe (`--contact434-probe=<tsv>`) also checks what is drawn over Vesk's
## spot when he is hidden; `--contact434-cutcheck` checks cutscenes.

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-contact434"):
		var path := "res://scripts/level/contact434/contact434.gd"
		if ResourceLoader.exists(path):
			var n: Node = load(path).new(); n.name = "Contact434"; n.set("L", L); L.add_child(n)
	for a in args:
		if a.begins_with("--contact434-probe="):
			var pr: Node = load("res://scripts/level/contact434/contact434_probe.gd").new(); pr.name = "Contact434Probe"; L.add_child(pr)
	if args.has("--contact434-cutcheck"):
		var cc: Node = load("res://scripts/level/contact434/contact434_cutcheck.gd").new(); cc.name = "Contact434Cut"; L.add_child(cc)
