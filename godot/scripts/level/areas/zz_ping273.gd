extends RefCounted
## ping273: late file. The Ping trail follows the real route (scripts/level/ping273/ping273.gd) and the Sky Vault page is easier to see
## (ping273_vault.gd). `--no-ping273` = off (both); `--ping273-shots=<prefix>` = dev stills (ping273_shots.gd), `--ping273-probe[=out]` =
## the per-find trail table (ping273_probe.gd). The two dev tools also run with --no-ping273 (the old look and the straight line).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--ping273-shots=")):
		var sh: Node = load("res://scripts/level/ping273/ping273_shots.gd").new(); sh.name = "Ping273Shots"; L.add_child(sh)
	if a.any(func(x): return String(x).begins_with("--ping273-probe")):
		var g: Node = load("res://scripts/level/ping273/ping273_probe.gd").new(); g.name = "Ping273Probe"; L.add_child(g)
	if a.has("--no-ping273") or not ResourceLoader.exists("res://scripts/level/ping273/ping273.gd"): return
	var n: Node = load("res://scripts/level/ping273/ping273.gd").new(); n.name = "Ping273"; L.add_child(n)
	if ResourceLoader.exists("res://scripts/level/ping273/ping273_vault.gd"): load("res://scripts/level/ping273/ping273_vault.gd").apply(L)
