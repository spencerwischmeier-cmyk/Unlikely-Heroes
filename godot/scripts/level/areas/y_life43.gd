extends RefCounted
## life43: ambient life for Dock Plaza and the Cargo Docks (scripts/level/life/life.gd, data in life_data.gd).
## Late file (final coordinates). `--no-life43` leaves it out; `--life43-calm` / `--life43-panic` force the story state.

const Life := preload("res://scripts/level/life/life.gd")
const Data := preload("res://scripts/level/life/life_data.gd")

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-life43"): return
	var n: Node3D = Life.new(); n.name = "Life43"
	L.add_child(n)
	n.setup(Data.SKYHARBOR)
