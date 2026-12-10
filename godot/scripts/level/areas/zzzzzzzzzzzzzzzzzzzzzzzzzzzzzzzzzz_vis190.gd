extends RefCounted
## vis190: late file. Container Row hanging cargo gets a container look, island underside spikes thinned (scripts/level/vis190/vis190.gd).
## `--no-vis190` leaves it all out (`--no-vis190-cargo` / `--no-vis190-spikes` = one part off).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-vis190"): return
	var S: Node = load("res://scripts/level/vis190/vis190.gd").new(); S.name = "Vis190"; L.add_child(S)
	S.build(L)
