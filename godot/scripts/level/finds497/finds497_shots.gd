extends Node
## finds497 stills (`--finds497-shots=<dir>`, xvfb GL compat, --fixed-fps 30, with --no-title --no-bots --no-cutscenes --no-capture
## --save=<scratch>): one pickup, a picture every second frame from the touch to just after the catch.
var dir := ""

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 30: await get_tree().process_frame
	var it: Dictionary = {}
	for i in Game.main.get_node("Collectibles").items: if i.id == "yard_w1": it = i
	var p: Vector3 = it.node.global_position
	Game.player.global_position = p + Vector3(1.9, -0.8, 0); Game.player.velocity = Vector3.ZERO
	Game.cam.yaw = PI * 1.15; Game.cam.pitch = -0.2
	if Game.cam.has_method("snap"): Game.cam.snap(Game.player)
	for i in 8: await get_tree().process_frame
	Game.player.global_position = p + Vector3(1.2, -0.8, 0)
	for i in 9:
		for k in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%02d.jpg" % [dir, i], 0.88)
	get_tree().quit()
