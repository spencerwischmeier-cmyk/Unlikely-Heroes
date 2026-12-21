extends Node
## sound495 dev probe: what each place sounds like (real mix, recorded). `--sound495-probe=<dir>` with
## --no-title --no-cutscenes --no-bots --no-capture (and --auto-continue --save=<finished save> for after the boss).
## Parks Vesk on every island's floor, mutes Music and Voice, records the Master bus for SECS and writes
## <dir>/<island>.wav plus <dir>/rows<shard>.tsv: LOOP rows (each looping player heard, its level at the camera) and
## SHOT rows (each one-shot that started, its level and distance). Real time (never --fixed-fps: the mixer runs on the
## wall clock). `--sound495-secs=N`, `--sound495-only=a,b`, `--sound495-shard=i/n`, `--sound495-novw` (no wav),
## `--sound495-inv=<tsv>`: instead, list what is visible per island (node name stems) and quit.
## Read with tools/sound495_sum.py.
const F := preload("res://scripts/level/flake265/flake265.gd")
const LogT := preload("res://scripts/level/mix233/mix233_log.gd")
var dir := ""
var secs := 20.0
var only: PackedStringArray = []
var shard := 0
var shards := 1
var H: Node                       # mix233's namer / bus reader (not in the tree: its logging stays off)
var rows: Array = []
var _st := {}
var _spot := ""
var _on := false
var _t := 0.0
var _players: Array = []
var _scan := 0.0

func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return ""

func _ready() -> void:
	process_priority = 20000
	dir = _arg("--sound495-probe")
	if _arg("--sound495-secs") != "": secs = float(_arg("--sound495-secs"))
	if _arg("--sound495-only") != "": only = _arg("--sound495-only").split(",")
	if _arg("--sound495-shard") != "": shard = int(_arg("--sound495-shard").get_slice("/", 0)); shards = int(_arg("--sound495-shard").get_slice("/", 1))
	_run.call_deferred()

func _run() -> void:
	if not await F.wait(self, 16.0): return
	var L = Game.level
	if _arg("--sound495-inv") != "": _inventory(_arg("--sound495-inv")); get_tree().quit(); return
	H = LogT.new()
	var f := FileAccess.open("res://scripts/level/mix233/rms.json", FileAccess.READ)
	if f: H.rms = JSON.parse_string(f.get_as_text())
	for b in ["Music", "Voice"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	var pl: Node3D = Game.player
	var i := -1
	for n in L.islands:
		i += 1
		if not only.is_empty():
			if not only.has(String(n)): continue
		elif i % shards != shard: continue
		var at := _floor(L.islands[n], float(L.heights.get(n, 0.0)))
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.global_position = at + Vector3(0, 1.1, 0)
		if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
		if not await F.wait(self, 5.0): return
		_spot = n; _t = 0.0; _on = true
		rec.set_recording_active(true)
		var k := 0.0
		while _t < secs:
			if _t >= k:
				if int(k) % 2 == 0: _loops()
				if Snd.talking(): rows.append("TALK\t%s\t%d" % [n, int(k)])     # the mix dips the ambience under a voice line
				k += 1.0
			if not await F.frame(self): return
		rec.set_recording_active(false); _on = false
		var w := rec.get_recording()
		if w: w.save_to_wav("%s/%s.wav" % [dir, n])
		rows.append("SPOT\t%s\t%s\t%s\t%.1f" % [n, Snd.director.area, str(at.snapped(Vector3.ONE)), AudioServer.get_time_since_last_mix()])
		print("[sound495] %s area=%s calm=%s" % [n, Snd.director.area, Snd.director.calm])
	var fa := FileAccess.open("%s/rows%d.tsv" % [dir, shard], FileAccess.WRITE)
	fa.store_string("\n".join(rows) + "\n"); fa.close()
	H.free()
	get_tree().quit()

static func _floor(r: Rect2, y: float) -> Vector3:
	var ss := (Game.level as Node3D).get_world_3d().direct_space_state
	for k in 14:
		var c := r.get_center() + Vector2(cos(k * 2.4), sin(k * 2.4)) * minf(r.size.x, r.size.y) * 0.03 * k
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, y + 3.0, c.y), Vector3(c.x, y - 2.0, c.y)); q.collision_mask = 1
		var h := ss.intersect_ray(q)
		if not h.is_empty() and h.normal.y > 0.8 and absf(h.position.y - y) < 1.0: return h.position
	return Vector3(r.get_center().x, y, r.get_center().y)

func _level(p: Node, nm: String) -> float:
	var db: float = p.volume_db + H._bus_db(p.bus) + float(H.rms.get(nm, [-22.0])[0])
	if p is AudioStreamPlayer3D:
		var cam := get_viewport().get_camera_3d()
		var d: float = maxf(cam.global_position.distance_to(p.global_position), 0.1)
		var g: float = minf(p.unit_size / d, 1.0)
		if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
		db += linear_to_db(maxf(g, 1e-6))
	return db

func _dist(p: Node) -> float:
	return get_viewport().get_camera_3d().global_position.distance_to(p.global_position) if p is AudioStreamPlayer3D else 0.0

func _looped(s: AudioStream) -> bool:
	return s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)

func _loops() -> void:
	for p in _players:
		if not is_instance_valid(p) or not p.playing or p.stream == null or not _looped(p.stream): continue
		if p.bus == &"Music" or p.bus == &"Voice": continue
		var nm: String = H._name(p, p.stream)
		var db := _level(p, nm)
		if db > -60.0: rows.append("LOOP\t%s\t%s\t%.1f\t%.1f\t%.1f" % [_spot, nm, db, _dist(p), p.stream.get_length()])

func _process(dt: float) -> void:
	_scan -= dt
	if _scan <= 0.0:
		_scan = 1.0
		_players = get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer", true, false)
	if H: H.t += dt
	if not _on: return
	_t += dt
	for p in _players:
		if not is_instance_valid(p) or not p.playing or p.stream == null: continue
		var pos: float = p.get_playback_position()
		var id: int = p.get_instance_id()
		var o: Array = _st.get(id, [null, 0.0])
		var fresh: bool = o[0] != p.stream or pos + 0.02 < float(o[1])
		_st[id] = [p.stream, pos]
		if not fresh or _looped(p.stream) or pos > 0.6 or p.bus == &"Music" or p.bus == &"Voice": continue
		var nm: String = H._name(p, p.stream)
		var db := _level(p, nm)
		if db > -60.0: rows.append("SHOT\t%s\t%s\t%.1f\t%.1f\t%.2f" % [_spot, nm, db, _dist(p), _t])

## what is visible on and over each island: mesh node name stems with counts and a sample place
func _inventory(out: String) -> void:
	var L = Game.level
	var cnt := {}
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		if not (g as GeometryInstance3D).is_visible_in_tree(): continue
		var c: Vector3 = g.global_transform * (g as GeometryInstance3D).get_aabb().get_center()
		var isl := "?"; var bd := 6.0
		for n in L.islands:
			var d: float = Snd.director._rect_dist(L.islands[n], Vector2(c.x, c.z)) + maxf(0.0, absf(c.y - float(L.heights.get(n, 0.0))) - 12.0)
			if d < bd: bd = d; isl = n
		var st := ""
		var q: Node = g
		for k in 4:
			if q == null or q == L: break
			var s := String(q.name)
			if not s.begins_with("@") and not s.begins_with("_"): st = s.rstrip("0123456789_") + ("/" + st if st != "" else "")
			q = q.get_parent()
		var key := isl + "\t" + st
		if not cnt.has(key): cnt[key] = [0, c]
		cnt[key][0] += 1
	var fa := FileAccess.open(out, FileAccess.WRITE)
	for k in cnt: fa.store_line("%s\t%d\t%s" % [k, cnt[k][0], str(cnt[k][1].snapped(Vector3(0.1, 0.1, 0.1)))])
	print("[sound495] inventory %d rows" % cnt.size())
