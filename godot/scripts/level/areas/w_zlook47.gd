extends RefCounted
## look47: the Mast, the turbine piers and the sky routes made into grand built places (scripts/level/look47/).
## Late file: final coordinates, after every other look pass.
##   --no-look47   leave it out (for before/after shots)

const Look := preload("res://scripts/level/look47/look47.gd")
const S := preload("res://scripts/level/layout/spread.gd")

static func build(L) -> void:
	if not S.on(): return
	Look.build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look47-shots="):
			var sh: Node = preload("res://scripts/level/look47/look47_shots.gd").new(); sh.prefix = a.substr(15); sh.name = "Look47Shots"
			L.add_child(sh)
