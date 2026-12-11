extends RefCounted
## notice195: citizens notice Vesk outside fights: flinch at a wrench swing, watch a jump, hopeful waves in panicking areas, the
## fountain kid follows him (scripts/level/notice195/notice195.gd). Late file. `--no-notice195` leaves it out, `--notice195-test`
## runs the headless check, `--notice195-debug` prints counts.
const N := preload("res://scripts/level/notice195/notice195.gd")

static func build(L) -> void:
	if not N.on(): return
	var d: Node3D = N.new(); d.name = "Notice195"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--notice195-test"):
		var t: Node = load("res://scripts/level/notice195/notice195_test.gd").new(); t.name = "Notice195Test"; t.D = d
		L.add_child(t)
