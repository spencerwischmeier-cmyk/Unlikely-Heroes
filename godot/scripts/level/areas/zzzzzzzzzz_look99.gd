extends RefCounted
## look99: crispness pass (late file). Live parts in scripts/level/look99/look99.gd.
##   --no-look99            leave it out (before/after stills)
##   --look99-stats         print how many materials were switched to anisotropic filtering
##   --look99-shots=<p>[,only=a,b]   player-height still tour, saves <p>_<spot>.png then quits
const Look := preload("res://scripts/level/look99/look99.gd")

static func build(L) -> void:
	Look.install(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look99-shots="):
			var s: Node = load("res://scripts/level/look99/look99_shots.gd").new(); s.name = "Look99Shots"
			L.add_child(s)
