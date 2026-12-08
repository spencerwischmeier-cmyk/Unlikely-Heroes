extends Node
## clean140 dev still recorder for story-auto walks (--clean140-route=<prefix>,<seconds between shots>): saves the real game view,
## HUD hidden, every N seconds as <prefix>_NN.png. Dev tool only.
var prefix := ""
var every := 12.0
var _t := 0.0
var _n := 0

func _process(dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_t += dt
	if _t < every: return
	_t = 0.0
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	await RenderingServer.frame_post_draw
	var pl: Node3D = game.player
	get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [prefix, _n])
	print("[clean140-route] ", _n, " at ", pl.global_position.snapped(Vector3.ONE * 0.1))
	_n += 1
