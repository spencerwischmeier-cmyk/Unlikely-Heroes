extends Node
## farlife360_why.gd's marker: calls back at its process priority
var cb: Callable
func _process(_dt: float) -> void:
	if cb.is_valid(): cb.call()
