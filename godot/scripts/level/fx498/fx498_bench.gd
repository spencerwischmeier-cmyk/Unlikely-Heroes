extends "res://scripts/level/fx495/fx495_bench.gd"
## fx498 bench (dev, fx498_bench.tscn; see fx495_bench.gd for the xvfb line): the crowded moments, played for real on
## Forward+ from the same random seed, with the frame's own draw calls. `--fx498-out=<prefix>` saves stills at --fx498-at.
##   slide  three crates dragged to the magnet     ring  the quake ring's dust and band
##   fall   three hornets falling in smoke         dying the Crane Bot coming apart
## Runs headless too (no stills), for the CPU cost: `--fx498-cost` prints the process time of the busiest stretch.
const SCENES := "slide,ring,fall,dying"
var kind := ""
var f := 0
var rng := RandomNumberGenerator.new()

func _run() -> void:
	var out := _arg("--fx498-out")
	var at: Array = Array(_arg("--fx498-at", "20,40,60,80").split(",")).map(func(x): return int(x))
	cam.global_position = Vector3(1.0, 3.2, 12.0); cam.look_at(Vector3(0, 1.4, 0))
	for i in 20: await get_tree().process_frame
	for k in _arg("--fx498-kinds", SCENES).split(","):
		seed(498); rng.seed = 498
		kind = k; f = 0
		var base := _draws()
		var draws: Array = []; var ms := 0.0; var emit := 0; var nodes := 0
		while f < 90:
			var t0 := Time.get_ticks_usec()
			_play(); f += 1
			emit += Time.get_ticks_usec() - t0
			await get_tree().process_frame
			if out != "" : await RenderingServer.frame_post_draw
			draws.append(_draws() - base)
			nodes = maxi(nodes, FX.get_children().filter(func(n): return n is CPUParticles3D and n.visible).size())
			if out != "" and f in at: get_viewport().get_texture().get_image().save_png("%s_%s_f%02d.png" % [out, k, f])
		draws.sort()
		print("[fx498-bench] %-6s extra draws median %d max %d | emitters max %d | asking %.0f us a frame" % [k, draws[45], draws[-1], nodes, emit / 90.0])
		kind = ""
		for i in 200: await get_tree().process_frame
	print("[fx498-bench] tally %s" % [load("res://scripts/level/fx498/fx498.gd").tally])
	get_tree().quit()

func _draws() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

## the game's own calls (magnet_crate.gd, cranebot.gd _tick_quakes / _dying, enemy_hornet.gd), its own odds
func _play() -> void:
	var t := f / 60.0
	match kind:
		"slide":
			for i in 3:
				if rng.randf() < 0.6: FX.sparks(Vector3(-6.0 + t * 7.0, 0.05, -2.0 + i * 1.6), Color(1, 0.75, 0.4), 3, 3.0)
		"ring":
			var r := 1.0 + 8.0 * t
			for i in 2:
				if rng.randf() < 0.6:
					var a := rng.randf() * TAU
					FX.puff(Vector3(cos(a) * r, 0.2, -3.0 + sin(a) * r), Color(0.85, 0.75, 0.6))
		"fall":
			for i in 3:
				if rng.randf() < 0.7: FX.smoke_trail(Vector3(-4.0 + i * 3.5 + t * 1.5, maxf(0.2, 5.0 - t * t * 3.0), -2.0 - i), 0.8)
		"dying":
			var c := Vector3(0, 2.0, -2.0)
			if rng.randf() < 14.0 / 60.0: FX.explosion(c + Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.5, 1.5), rng.randf_range(-1.8, 1.8)), rng.randf_range(0.4, 0.8))
			if rng.randf() < 10.0 / 60.0: FX.smoke_trail(Vector3(rng.randf_range(-2, 2), 2.5, -2.0 + rng.randf_range(-2, 2)), 2.0)
