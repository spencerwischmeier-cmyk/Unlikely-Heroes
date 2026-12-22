extends Node
## shadow498 stills (`--shadow498-shots=<prefix>`, dev; xvfb + gl_compatibility + --quality=pc --draw309-pc --shadow498-force): each view
## twice in one run, <prefix><name>_off.png with the changed batches not casting and _on.png with them. VIEWS: name, camera, looking at.
const VIEWS := [
	["viaduct", Vector3(3.2, 3.2, 78.0), Vector3(-4.0, 0.3, 84)],
	["freight", Vector3(27.0, 3.4, 23.0), Vector3(29.0, 0.3, 29)],
	["lantern", Vector3(-59.0, 3.2, 26.8), Vector3(-63.5, 0.3, 30)],
	["gardens2", Vector3(-54.0, 11.5, -3.0), Vector3(-50, 9.0, 4)],
	["hedge", Vector3(-52.0, 12.0, -16.0), Vector3(-51, 9.3, -9)],
	["trees", Vector3(-74.0, 12.5, -50.0), Vector3(-78, 9.0, -58)],
	["market", Vector3(-68.0, 3.0, 43.0), Vector3(-74, 0.3, 48)],
]
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shadow498-shots="): return a.get_slice("=", 1)
	return ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var views: Array = VIEWS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shadow498-view="): views = VIEWS.filter(func(v): return v[0] in a.get_slice("=", 1).split(","))
	RenderingServer.render_loop_enabled = false            # (llvmpipe: only the stills are drawn)
	if not await F.wait(self, 14.0): return
	var S: Node = get_parent().get_node("Shadow498")
	var cam := Camera3D.new(); add_child(cam); cam.fov = 60.0; cam.far = 600.0
	Game.player.visible = false
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2]); cam.make_current()
		if not await F.wait(self, 0.3): return
		for on in [false, true]:
			for g in S.changed:
				if not is_instance_valid(g): continue
				var tw: Node = g.get_node_or_null("P222Shadow")
				if tw: tw.visible = on
				else: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cam.make_current()
			for k in 3: RenderingServer.force_draw(false, 0.016)
			get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [arg(), v[0], "on" if on else "off"])
		print("[shadow498] still ", v[0])
	get_tree().quit()
