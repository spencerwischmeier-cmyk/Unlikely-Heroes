extends RefCounted
## o742 (records of freed things are dropped during a long session): see scripts/level/o742/o742.gd. `--no-o742` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/o742/o742.gd")
	if s.ON:
		var n: Node = s.new(); n.name = "O742"; L.add_child(n)
