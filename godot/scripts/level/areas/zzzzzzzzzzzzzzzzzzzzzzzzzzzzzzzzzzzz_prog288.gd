extends RefCounted
## prog288: late file. Level progress screen / counters tell the truth (scripts/level/prog288/prog288.gd, `--no-prog288`);
## `--prog288-probe` adds the checkpoint probe (prog288_probe.gd, on the tree root so it outlives Quit to Title).
const P := preload("res://scripts/level/prog288/prog288.gd")
static func build(L) -> void:
	if P.ON:
		var n: Node = P.new(); n.name = "Prog288"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--prog288-probe"):
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		if root.get_node_or_null("Prog288Probe") == null:
			var p: Node = load("res://scripts/level/prog288/prog288_probe.gd").new(); p.name = "Prog288Probe"
			root.add_child.call_deferred(p)
