extends RefCounted
## crisp337: late file, test-only. The pass found the HUD and menu text already crisp at every window size, so no
## game code changed; `--crisp337-shots=<dir>/<tag>` adds the shot tool (level/crisp337/crisp337_shots.gd).

static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--crisp337-shots=")):
		var S: Node = load("res://scripts/level/crisp337/crisp337_shots.gd").new(); S.name = "Crisp337Shots"; L.add_child(S)
