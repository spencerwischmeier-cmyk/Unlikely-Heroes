extends Node
## jumpcue275 still: `--jumpcue275-still=<png>` (xvfb compat, `--no-bots --at=<area>`). After the level settles, pops
## Vesk up with a high jump and saves the frame at the top of it, so the contact dot can be looked at in the drawn game.
var out := ""
var t := 0.0
var y0 := 0.0
var phase := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
func _physics_process(dt: float) -> void:
	var p = Game.player
	if p == null: return
	t += dt
	if phase == 0 and t > 5.0 and p.grounded:
		y0 = p.global_position.y; p.velocity.y = 11.0; phase = 1
	elif phase == 1 and p.velocity.y < 0.0 and p.global_position.y > y0 + 1.0:
		phase = 2
		get_tree().paused = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out)
		print("[jumpcue275] still saved ", out, " height ", p.global_position.y - y0)
		get_tree().quit()
	elif t > 20.0: get_tree().quit()
