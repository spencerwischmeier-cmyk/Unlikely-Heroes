extends Node
## left492: runs the held life-pass clip starts (left492.gd tick)
const L492 := preload("res://scripts/level/left492/left492.gd")
func _process(dt: float) -> void:
	L492.tick(dt)
