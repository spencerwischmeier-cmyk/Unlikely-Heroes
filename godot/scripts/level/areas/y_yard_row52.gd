extends RefCounted
## Late file (y_ prefix; after y_yard_arena.gd so the arena repaint is done): Container Row and arena look.
## --no-look52 turns it off; --look52-shots=<prefix>[,only=a,b] saves a free-camera still tour then quits.
## See scripts/level/yard/look52_kit.gd.

static func build(L) -> void:
	preload("res://scripts/level/yard/look52.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look52-shots="):
			var s: Node = preload("res://scripts/level/yard/look52_shots.gd").new(); s.name = "Look52Shots"
			L.add_child(s)
