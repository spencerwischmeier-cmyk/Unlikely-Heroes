extends Node
## find290 stills (`--find290-shots=<dir>`, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>, xvfb + gl_compatibility):
## 1 a washer in front of Vesk, 2 the pickup (sparks, ring, card, counter), 3 a second washer 1.5 s later (its one-line card at once under
## the first), 4 a secret cache with its washer (cache burst and card, the washer's card a beat later). Saves 1280x720 PNGs, then quits.
var dir := ""
var t := 0.0
var step := 0
var col: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--find290-shots="): dir = a.get_slice("=", 1)

func _item(id: String) -> Dictionary:
	for it in col.items:
		if it.id == id and is_instance_valid(it.node): return it
	return {}

func _go(id: String, dy := -0.8, back := 4.0) -> void:
	var it := _item(id)
	if it.is_empty(): return
	var p: Node3D = Game.player
	p.global_position = it.node.global_position + Vector3(0, dy, 0); p.velocity = Vector3.ZERO

func _snap(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	print("[find290-shots] ", n)

func _process(dt: float) -> void:
	if Game.player == null or Game.level == null or dir == "": return
	t += dt
	if col == null: col = Game.main.get_node_or_null("Collectibles")
	match step:
		0: if t > 3.0:
			Game.complete("yard"); Game.complete("dodger_launch"); Game.hud.h93.combat_t = -100.0
			var it := _item("w1")
			var p: Node3D = Game.player
			p.global_position = it.node.global_position + Vector3(-3.0, -0.8, 0); p.velocity = Vector3.ZERO
			step = 1; t = 0.0
		1: if t > 0.6: _snap("find290_1_washer_ahead"); _go("w1"); step = 2; t = 0.0
		2: if t > 0.35: _snap("find290_2_pickup"); step = 3; t = 0.0
		3: if t > 1.5: _go("w2"); step = 4; t = 0.0
		4: if t > 0.4: _snap("find290_3_second_washer"); _go("sec_sign"); step = 5; t = 0.0
		5: if t > 0.45: _snap("find290_4_cache_then_washer"); step = 6; t = 0.0
		6: if t > 0.6: _snap("find290_5_cache_after"); get_tree().quit()
