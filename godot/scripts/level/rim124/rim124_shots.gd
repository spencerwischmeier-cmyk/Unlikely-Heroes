extends Node
## rim124 still tool: when two or more live bots are near Vesk in a running fight, saves <prefix>_1..3.png (the game camera,
## HUD hidden), a few seconds apart, then quits.
var prefix := ""
var n := 0
var wait := 0
var cool := 0

func _process(_dt: float) -> void:
	if prefix == "" or n >= 3: return
	var game: Node = get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	var pl: Node3D = game.player
	cool -= 1
	if cool > 0: return
	var near := 0; var close := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or (b.get("dead") == true): continue
		var d: float = (b as Node3D).global_position.distance_to(pl.global_position)
		if d < 16.0: near += 1
		if d < 12.0: close += 1
	if close < 1: wait = 0; return
	wait += 1
	if wait < 12: return
	wait = 0
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, n + 1])
	print("[rim124] still ", n + 1)
	n += 1; cool = 240
	if n >= 3: get_tree().quit()
