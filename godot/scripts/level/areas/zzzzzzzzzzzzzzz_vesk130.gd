extends RefCounted
## vesk130: only the still tool lives here (`--vesk130-shots=<prefix>[,only=start,stop,...]`); Vesk's ground-movement
## polish itself is scripts/player/vesk130.gd, hooked from player.gd / vesk_anim.gd (`--no-vesk130` = off).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vesk130-shots="):
			var s: Node = load("res://scripts/level/vesk130/vesk130_shots.gd").new(); s.name = "Vesk130Shots"
			s.spec = a.substr(16)
			L.add_child(s)
