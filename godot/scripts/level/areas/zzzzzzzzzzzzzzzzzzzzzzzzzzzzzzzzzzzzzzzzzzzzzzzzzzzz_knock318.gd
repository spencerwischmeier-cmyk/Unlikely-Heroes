extends RefCounted
## knock318: fair knockback near drops (scripts/level/knock318/knock318.gd). `--no-knock318` turns the fixes off.
const K318 := preload("res://scripts/level/knock318/knock318.gd")
static func build(L) -> void:
	var n := K318.new(); n.name = "Knock318"; L.add_child(n)
