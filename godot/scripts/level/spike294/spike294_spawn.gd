extends Node
## spike294 spawn timing (`--spike294-spawn[=kinds]`, with --no-bots --no-title --no-cutscenes --no-capture): 20 s in,
## spawns each kind (default roller,plated,hornet,crew,chief) three times near Vesk, one a second, and prints how long
## Game.main.spawn_bot took (the bot's own _ready, its model and every node_added listener run inside it) and how
## long the next frame took. Then quits.
var kinds: Array = ["roller", "plated", "hornet", "crew", "chief"]
var t := 0.0
var q: Array = []
var last := 0
var watch := -1.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spike294-spawn="): kinds = Array(a.substr(17).split(","))
	for k in kinds: for i in 3: q.append(k)
func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	if watch >= 0.0:
		print("[spike294] next frame %.1f ms" % ((now - last) / 1000.0)); watch = -1.0
	last = now
	t += dt
	if t < 20.0: return
	if q.is_empty():
		for b in get_tree().get_nodes_in_group("bots"): b.queue_free()
		get_tree().quit(); return
	if fmod(t, 1.0) > dt * 1.5: return
	var k: String = q.pop_front()
	var p: Vector3 = Game.player.global_position + Vector3(8, 0, 0)
	var t0 := Time.get_ticks_usec()
	var b = Game.main.spawn_bot(k, p, Rect2(p.x - 10, p.z - 10, 20, 20))
	print("[spike294] spawn %s %.1f ms" % [k, (Time.get_ticks_usec() - t0) / 1000.0])
	if b is Node: b.set_physics_process(false)
	watch = 1.0
	last = Time.get_ticks_usec()
