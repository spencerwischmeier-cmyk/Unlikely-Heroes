extends Node
## boss495 stills (`--boss495-stills=<dir>`, a boss zone run under xvfb with opengl3): drives the crane straight to the
## new beats and shoots each: the pair's double ring, its second drop, a one-ring stomp and Overtime.
var dir := ""
var boss: Node3D
var step := 0
var t := 0.0
var shot := {}

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss495-stills="): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss495-stills="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)

func _physics_process(dt: float) -> void:
	if get_tree().paused: return
	if boss == null or not is_instance_valid(boss):
		boss = get_tree().get_first_node_in_group("boss") as Node3D
		return
	t += dt
	Game.combat.invuln = maxf(Game.combat.invuln, 0.5)
	var st := String(boss.state)
	match step:
		0:
			if st == "idle" and OS.get_cmdline_user_args().has("--boss495-stomp"): boss._hurt(boss.hp - boss.BOSS_HP * 0.5 + 1.0); boss.force_next = "quake"; step = 2     # (just the phase 2 shots)
			elif st == "idle": boss.hp = boss.BOSS_HP * 0.7; boss.force_next = "slam"; boss.st_t = 0.0; step = 1
		1:
			var second: bool = boss.has_meta("b495_pair") and int(boss.get_meta("b495_pair")) == 1
			if st == "slam" and boss.st_t < 0.8 and not second: _shoot("pair_first")
			if st == "slam" and boss.st_t < 0.7 and second: _shoot("pair_second")
			if st == "idle" and shot.has("pair_second") or t > 40.0: boss._hurt(boss.hp - boss.BOSS_HP * 0.5 + 1.0); boss.force_next = "quake"; step = 2
		2:
			if boss.phase == 2 and st == "idle": boss.sweeps_done = 1; boss.st_t = minf(boss.st_t, 0.1)
			if st == "quake_wind" and boss.st_t < 0.4: _shoot("stomp_rear")
			for q in boss.quake_rings:
				if q.r > 5.0: _shoot("stomp_ring")
				if q.r > 9.0: _shoot("stomp_ring_far")
			if st == "spray" and boss.st_t < 0.3: _shoot("stomp_fan"); boss.hp = boss.BOSS_HP * 0.24; step = 3
		3:
			if st == "overtime" and boss.pol.ot_t > 1.2: _shoot("overtime"); step = 4
		4:
			if st == "deck": _shoot("deck"); step = 5; get_tree().create_timer(1.0).timeout.connect(get_tree().quit)

func _shoot(nm: String) -> void:
	if shot.has(nm): return
	shot[nm] = true
	get_tree().paused = true                      # software rendering runs seconds behind: hold the moment for the frame
	for i in 2: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(nm + ".jpg"), 0.9)
	get_tree().paused = false
	print("[boss495] still ", nm, " rings ", boss.quake_rings.map(func(q): return snappedf(q.r, 0.1)), " Vesk ", snappedf(Game.player.global_position.distance_to(boss.global_position), 0.1), " m off")
