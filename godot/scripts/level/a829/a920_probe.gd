extends "res://scripts/level/a829/a829_log.gd"
## a920 dev tool (`--a920=out.tsv`, with --no-title --no-bots --no-cutscenes --liberate=all; real time): do six things that break in the
## same tick each keep their own sound? At six groups of loose props, three crates, two bots and the props go off one kind at a
## time, then all on one tick, REPS times. Every one-shot started in the next 1.2 s: time, name, kind, level at the ear, and how
## much of it was played before another sound took its player. Read by manager/a920/sum.py.
const FL := preload("res://scripts/level/flake265/flake265.gd")
const PLACES := ["plaza", "docks", "terrace", "gardens", "yard", "start"]
const KINDS := ["crates", "bots", "props", "all"]
const REPS := 3
var file := ""
var lines: Array = []
var rec := false
var t0 := 0.0
var live := {}        # player id -> [row index, length, last position]
var tag := ""

func _ready() -> void:
	super()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a920="): file = a.substr(7)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go.call_deferred()

func _now() -> float: return Time.get_ticks_usec() / 1e6

func _physics_process(_dt: float) -> void: pass

func _process(_dt: float) -> void:
	if not rec: return
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam else Game.player.global_position
	for p in Snd.pool + Snd.pool3 + _own():
		if not is_instance_valid(p): continue
		var id: int = p.get_instance_id()
		var pos: float = p.get_playback_position()
		if live.has(id) and (not p.playing or p.stream != live[id][3] or pos + 0.02 < float(live[id][2])):
			lines[live[id][0]][6] = minf(1.0, float(live[id][2]) / float(live[id][1])) if p.playing else 1.0      # (a player taken by another sound)
			live.erase(id)
		if not p.playing or p.stream == null: _pos.erase(id); continue
		if live.has(id):
			live[id][2] = pos
			var row: Array = lines[live[id][0]]
			if float(row[5]) < -60.0:      # held by boom368: silent until its beat
				var d2 := _level(p, ear)
				if d2 > -60.0: row[5] = "%.1f" % d2; row[1] = "%.3f" % (_now() - t0)
			continue
		if _seen.get(id) == p.stream and pos + 0.02 >= float(_pos.get(id, 0.0)) and _pos.has(id): _pos[id] = pos; continue
		_seen[id] = p.stream; _pos[id] = pos
		if p.stream.get("loop") == true: continue
		var nm := _name(p, p.stream)
		var db := _level(p, ear)
		live[id] = [lines.size(), maxf(p.stream.get_length(), 0.05), pos, p.stream]
		lines.append([tag, "%.3f" % (_now() - t0), nm, String(p.get_meta("n", "")), top_bus(p.bus), "%.1f" % db, 1.0])

func _level(p: Node, ear: Vector3) -> float:
	var nm := _name(p, p.stream)
	var db: float = p.volume_db + _bus_db(p.bus) + float((rms.get(nm, [-22.0]) as Array)[0])
	if p is AudioStreamPlayer3D:
		var d: float = maxf(ear.distance_to(p.global_position), 0.1)
		var g := (p as AudioStreamPlayer3D).unit_size / d
		if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
		db = -99.0 if g <= 0.0 else db + minf(linear_to_db(g), 0.0)
	return db

func _own() -> Array:
	var out: Array = []
	for id in pls:
		var p = pls[id].get_ref()
		if p != null and p.is_inside_tree() and p.get_parent() != Snd and p.get_parent().name != "World3D": out.append(p)
	return out

## `--a920-places=plaza,docks`
func part_of() -> Array:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a920-places="): return Array(a.substr(14).split(","))
	return PLACES

func _wait(s: float) -> bool:
	return await FL.wait(self, s)

func _go() -> void:
	while Game.level == null or Game.player == null: if not await FL.frame(self): return
	if not await _wait(14.0): return
	for q in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _added(q)
	var reacts := get_tree().root.find_children("React*", "Node3D", true, false).filter(func(n): return n.get("items") is Array and n.has_method("shock"))
	var crates: Node = Game.main.get_tree().root.find_children("*", "Node", true, false).filter(func(n): return n.get_script() and String(n.get_script().resource_path).ends_with("systems/crates.gd"))[0]
	print("[a920] %d prop systems" % reacts.size())
	var only := part_of()
	for place in only:
		var c0: Vector3 = Game.level.debug_spots[place][0]
		var best := Vector3.INF; var bn := 0
		for r in reacts:
			for it in r.items:
				if it.kind != "knock" or (it.home as Vector3).distance_to(c0) > 45.0: continue
				var n := 0
				for r2 in reacts: for j in r2.items: if j.kind == "knock" and (j.home as Vector3).distance_to(it.home) < 4.0: n += 1
				if n > bn: bn = n; best = it.home
		if best == Vector3.INF: print("[a920] no props near ", place); continue
		var stand := _floor(best + (c0 - best).normalized() * 6.0)
		for rep in REPS:
			for k in KINDS:
				Game.player.global_position = stand; Game.player.velocity = Vector3.ZERO
				Game.player.face_yaw = atan2(best.x - stand.x, best.z - stand.z)
				var f := (best - stand).normalized(); var side := Vector3(-f.z, 0, f.x)
				if not await _wait(0.5): return
				var cr: Array = []; var bots: Array = []
				if k in ["crates", "all"]: for i in 3: cr.append(crates.spawn(_floor(stand + f * 5.0 + side * (i - 1) * 2.0), i == 1))
				if k in ["bots", "all"]: for i in 2: bots.append(Game.main.spawn_bot("roller", _floor(stand + f * 6.5 + side * (i * 2 - 1) * 4.0)))
				if not await _wait(1.6): return
				tag = "%s\t%d\t%s" % [place, rep, k]
				for p in Snd.pool + Snd.pool3 + _own(): if p.playing: _seen[p.get_instance_id()] = p.stream; _pos[p.get_instance_id()] = p.get_playback_position()
				live.clear(); t0 = _now(); rec = true
				for b in bots: if is_instance_valid(b): b.die(true)
				for c in cr: if is_instance_valid(c): c.smash()
				if k in ["props", "all"]: for r in reacts: r.shock(best, 1.0)
				if not await _wait(1.2): return
				rec = false
				if not await _wait(1.8): return
		print("[a920] %s at %s, %d props" % [place, stand.snapped(Vector3.ONE * 0.1), bn])
	var fo := FileAccess.open(file, FileAccess.WRITE)
	fo.store_string("place\trep\tkind\tt\tfile\tkey\tbus\tdb\tplayed\n")
	for l in lines: fo.store_line("%s\t%s\t%s\t%s\t%s\t%s\t%.2f" % l)
	fo.close(); get_tree().quit(0)
