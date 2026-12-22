extends RefCounted
## look46: Market Terrace and Roof Gardens "lived-in" dressing (late file: final coordinates, after the terrace and
## gardens look passes, before the panic and the signs). Worn paint and stains on bare walls, grime at wall feet,
## ivy, drainpipes, posters, hanging pots, crates/sacks/barrels, rooftop clutter, stall awnings strung with goods,
## and a few sun shafts in the lane. Live parts in scripts/level/look46/look46.gd.
##   --no-look46            leave it all out (for before/after shots)
##   --look46-shots=<p>     visit a few viewpoints, save <p>_<spot>.png with the fps, then quit
##                          (--look46-only=a,b to pick spots, --market-fast for slow renderers)

const Look := preload("res://scripts/level/look46/look46.gd")

static func build(L) -> void:
	if not Look.on(): return
	Look.build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look46-shots="):
			var s: Node = load("res://scripts/level/terrace/market_shots.gd").new(); s.prefix = a.substr(15); s.name = "Look46Shots"
			s.spots = Look.SPOTS; s.tag = "look46-shots"
			for b in OS.get_cmdline_user_args(): if b.begins_with("--look46-only="): s.only = Array(b.substr(14).split(","))
			L.add_child(s)
