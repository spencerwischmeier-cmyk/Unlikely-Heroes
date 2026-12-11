extends RefCounted
## kick216: late file. The ground answers Vesk's landings, dashes, slides and strides with what it is made of:
## scripts/level/kick216/kick216.gd. `--no-kick216` turns it off; `--kick216-shots=<prefix>` saves stills (dev).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if "--no-kick216" in args: return
	var K: Node = load("res://scripts/level/kick216/kick216.gd").new(); K.name = "Kick216"; L.add_child(K)
	for a in args:
		if a.begins_with("--kick216-shots="):
			var S: Node = load("res://scripts/level/kick216/kick216_shots.gd").new(); S.name = "Kick216Shots"; L.add_child(S)
