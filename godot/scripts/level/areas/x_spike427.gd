extends RefCounted
## spike427: one-off hitches near a fight's start (scripts/level/spike427/). `--no-spike427` turns its fixes off.
## Adds spike427_walk.gd (the level walk that hands fix129 its scrap heaps before the first hornet asks).
static func build(L) -> void:
	if load("res://scripts/level/spike427/spike427.gd").ON:
		L.add_child(load("res://scripts/level/spike427/spike427_walk.gd").new())
