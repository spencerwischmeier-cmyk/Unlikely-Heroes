extends Node
## forge569 bench, no level: the gun level-up scene held at a few moments, as the PC's own renderer draws it.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1280x720 res://tools/forge569_bench.tscn -- <out prefix> --quality=pc
const CUT := preload("res://scripts/ui/upgrade_cutaway.gd")
const GUNS := {arc_lancer = Color(0.45, 0.95, 1.0), scatter_bloom = Color(1.0, 0.45, 0.65), thump_lobber = Color(0.5, 1.0, 0.45), seeker_hive = Color(1.0, 0.8, 0.25)}

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]; var k := 0
	for id in GUNS:
		seed(569)
		var c = CUT.new(); c.setup(id, 5 if id == "seeker_hive" else 3, GUNS[id])
		var t0 := Time.get_ticks_usec(); add_child(c); t0 = Time.get_ticks_usec() - t0
		var t1 := Time.get_ticks_usec(); for i in 20: c._build_tendrils(1.0)
		print("[forge569] built in %.1f ms, bolts %.2f ms a redraw (18 a second)" % [t0 / 1000.0, (Time.get_ticks_usec() - t1) / 20000.0])
		for at in ([0.9, 2.0] if k < 2 else [2.0]):
			c.hold = at
			while c.t < at: await get_tree().process_frame
			if c.pivot: c.pivot.rotation.y = -0.6             # the same side in every picture
			await get_tree().process_frame; await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%.1f.png" % [out, id, at]); print("[forge569] ", id, " ", at)
		c.queue_free(); k += 1
	get_tree().quit()
