extends RefCounted
## vfx76 (late area file, final coordinates): the ambient environment-effects pass, see scripts/level/vfx76/vfx76.gd.
## `--no-vfx76` leaves it all out, `--vfx76-stats` prints counts, `--vfx76-shots=<prefix> --vfx76-cam=...` takes stills.
const Fx := preload("res://scripts/level/vfx76/vfx76.gd")
const Shots := "res://scripts/level/vfx76/vfx76_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	if not Fx.on(): return
	var n: Node3D = Fx.new(); n.name = "Vfx76"; n.L = L
	L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vfx76-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Vfx76Shots"; sh.prefix = a.substr(14)
			L.add_child(sh); break
