extends RefCounted
## snd50: ambient sound for the living world (see systems/ambient_emitters.gd and level/ambient_places.gd). `--no-snd50` leaves it out.
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Places := preload("res://scripts/level/ambient_places.gd")

static func build(L) -> void:
	if not AE.on() or not L.is_inside_tree(): return
	L.get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(L): Places.place(L))
