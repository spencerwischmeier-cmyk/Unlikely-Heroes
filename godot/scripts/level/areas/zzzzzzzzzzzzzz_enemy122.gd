extends RefCounted
## enemy122: still-sheet tool for scripts/chars/enemy122.gd (nothing in the game itself).
## `--enemy122-shots=<prefix>[,only=roller,crew,hornet]` (xvfb, gl_compatibility, --no-title --no-cutscenes --no-bots --save=<name>):
## spawns each bot near Vesk and saves <prefix>_<kind>_<move|hit|death>.png contact sheets (9 frames each). Run once with
## and once without `--no-enemy122` to compare.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--enemy122-shots="):
			var s: Node = load("res://scripts/level/enemy122/enemy122_shots.gd").new(); s.name = "Enemy122Shots"
			s.spec = a.substr(17)
			L.add_child(s)
