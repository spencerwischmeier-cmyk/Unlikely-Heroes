extends Node
## impactfx336: builds the hit-point mesh index once the level has finished building (~12 s of game time), in slices.
func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	var t := 0.0
	while t < 12.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		t += get_process_delta_time()
	await preload("res://scripts/level/impactfx336/impactfx336.gd").index_slices(self)
