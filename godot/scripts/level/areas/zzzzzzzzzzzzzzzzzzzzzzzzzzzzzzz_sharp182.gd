extends RefCounted
## sharp182: late file. Crisp cargo containers (clean mesh + per-face paint) and a warm shadow lift on the Crane Yard
## gate / Container Row decks and the Row conveyor so their hazard stripes read (scripts/level/sharp182/sharp182.gd).
## `--no-sharp182` leaves it out.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-sharp182"): return
	var S: Node = load("res://scripts/level/sharp182/sharp182.gd").new(); S.name = "Sharp182"; L.add_child(S)
