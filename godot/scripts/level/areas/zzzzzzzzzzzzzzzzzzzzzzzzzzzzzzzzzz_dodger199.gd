extends RefCounted
## dodger199: Dodger in the calm areas: a guard pass after his follow (lens, stuck in colliders, face, collider-less props),
## checkpoint/find pacing and a voice hold for citizen/PA lines (scripts/level/dodger199/dodger199.gd). Late file.
## `--no-dodger199` leaves it out; `--dodger199-probe` runs the measuring probe (dodger199_probe.gd).
const D := preload("res://scripts/level/dodger199/dodger199.gd")
static func build(L) -> void:
	if D.on():
		var n: Node = D.new(); n.name = "Dodger199"
		L.add_child(n)
	if OS.get_cmdline_user_args().has("--dodger199-probe"):
		var p: Node = load("res://scripts/level/dodger199/dodger199_probe.gd").new(); p.name = "Dodger199Probe"
		L.add_child(p)
