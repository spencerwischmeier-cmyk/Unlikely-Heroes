extends RefCounted
## fog100 (late area file): distance haze / far-view depth. Live part: scripts/level/fog100/fog100.gd.
##   --no-fog100                       leave it all out
##   --fog100-shots=<prefix>[,only=a]  free-camera still tour of the long views (fog100_shots.gd)
const Fog := preload("res://scripts/level/fog100/fog100.gd")
const Shots := "res://scripts/level/fog100/fog100_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fog100-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Fog100Shots"; sh.prefix = a.substr(15)
			L.add_child(sh); break
	if OS.get_cmdline_user_args().has("--no-fog100"): return
	var n: Node = Fog.new(); n.name = "Fog100"
	L.add_child(n)
	n.setup(L)
