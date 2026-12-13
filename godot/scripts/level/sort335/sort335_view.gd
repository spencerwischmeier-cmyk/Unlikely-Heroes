extends Node
## sort335 still tool (`--sort335-view=name:x,y,z:yaw_deg:pitch_deg[:steps:step_deg]`, repeatable; `--sort335-stills=<dir>`; xvfb,
## gl_compatibility, test-only). A camera of its own at the spot (the rig is left running but not current; HUD hidden), turned in
## `steps` steps of `step_deg` (default 5 x 6 deg) so order pops show between frames; each frame is saved as <dir>/<name>_<i>.png.
var views: Array = []
var dir := "/tmp"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sort335-stills="): dir = a.substr(17)
		if a.begins_with("--sort335-view="):
			var p := a.substr(15).split(":")
			var v := p[1].split(",")
			var fx = null
			if p.size() > 6: var f := p[6].split(","); fx = Vector3(float(f[0]), float(f[1]), float(f[2]))
			views.append({ name = p[0], at = Vector3(float(v[0]), float(v[1]), float(v[2])), yaw = float(p[2]), pitch = float(p[3]),
				steps = int(p[4]) if p.size() > 4 else 5, step = float(p[5]) if p.size() > 5 else 6.0, fx = fx })
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(9.0).timeout
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 70.0; cam.far = 4000.0
	add_child(cam); cam.current = true
	if Game.player: Game.player.set_physics_process(false)
	for v in views:
		var held: Array = []
		if v.fx != null:      # the game's own explosion (fx59: smoke by size) at the 7th field, set off once and again every 3rd still
			FX.explosion(v.fx, 1.6)
			for f in 20: await get_tree().process_frame
		for i in v.steps:
			var yaw: float = deg_to_rad(v.yaw + (i - (v.steps - 1) * 0.5) * v.step)
			cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(v.pitch), yaw, 0.0)), v.at)
			cam.reset_physics_interpolation()
			for f in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%d.png" % [dir, v.name, i])
		print("[sort335-view] %s done" % v.name)
	get_tree().quit()
