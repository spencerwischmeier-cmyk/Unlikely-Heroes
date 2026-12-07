extends RefCounted
## snd114: quiet positional sounds for the existing porter bot, birds, townsfolk, dock crews and chat pairs (scripts/level/snd114/snd114.gd).
## Late file (after life102/life107). `--no-snd114` leaves it out.
const S := preload("res://scripts/level/snd114/snd114.gd")

static func build(L) -> void:
	if not S.on(): return
	var n: Node = S.new(); n.name = "Snd114"
	L.add_child(n)
