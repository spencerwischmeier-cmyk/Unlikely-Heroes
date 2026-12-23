extends "res://scripts/level/a829/a829_log.gd"
## a829 dev tool (`--a829-all=out.tsv`): every sound started over a whole run (a story bot run, say): starts, how many of them could
## be heard, the loudest, starts doubled within 0.06 s. Written every 20 s, so a run cut off by its time limit still counts.
var file := ""
var _w := 0.0

func _ready() -> void:
	super()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a829-all="): file = a.substr(11)
	for q in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _added(q)

func _physics_process(dt: float) -> void:
	t += dt; _w += dt
	var cam := get_viewport().get_camera_3d()
	for id in pls.keys():
		var p = pls[id].get_ref()
		if p == null: pls.erase(id); _seen.erase(id); _pos.erase(id); continue
		if not p.playing or p.stream == null: _seen.erase(id); continue
		var s: AudioStream = p.stream
		var pos: float = p.get_playback_position()
		var fresh: bool = _seen.get(id) != s or pos + 0.01 < float(_pos.get(id, 0.0))
		_seen[id] = s; _pos[id] = pos
		if not fresh: continue
		var nm := _name(p, s)
		var db: float = p.volume_db + _bus_db(p.bus) + float((rms.get(nm, [-22.0]) as Array)[0])
		if p is AudioStreamPlayer3D and cam:
			var d: float = maxf(cam.global_position.distance_to(p.global_position), 0.1)
			var g := (p as AudioStreamPlayer3D).unit_size / d
			if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
			db = -99.0 if g <= 0.0 else db + (minf(linear_to_db(g), 0.0) if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED else 0.0)
		var e: Array = got.get_or_add(nm, [0, 0, -99.0, 0])
		e[0] += 1; e[2] = maxf(e[2], db)
		if db < FLOOR: continue
		e[1] += 1
		var l: Array = lastst.get(nm, [-9.0, 0])
		if t - float(l[0]) < 0.06 and l[1] != id: e[3] += 1
		lastst[nm] = [t, id]
	if _w > 20.0 and file != "":
		_w = 0.0
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_line("sound\tstarts\theard\tloudest\tdoubled\t%.0f s" % t)
		for k in got: f.store_line("%s\t%d\t%d\t%.1f\t%d" % ([k] + got[k]))
