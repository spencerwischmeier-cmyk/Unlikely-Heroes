extends Node
## beat500 timer (dev only): `--beat500-time` with --no-title --no-cutscenes --no-bots. 45 s in, each story zone is begun and won
## on the spot (story.gd's own functions, no fight), and the longest frames of the next 4 s are printed over a normal one.
func _ready() -> void: _run.call_deferred()

func _watch(what: String, f: Callable, secs := 4.0) -> void:
	await get_tree().process_frame
	var t := Time.get_ticks_usec(); f.call()
	var call := (Time.get_ticks_usec() - t) / 1000.0
	var fr: Array = []; var last := t; var at := 0.0
	while at < secs:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); fr.append([(now - last) / 1000.0, at]); last = now
		at += get_process_delta_time()
	var s := fr.map(func(e): return e[0]); s.sort()
	fr.sort(); fr.reverse()
	print("[beat500] %-28s call %6.1f ms  normal %5.1f  longest %s" % [what, call, s[s.size() / 2], ", ".join(fr.slice(0, 5).map(func(e): return "%.0f at %.2f s" % e))])

func _run() -> void:
	await get_tree().create_timer(45.0).timeout
	await _watch("nothing", func(): pass)
	if OS.get_cmdline_user_args().has("--beat500-jobs"): await _jobs(); get_tree().quit(); return
	var st: Node = Game.story
	for i in st.zones.size():
		var z: Dictionary = st.zones[i]
		if String(z.id).contains("boss"): continue
		st.index = i
		await _watch("won: " + str(z.id), func(): st.active = true; st._clear(z))
	get_tree().quit()

func _find(path: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with(path): return n
	return null

func _jobs() -> void:
	var J := _find("systems/side_jobs.gd"); var L := _find("systems/levelup_show.gd"); var P := _find("systems/dodger_ping.gd")
	for r in ["first ", "again "]:
		for j in J.JOBS:
			if not J.pads.has(j.id): continue
			Game.player.global_position = J.pads[j.id].pos + Vector3.UP * 0.2
			for k in 40: await get_tree().physics_frame
			await _watch(r + "job starts: " + j.id, func(): J._start(j.id), 1.5)
			await _watch(r + "job called off: " + j.id, func(): J._abort("TEST"), 1.0)
		for w in Game.data.unlocked.keys() if Game.data.unlocked is Dictionary else []:
			if Game.combat.has_method("equip"): await _watch(r + "gun: " + str(w), func(): Game.combat.equip(str(w)), 1.0)
		await _watch(r + "ping", func(): P.try_ping(), 1.5)
		await _watch(r + "level up", func(): L.play(Game.combat.current, 2), 6.0)
		await _watch(r + "level up to 5", func(): L.play(Game.combat.current, 5), 6.0)
		await _watch(r + "knockout", func(): Game.combat.damage(9999.0, Game.player.global_position) if Game.combat.has_method("damage") else Game.player.respawn(), 6.0)
