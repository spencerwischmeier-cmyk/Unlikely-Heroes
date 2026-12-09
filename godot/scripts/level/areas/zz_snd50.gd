extends RefCounted
## snd50: ambient sound for the living world (see systems/ambient_emitters.gd and level/ambient_places.gd). `--no-snd50` leaves it out.
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Places := preload("res://scripts/level/ambient_places.gd")

static func build(L) -> void:
	if not AE.on() or not L.is_inside_tree(): return
	var wl: WeakRef = weakref(L)     # fix165: a lambda that captures the scene node errors ("capture was freed") if a Quit to Title frees it first
	L.get_tree().create_timer(1.0).timeout.connect(func():
		var l = wl.get_ref()
		if l != null: Places.place(l))
