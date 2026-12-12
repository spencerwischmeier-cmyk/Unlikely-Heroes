extends Node
## knock318 stills (`--knock318-shots=<prefix>` [with `--no-knock318` for the "before"]): Vesk stands 0.3 m from a drop edge
## and takes the Crane Bot's outrigger shockwave push (6 m/s + 3.5 up) toward the drop; a side camera saves <prefix>_<spot>_early.png
## (0.2 s after the push) and <prefix>_<spot>_late.png (0.8 s after). Quits when done.
const K := preload("res://scripts/level/knock318/knock318.gd")
const SPOTS := [["tier2", Vector3(-85.5, 2.5, 14.5)], ["hive", Vector3(0, 0, 0)]]
var prefix := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--knock318-shots="): prefix = a.substr(17)
	_go.call_deferred()
func _go() -> void:
	while Game.level == null or Game.player == null or not Game.level.is_inside_tree(): await get_tree().physics_frame
	for i in 200: await get_tree().physics_frame
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var pl: CharacterBody3D = Game.player
	var cam := Camera3D.new(); cam.fov = 55; get_parent().add_child(cam); cam.current = true
	var s: Array = SPOTS[0]
	# stand on the rim: walk to the nearest drop in the best of 16 directions
	var best := INF; var dir := Vector3.FORWARD
	var base: Vector3 = s[1]
	pl.global_position = base; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	for i in 10: await get_tree().physics_frame
	for i in 16:
		var d := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		var dd := K.drop_dist(pl, pl.global_position, d, 6.0)
		if dd < best: best = dd; dir = d
	print("[knock318-shots] edge %.2f m dir %s" % [best, dir])
	pl.global_position = base + dir * maxf(0.0, best - 0.3); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	for i in 12: await get_tree().physics_frame
	var p0 := pl.global_position
	var side := Vector3(-dir.z, 0, dir.x)
	Game.combat.invuln = 0.0
	pl.velocity += K.push(pl, dir * 6.0 + Vector3(0, 3.5, 0), "shock")
	for f in 60:
		await get_tree().physics_frame
		cam.global_position = p0 + side * 6.0 + Vector3(0, 1.8, 0) - dir * 0.5
		cam.look_at(p0 + dir * 0.8 + Vector3(0, 0.3, 0))
		if f == 11 or f == 47:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, "early" if f == 11 else "late"])
			print("[knock318-shots] saved f=%d y=%.2f" % [f, pl.global_position.y])
	get_tree().quit()
