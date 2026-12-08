extends RefCounted
## snd148: the living world heard: gusts synced with life144's cloth, flaps, rigging creaks, group murmur, townsfolk reaction
## sounds (scripts/level/snd148/snd148.gd). Latest file. `--no-snd148` leaves it out (snd50's own gusts then play), `--snd148-log`.
const S := preload("res://scripts/level/snd148/snd148.gd")

static func build(L) -> void:
	if not S.on(): return
	var n: Node = S.new(); n.name = "Snd148"
	L.add_child(n)
