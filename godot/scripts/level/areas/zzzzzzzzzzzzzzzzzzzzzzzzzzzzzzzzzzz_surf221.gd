extends RefCounted
## surf221: late file. Floor surface map corrections live in scripts/level/surf221/surf221.gd (hooked from
## audio_director.surface(); `--no-surf221`). `--surf221-probe` walks every island and prints the tag before / after.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--surf221-probe"):
		var P: Node = load("res://scripts/level/surf221/surf221_probe.gd").new(); P.name = "Surf221Probe"; L.add_child(P)
