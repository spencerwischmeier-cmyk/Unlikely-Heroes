extends Node
## fix496 dev test: `--no-title --no-bots --no-cutscenes --no-capture --save=<name> --fix496-test`. Reloads the scene 3 times about a
## second after walk154 and walk156 swapped their boxes (inside their 3 s hold), lets the last load settle, and counts bodies left outside the tree.
const LOADS := 3

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--fix496-test"): _run.call_deferred()

func _held() -> int:
	return Node.get_orphan_node_ids().filter(func(id): return instance_from_id(id) is StaticBody3D and (instance_from_id(id) as Node).get_parent() == null).size()

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var n := int(Game.get_meta("f496_n", 0))
	var w: Node = Game.main.find_child("Walk154", true, false)
	if w == null:
		for c in Game.main.find_children("*", "", true, false):
			if c.get_script() and (c.get_script() as Script).resource_path.ends_with("/walk154.gd"): w = c; break
	if w == null: print("[fix496] FAIL walk154 is not there"); get_tree().quit(1); return
	if n < LOADS:
		var t := 0.0
		while w._old.is_empty() and t < 20.0: await get_tree().process_frame; t += get_process_delta_time()
		await get_tree().create_timer(0.5).timeout
		print("[fix496] load %d: %d boxes held, done %s, %d bodies outside the tree" % [n, w._old.size(), w.done, _held()])
		Game.set_meta("f496_n", n + 1)
		Game.set_meta("f496_held", int(Game.get_meta("f496_held", 0)) + (0 if w.done else w._old.size()))
		preload("res://scripts/level/flake265/flake265.gd").reload.call_deferred(get_tree())   # as the menus do it
		return
	var t2 := 0.0
	while not w.done and t2 < 30.0: await get_tree().process_frame; t2 += get_process_delta_time()
	await get_tree().create_timer(1.0).timeout
	var held := int(Game.get_meta("f496_held", 0))
	var left := _held()
	print("[fix496] %s the reloads came while boxes were held %d" % ["PASS" if held > 0 else "FAIL", held])
	print("[fix496] %s no body is left outside the tree after them %d" % ["PASS" if left == 0 else "FAIL", left])
	get_tree().quit(0 if held > 0 and left == 0 else 1)
