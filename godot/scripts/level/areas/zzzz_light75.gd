extends RefCounted
## light75 (late area file): the lighting and atmosphere pass over level 1. Builds on systems/area_mood.gd (the per-area
## grade) with a second layer: ambient colour, sky horizon, key-light strength, the Dock Plaza and Terrace Tiers moods
## the grade never covered, the Crane Bot arena dimmed and reddened, and (PC only) a few shadowless warm accent lights
## at points of interest and route exits. Live part: scripts/level/light75/light75.gd.
##   --no-light75               leave it all out (before shots)
##   --light75-shots=<prefix>[,only=a,b]   free-camera still tour (see light75_shots.gd), saves <prefix>_<spot>.png
const Light := preload("res://scripts/level/light75/light75.gd")
const Shots := "res://scripts/level/light75/light75_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--light75-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Light75Shots"; sh.prefix = a.substr(16)
			L.add_child(sh); break
	if OS.get_cmdline_user_args().has("--no-light75"): return
	var n: Node = Light.new(); n.name = "Light75"
	L.add_child(n)
	n.setup(L)
