extends RefCounted
## anim108: animation smoothness probe node (late file). `--anim108-probe` logs short blends / yaw spikes;
## the fixes themselves live in scripts/player/anim108.gd and the hooks in player.gd / vesk_anim.gd. `--no-anim108` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--anim108-probe"):
		var n: Node = preload("res://scripts/player/anim108.gd").new(); n.name = "Anim108Probe"
		L.add_child(n)
