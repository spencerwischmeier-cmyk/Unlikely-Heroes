extends RefCounted
## resp201: late file. Knockout and respawn flow (scripts/level/resp201/resp201.gd: input back only once the fade-in is
## under way, a short cover after a respawn, bots hop off the checkpoint, face the fight). `--no-resp201` turns it off;
## `--resp201-test` runs the respawn check (with --enemy-test=zone --story-from=<zone> --et-bot).
static func build(L) -> void:
	var R: Node = load("res://scripts/level/resp201/resp201.gd").new(); R.name = "Resp201"; L.add_child(R)
	if OS.get_cmdline_user_args().has("--resp201-test"):
		var T: Node = load("res://scripts/level/resp201/resp201_test.gd").new(); T.name = "Resp201Test"; L.add_child(T)
