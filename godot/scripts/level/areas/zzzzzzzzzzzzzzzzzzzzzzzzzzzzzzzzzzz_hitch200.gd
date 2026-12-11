extends RefCounted
## hitch200: spreads one-off frame spikes (scripts/level/hitch200/hitch200.gd). `--no-hitch200` turns it off,
## `--hitch-log[=ms]` prints slow frames.
static func build(L) -> void:
	var H: Node = load("res://scripts/level/hitch200/hitch200.gd").new(); H.name = "Hitch200"; L.add_child(H)
