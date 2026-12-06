extends RefCounted
## look68: Vesk's Junkyard look pass (late file: final coordinates, after env42/react44/life48/snd50 and the look passes,
## before the signs). Tyre tracks, oil, rust, gravel and bolts on the ground, scrap formations with real silhouettes
## (wrecks, tyre towers, pipe racks, sheet fans, drum pyramids, gear heaps, bale stacks), patched and streaked walls,
## striped hero masts beside the route, light pools. Live parts in scripts/level/look68/look68.gd.
##   --no-look68            leave it all out (for before/after shots)
##   --look68-stats         print counts and timing
##   --look68-shots=<p>[,only=a,b]   free-camera still tour, saves <p>_<spot>.png then quits

const Look := preload("res://scripts/level/look68/look68.gd")

static func build(L) -> void:
	if Look.on(): Look.build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look68-shots="):
			var s: Node = preload("res://scripts/level/look68/look68_shots.gd").new(); s.name = "Look68Shots"
			L.add_child(s)
