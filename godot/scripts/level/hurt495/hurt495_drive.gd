extends Node
## hurt495 drive (`--hurt495-drive`, with --hurt495-log=<tsv>): the same hits every run, then quits. Run with
## `--no-title --no-bots --no-cutscenes`. 2 sizes x 8 sides x 3 places (bump 2 m, shot 10 m, from above 4 m out / 6 m up), two hits
## 1 s apart from the same side, 4 s on two cells, 4 s on one, then three knockouts: plain, one with a hit-stop running and one
## with a slow-mo running. `--hurt495-shots=<dir>` (xvfb) saves stills of a few of them. `--hurt495-calm`: flashing lights
## reduced and screen shake off.
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--hurt495-shots="): dir = a.get_slice("=", 1)
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _hit(n: int, deg: float, dist: float, up := 0.0) -> void:
	var c = Game.combat; var p: Node3D = Game.player
	c.invuln = 0.0; c.dmg_carry = 0.0
	var y: float = Game.cam.yaw + deg_to_rad(deg)
	c.hurt_player(n, p.global_position + Vector3(sin(y) * dist, up, cos(y) * dist), true)

func _snap(n: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, n], 0.88)

func _run() -> void:
	await _wait(12.0 if dir == "" else 3.0)
	var c = Game.combat; var p = Game.player
	if OS.get_cmdline_user_args().has("--hurt495-calm"): Game.reduce_flash = true; Game.shake_scale = 0.0
	var home: Vector3 = p.global_position
	if dir == "":
		for pl in [[2.0, 0.0], [10.0, 0.0], [4.0, 6.0]]:
			for n in [1, 2]:
				for i in 8:
					c.hull = c.max_hull; p.global_position = home; p.velocity = Vector3.ZERO
					await get_tree().process_frame; await get_tree().process_frame     # (hurt298 reads the hull once a frame)
					_hit(n, i * 45.0, pl[0], pl[1])
					await _wait(1.6)
		c.hull = c.max_hull; await _wait(0.1); _hit(1, 90, 10.0); await _wait(1.0); _hit(1, 95, 10.0); await _wait(2.0)
	else:
		for s in [["light_right", 1, -90.0, 10.0, 0.0], ["medium_back", 1, 180.0, 2.0, 0.0], ["heavy_left", 2, 90.0, 4.0, 0.0], ["above_right", 1, -90.0, 4.0, 6.0]]:
			c.hull = c.max_hull; p.global_position = home; p.velocity = Vector3.ZERO
			await get_tree().process_frame; await get_tree().process_frame
			_hit(s[1], s[2], s[3], s[4])
			await _wait(0.15); await _snap(s[0]); await _wait(1.0)
	for h in [2, 1]:
		c.hull = h + 1; p.global_position = home; await _wait(0.1); _hit(1, 0.0, 10.0)
		await _wait(3.0 if dir == "" else 1.2); await _snap("low_%d" % h); await _wait(1.0 if dir == "" else 0.1)
	for k in ["plain", "hitstop", "slow"]:
		c.hull = 1; p.global_position = home; p.velocity = Vector3.ZERO
		await _wait(0.5)
		if k == "hitstop": FX.hitstop = 0.07
		if k == "slow": FX.slow(0.3, 0.3)
		_hit(1, 0.0 if k != "slow" else 90.0, 3.0)
		await _wait(0.35); await _snap("ko_" + k)
		await _wait(4.5 if dir == "" else 2.0)
		print("[hurt495] after ko %s: scale %.2f locked %s hull %d fov %.2f extra %.2f lowpass %.0f busy %s" % [k, Engine.time_scale, Game.input_locked, c.hull,
			Game.cam.camera.fov, Game.cam.extra_fov, Snd.bus_fx("Music", "AudioEffectLowPassFilter").cutoff_hz, Game.main.get_node("Knockout").busy])
	print("[hurt495] drive done")
	get_tree().quit()
