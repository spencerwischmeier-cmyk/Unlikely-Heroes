extends RefCounted
## panic209: late file. Crowd panic flow in fights (scripts/level/panic209/). The steering itself lives in panic209.gd and is
## called from crowd.gd (`--no-panic209` switches it off). `--panic209-log` adds the monitor that counts citizens running into
## bots or Vesk, toward danger, stuck, jittering, circling, on blocked cells or lingering in the fight area.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--panic209-log"):
		var G: Node = load("res://scripts/level/panic209/panic209_log.gd").new(); G.name = "Panic209Log"; L.add_child(G)
