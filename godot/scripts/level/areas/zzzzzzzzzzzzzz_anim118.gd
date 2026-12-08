extends RefCounted
## anim118: Vesk's airborne pose (the logic is scripts/player/anim118.gd, hooked from vesk_anim.gd; `--no-anim118` = off).
## This area file only adds the still-sequence tool: `--anim118-shots=<prefix>[,only=short,big]` (xvfb, gl_compatibility,
## with --no-title --no-cutscenes --no-bots). Nothing in the game itself.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anim118-shots="):
			var s: Node = load("res://scripts/level/anim118/anim118_shots.gd").new(); s.name = "Anim118Shots"
			s.spec = a.substr(16)
			L.add_child(s)
