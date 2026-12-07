extends RefCounted
## dodger119: Dodger's quiet idle life (scripts/level/dodger119/dodger119.gd). Late file. `--no-dodger119` leaves it out.
## `--dodger119-shots=<prefix>` takes a few stills of his idle moments (xvfb, gl_compatibility, --no-title --no-cutscenes --no-bots).
static func build(L) -> void:
	var S := preload("res://scripts/level/dodger119/dodger119.gd")
	if not S.on(): return
	var n: Node = S.new(); n.name = "Dodger119"
	L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger119-shots="):
			var sh: Node = load("res://scripts/level/dodger119/dodger119_shots.gd").new(); sh.name = "Dodger119Shots"
			sh.prefix = a.substr(18); sh.D = n
			L.add_child(sh)
