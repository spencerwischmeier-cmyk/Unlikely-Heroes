extends RefCounted
## crew194: late file. Fairer early fights (Work Crew bump grace, no off-screen shots in the first three fights):
## scripts/level/crew194/crew194.gd. `--no-crew194` turns the fixes off; `--crew194-log` prints why each hit on Vesk landed.
static func build(L) -> void:
	var C: Node = load("res://scripts/level/crew194/crew194.gd").new(); C.name = "Crew194"; L.add_child(C)
