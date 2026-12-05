extends RefCounted
## look52 entry (called from areas/y_yard_row52.gd, a late file in final coordinates): builds the Container Row
## and Crane Bot arena look. See look52_kit.gd for the overview. `--no-look52` leaves both as they were.

const Kit := preload("res://scripts/level/yard/look52_kit.gd")
const RowLook := preload("res://scripts/level/yard/row_look52.gd")
const ArenaLook := preload("res://scripts/level/yard/arena_look52.gd")

static func build(L: Node3D) -> void:
	if not Kit.on() or not L.islands.has("yard_row"): return
	var t0 := Time.get_ticks_msec()
	var host := Node3D.new(); host.name = "Look52"; L.add_child(host)
	var n := 0
	n += RowLook.build(L, host)
	n += ArenaLook.build(L, host)
	print("[look52] %d pieces, built in %d ms" % [n, Time.get_ticks_msec() - t0])
