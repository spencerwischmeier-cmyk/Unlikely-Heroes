extends Node
## cam293: keeps a hint sign's lettering hidden while cam187 has its board hidden (cam293.gd sync_labels)
const C := preload("res://scripts/level/cam293/cam293.gd")
func _ready() -> void: process_priority = 140     # after cam187 (135)
func _process(_dt: float) -> void: C.sync_labels()
