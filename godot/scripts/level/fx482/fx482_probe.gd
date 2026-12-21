extends Node
## fx482 probe (dev, `--fx482-probe`; xvfb + gl_compatibility, --fixed-fps 60). FX's pooled bursts, fired 3 m in front of
## a still camera on Dock Plaza: for every frame of each burst, the FX emitters at that point read back from their
## multimesh (slots alive / never born (black) / not alive with a stale colour) and the frame's centre brightness;
## stills of every frame with a not-alive slot (`--fx482-shot=<prefix>`). Each kind is fired 3 times (first use of a
## pooled emitter, then reuse). Then quits.
var _a := OS.get_cmdline_user_args()
var cam: Camera3D
func _arg(k: String, d: String) -> String:
	for x in _a: if x.begins_with(k + "="): return x.substr(k.length() + 1)
	return d
func _ready() -> void: _run.call_deferred()

func _slots(p: CPUParticles3D) -> Dictionary:
	var rid := p.get_base()
	var n := RenderingServer.multimesh_get_instance_count(rid)
	var buf := RenderingServer.multimesh_get_buffer(rid)
	var st := buf.size() / maxi(n, 1)
	var r := { alive = 0, black = 0, stale = 0, stale_col = Color(), at = Vector3.ZERO }
	for i in n:
		var o := i * st
		if Vector3(buf[o], buf[o + 4], buf[o + 8]).length() > 0.0:
			r.alive += 1; r.at += p.global_transform * Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
		elif buf[o + 12] == 0.0 and buf[o + 13] == 0.0 and buf[o + 14] == 0.0 and buf[o + 15] > 0.0: r.black += 1
		elif buf[o + 15] > 0.0: r.stale += 1; r.stale_col = Color(buf[o + 12], buf[o + 13], buf[o + 14], buf[o + 15])
	if r.alive > 0: r.at /= r.alive
	return r

func _crop_mean() -> float:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width(); var h := img.get_height()
	var c := img.get_region(Rect2i(w / 3, h / 3, w / 3, h / 3)); c.resize(32, 18)
	var t := 0.0
	for y in 18:
		for x in 32:
			var px := c.get_pixel(x, y); t += (px.r + px.g + px.b) / 3.0
	return t / 576.0 * 255.0

func _run() -> void:
	while Game.player == null or Game.level == null: await get_tree().process_frame
	for i in 200: await get_tree().process_frame
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 60.0; Game.level.add_child(cam); cam.current = true
	Game.player.visible = false; Game.player.set_physics_process(false)
	var spot := Vector3(0, 7.3, 28)
	Game.player.global_position = spot - Vector3(0, 1, 0)
	cam.global_position = spot; cam.look_at(spot + Vector3(10, -1.2, 0))
	var P := spot + (-cam.global_basis.z) * 3.0
	for i in 30: await get_tree().process_frame
	var shot := _arg("--fx482-shot", "")
	var fx: Node = get_tree().root.get_node("FX")
	var total := 0; var bad := 0
	var kinds := _arg("--fx482-kinds", "puff,dust,wisp,smoke_trail,explosion,hit_sparks,death_burst").split(",")
	for kind in kinds:
		for rep in int(_arg("--fx482-reps", "3")):
			await RenderingServer.frame_post_draw
			var base := _crop_mean()
			var before := {}
			for n in fx.get_children(): before[n.get_instance_id()] = true
			match kind:
				"puff": FX.puff(P)
				"dust": FX.dust(P, 10, 1.4)
				"wisp": FX.wisp(P)
				"smoke_trail": FX.smoke_trail(P)
				"explosion": FX.explosion(P, 0.6)
				"hit_sparks": FX.hit_sparks(P, Vector3.LEFT)
				"death_burst": FX.death_burst(P, 0.6)
			var ems: Array = []
			for n in fx.get_children():
				if n is CPUParticles3D and (n as CPUParticles3D).global_position.distance_to(P) < 0.6 and (n as CPUParticles3D).emitting \
						and preload("res://scripts/level/black481/black481.gd")._billboard(n): ems.append(n)   # a lit mesh (chunks) with a zero basis is not drawn
			var row := ""
			var saved_dead := false
			for f in 120:
				await RenderingServer.frame_post_draw
				var s := { alive = 0, black = 0, stale = 0, at = "" }
				var stale_col := ""
				var any_vis := false
				for e in ems:
					if not is_instance_valid(e) or not (e as Node3D).is_visible_in_tree(): continue
					any_vis = true
					# the engine stops drawing an emitter (0 visible instances) the frame after its last particle dies
					if RenderingServer.multimesh_get_visible_instances((e as CPUParticles3D).get_base()) == 0: continue
					var r := _slots(e)
					s.alive += r.alive; s.black += r.black; s.stale += r.stale
					if r.alive > 0 and s.at == "": s.at = str(((r.at as Vector3) - P).snapped(Vector3.ONE * 0.1))
					if r.stale > 0: stale_col = (r.stale_col as Color).to_html()
				if not any_vis: break
				total += 1
				var m := _crop_mean()
				if _a.has("--fx482-verbose") and f % 3 == 0: row += " f%d:%.0f a%d@%s" % [f, m, s.alive, s.at]
				if s.black + s.stale > 0:
					bad += 1
					row += " f%d:%.0f a%d B%d S%d%s" % [f, m, s.alive, s.black, s.stale, ("(" + stale_col + ")") if stale_col != "" else ""]
					if shot != "" and rep == 0 and (s.alive > 0 or not saved_dead):
						if s.alive == 0: saved_dead = true
						get_viewport().get_texture().get_image().save_png("%s_%s_f%d.png" % [shot, kind, f])
				elif shot != "" and rep == 0 and s.alive > 0 and f % 6 == 0:
					get_viewport().get_texture().get_image().save_png("%s_%s_f%d.png" % [shot, kind, f])
			print("[fx482] %s #%d (%d emitters, %s) base %.0f |%s" % [kind, rep, ems.size(), "new" if ems.any(func(e): return not before.has(e.get_instance_id())) else "pooled", base, row if row != "" else " no not-alive slot drawn"])
			for i in 40: await get_tree().process_frame
	print("[fx482] frames with an FX burst on screen %d, with a not-alive slot drawn %d" % [total, bad])
	if preload("res://scripts/level/keep494/keep494.gd").ON:   # keep494: with keep-scale on a not-alive slot's zero basis draws nothing
		print("[fx482] keep494 on: the not-alive slots counted above are in the buffer but collapse to nothing")
	get_tree().quit()
