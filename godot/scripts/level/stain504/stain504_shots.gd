extends Node
## `--stain504-shots=<dir>` (xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): one or two of each kind
## of mark, from the player's height, the same places with and without --no-stain504, then quits.
const TAKE := [["look64", "blot", 2], ["look64", "slab", 1], ["look64", "crack", 1], ["look64", "grate", 1], ["look68", "blot", 1], ["look68", "speck", 1], ["look68", "track", 1], ["look64", "streak", 1]]
var dir := ""

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(25.0).timeout
	RenderingServer.render_loop_enabled = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam); cam.make_current()
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.set_physics_process(false); Game.player.global_position = Vector3(0, 0.2, 300)
	var sp := (Game.level as Node3D).get_world_3d().direct_space_state
	for e in TAKE:
		var tex = load("res://scripts/level/%s/%s.gd" % [e[0], e[0]])._mats.get("tex_" + String(e[1]))
		var l: Array = []
		for mi in Game.level.find_children("L%s_*" % String(e[0]).substr(4), "MultiMeshInstance3D", true, false):
			var m := (mi as MultiMeshInstance3D).material_override as StandardMaterial3D
			if m == null or m.albedo_texture != tex: continue
			for x in mi.get_meta("xforms", []): l.append((mi as Node3D).global_transform * (x as Transform3D))
		print("[stain504-shots] %s %s: %d" % [e[0], e[1], l.size()])
		if l.is_empty(): continue
		var wall: bool = e[1] == "streak"
		for k in int(e[2]):
			# the biggest one with open air round it, k-th
			l.sort_custom(func(a, b): return a.basis.x.length() > b.basis.x.length())
			var got := 0; var took := false
			for x: Transform3D in l:
				var c := x.origin + (Vector3(0, -x.basis.y.length() * 0.5, 0) if wall else Vector3(0, 0.05, 0))
				var dirs: Array = [x.basis.z.normalized() * 2.6] if wall else range(10).map(func(i): return Vector3(cos(TAU * i / 10.0) * 2.8, 1.7, sin(TAU * i / 10.0) * 2.8))
				for v: Vector3 in dirs:
					if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(c + v * 0.06, c + v * 1.15)).is_empty() or not sp.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.15, 0), c + Vector3(0, 2.0, 0))).is_empty(): continue
					got += 1
					if got <= k * 3: break
					cam.global_position = c + v; cam.look_at(c, Vector3.UP); took = true; break
				if took: break
			if not took: print("  no open one"); continue
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s%d.png" % [dir, e[0], e[1], k])
	get_tree().quit()
