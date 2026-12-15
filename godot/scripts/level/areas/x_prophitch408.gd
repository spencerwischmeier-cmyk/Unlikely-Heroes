extends RefCounted
## prophitch408: prop reactions without the sound hitch (scripts/level/prophitch408/prophitch408.gd): the props'
## one-shots are loaded early and, on the PC tier, decoded once to PCM so starting one is cheap. `--no-prophitch408`.
static func build(L) -> void:
	var P = load("res://scripts/level/prophitch408/prophitch408.gd")
	if P.ON: L.add_child(P.new())
