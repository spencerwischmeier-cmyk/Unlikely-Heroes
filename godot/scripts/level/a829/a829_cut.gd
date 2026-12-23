extends "res://scripts/level/a829/a829_log.gd"
## a829 dev tool (`--a829-cut=out.tsv [--a829-last=<cutscene>] [--a829-after=10]`): every sound started while a cutscene plays and in the
## seconds after it, on the cutscene's own time, with its level at the start; and each bus's level per second. Quits once
## `last` and its seconds after are written. With `--cut=<id> --no-bots`, or in a story run with cutscenes on.
## Real time only (no --fixed-fps). Compare two builds with manager/a829b/cutcmp.py (rounds: two or more a side).
var file := ""
var last := ""
var after := 10.0
var id := ""
var ct := 0.0
var left := -1.0
var lines: Array = []
var sec := 0
var acc_b := {}
var acc_n := 0

func _ready() -> void:
	super()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a829-cut="): file = a.substr(11)
		if a.begins_with("--a829-last="): last = a.substr(12)
		if a.begins_with("--a829-after="): after = float(a.substr(13))
	for q in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _added(q)

func _write() -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("cut\tkind\tt\tsound\tbus\tdb\tlooped\n" + "\n".join(lines) + "\n")

func _physics_process(dt: float) -> void:
	if _done or Game.main == null: return
	t += dt
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	var now: String = str(cs.playing) if cs else ""
	if now != "" and now != id:
		id = now; ct = 0.0; sec = 0; acc_b = {}; acc_n = 0
		print("[a829] cut %s starts" % id)
	var on := id != ""
	if on:
		ct += dt
		if now == id: left = after
		else:
			if left == after: lines.append("%s\tend\t%.2f\t-\t-\t0\t0" % [id, ct])
			left -= dt
	var cam := get_viewport().get_camera_3d()
	for k in pls.keys():
		var p = pls[k].get_ref()
		if p == null: pls.erase(k); _seen.erase(k); _pos.erase(k); continue
		if not p.playing or p.stream == null: _seen.erase(k); continue
		var s: AudioStream = p.stream
		var pos: float = p.get_playback_position()
		var fresh: bool = _seen.get(k) != s or pos + 0.01 < float(_pos.get(k, 0.0))
		_seen[k] = s; _pos[k] = pos
		if not on: continue
		var nm := _name(p, s)
		var db: float = p.volume_db + _bus_db(p.bus) + float((rms.get(nm, [-22.0]) as Array)[0])
		if p is AudioStreamPlayer3D and cam:
			var d: float = maxf(cam.global_position.distance_to(p.global_position), 0.1)
			var g := (p as AudioStreamPlayer3D).unit_size / d
			if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
			db = -99.0 if g <= 0.0 else db + (minf(linear_to_db(g), 0.0) if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED else 0.0)
		var b := top_bus(p.bus)
		acc_b[b] = float(acc_b.get(b, 0.0)) + pow(10.0, db / 10.0)
		var looped: bool = s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)
		if fresh: lines.append("%s\tstart\t%.2f\t%s\t%s\t%.1f\t%d" % [id, ct, nm, b, db, int(looped)])
	if not on: return
	acc_n += 1
	if int(ct) > sec:
		for b in acc_b: lines.append("%s\tbus\t%d\t-\t%s\t%.1f\t0" % [id, sec, b, _db(float(acc_b[b]) / acc_n)])
		sec = int(ct); acc_b = {}; acc_n = 0
	if left <= 0.0:
		_write()
		print("[a829] cut %s written, %.1f s" % [id, ct])
		if id == last or last == "": _done = true; get_tree().quit(0)
		id = ""
