extends RefCounted
## docks105 (beta pass 19): Cargo Docks fight readability. Late file (final coordinates); the parts live in
## scripts/level/docks105/docks_fight.gd. `--no-docks105` leaves it all out (crowd keep-clear, crate colours, clutter, crane block).
const Fight := preload("res://scripts/level/docks105/docks_fight.gd")

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-docks105"): return
	Fight.install(L)
