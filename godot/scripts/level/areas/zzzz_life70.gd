extends RefCounted
## life70 (late area file, final coordinates): ambient life for Container Row, the Crane Yard gate, the turbine piers,
## the Signal Mast gallery and the sky routes between areas. Live parts in scripts/level/life70/life70.gd (+ extras).
## `--no-life70` leaves it all out; `--life70-shots=<prefix> --life70-cam=...` takes stills (see life70_shots.gd).
const Life := preload("res://scripts/level/life70/life70.gd")
const Shots := "res://scripts/level/life70/life70_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life70-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Life70Shots"; sh.prefix = a.substr(15)
			L.add_child(sh); break
	if Life.on70(): Life.build70(L)
