extends RefCounted
## reach418: every pickup, washer and find in level 1 can be reached, is seen from the route and lets Vesk back out
## (scripts/level/reach418/; `--no-reach418` turns the fixes off). `--reach418-route=<tsv>` records the route,
## `--reach418-probe=<tsv>` runs the spot probe, `--reach418-drops=<tsv>` logs where bot drops come to rest.

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var path := "res://scripts/level/reach418/reach418.gd"
	if ResourceLoader.exists(path) and not args.has("--no-reach418"):
		load(path).apply(L)
		var n: Node = load(path).new(); n.name = "Reach418"; L.add_child(n)
	for a in args:
		if a.begins_with("--reach418-route="):
			var r: Node = load("res://scripts/level/reach418/reach418_route.gd").new(); r.name = "Reach418Route"; L.add_child(r)
		elif a.begins_with("--reach418-probe="):
			var p: Node = load("res://scripts/level/reach418/reach418_probe.gd").new(); p.name = "Reach418Probe"; L.add_child(p)
		elif a.begins_with("--reach418-drops="):
			var d: Node = load("res://scripts/level/reach418/reach418_drops.gd").new(); d.name = "Reach418Drops"; L.add_child(d)
