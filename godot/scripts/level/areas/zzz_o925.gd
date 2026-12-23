extends RefCounted
## o925 (lighter versions for the balls, rings and round posts the engine makes itself): see scripts/level/o925/o925.gd. PC only, `--no-o925` = off.
static func build(L) -> void:
	var S := load("res://scripts/level/o925/o925.gd") as GDScript
	if S.wanted(): var n: Node = S.new(); n.name = "O925"; L.add_child(n)
