extends RefCounted
## move116: gentle motion for existing static machines and objects (scripts/level/move116/move116.gd).
## `--no-move116` leaves it out, `--move116-dump` lists candidate nodes, `--move116-shots=<prefix>` takes stills.
const M := preload("res://scripts/level/move116/move116.gd")

static func build(L) -> void:
	if not M.on(): return
	var n: Node = M.new(); n.name = "Move116"; n.L = L
	L.add_child(n)
