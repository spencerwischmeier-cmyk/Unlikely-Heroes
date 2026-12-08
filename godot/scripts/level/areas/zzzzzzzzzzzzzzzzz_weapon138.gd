extends RefCounted
## weapon138: blaster feel (muzzle, recoil, impacts, hit confirmation). See scripts/level/weapon138/weapon138.gd.
## Late file. `--no-weapon138` leaves it out. `--weapon138-shots=<prefix>` runs the dev still recorder.
const W := preload("res://scripts/level/weapon138/weapon138.gd")

static func build(L) -> void:
	if W.on():
		var d: Node = W.new(); d.name = "Weapon138"
		L.add_child(d)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weapon138-shots="):
			var sh: Node = load("res://scripts/level/weapon138/weapon138_shots.gd").new(); sh.name = "Weapon138Shots"
			sh.prefix = a.substr(18)
			L.add_child(sh)
