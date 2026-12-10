extends RefCounted
## chunka: visual pass 1 items 2, 3 and 6 (Spencer 2026-12-09): Pier A/C blank boards, Depot 7's solid roof slab, the Twin Lines
## roost's floating cone, underside bits poking up through decks. See scripts/level/chunka/chunka.gd. `--no-chunka` = off.
## Dev: `--chunka-ray=...` (scripts/level/chunka/chunka_ray.gd) lists what a screen point shows.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--chunka-ray="):
			var r: Node = load("res://scripts/level/chunka/chunka_ray.gd").new(); r.name = "ChunkaRay"; r.spec = a.substr(13); L.add_child(r)
	if args.has("--no-chunka"): return
	var n: Node = load("res://scripts/level/chunka/chunka.gd").new(); n.name = "Chunka"; n.L = L; L.add_child(n)
