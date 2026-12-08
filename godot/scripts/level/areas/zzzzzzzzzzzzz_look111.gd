extends RefCounted
## look111: eyeball pass. Only a still-tour tool (scripts/level/look111/look111_shots.gd), nothing in the game itself.
## `--look111-shots=<prefix>[,only=people,life102,vesk]` (xvfb, gl_compatibility, with --no-title --no-cutscenes --no-bots).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look111-shots="):
			var s: Node = load("res://scripts/level/look111/look111_shots.gd").new(); s.name = "Look111Shots"
			s.spec = a.substr(16)
			L.add_child(s)
