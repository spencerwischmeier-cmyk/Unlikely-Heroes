extends RefCounted
## mouse266: late file. Adds the tick-start aim lead (scripts/level/mouse266/mouse266.gd, PC, `--no-mouse266`) and,
## with `--mouse266-probe`, the mouse feel checker (mouse266_probe.gd).
const M := preload("res://scripts/level/mouse266/mouse266.gd")
static func build(L) -> void:
	if M.ON and not OS.get_cmdline_user_args().has("--no-mouse266-aim"):   # (test: the aim lead alone off)
		var a := M.Aim.new(); a.name = "Mouse266Aim"; L.add_child(a)
	if OS.get_cmdline_user_args().has("--mouse266-probe"):
		var p: Node = load("res://scripts/level/mouse266/mouse266_probe.gd").new(); p.name = "Mouse266Probe"
		L.add_child(p)
