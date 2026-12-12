extends RefCounted
## respawn323: late file. Dying and coming back feels fair (level/respawn323/respawn323.gd; `--no-respawn323` off).
## `--respawn323-probe` adds the death probe (with --enemy-test=zone --story-from=<zone> --et-bot).

static func build(L) -> void:
	var R: Node = load("res://scripts/level/respawn323/respawn323.gd").new(); R.name = "Respawn323"; L.add_child(R)
	if OS.get_cmdline_user_args().has("--respawn323-probe"):
		var P: Node = load("res://scripts/level/respawn323/respawn323_probe.gd").new(); P.name = "Respawn323Probe"; L.add_child(P)
