extends Node
## emit347: world sounds come from where they should (level 1). `--no-emit347` turns it off; `--emit347-log` prints each
## change. Found with emit347_audit.gd (every playing 3D world sound checked at every story zone; report:
## /mnt/project-files/manager/emit347/report.md). Existing sounds and nodes only: positions and start offsets.
## FLYBY  Two "something flies over" loops crossed the sky with nothing there: the director's airship drone (a 26 s
##        pass 45-70 m beside Vesk, 22-38 m up) and the ambient emitters' air-traffic whoosh (90-140 m up). Each
##        pass now rides a real craft of the panic traffic (a launching shuttle/airship/freighter, or a sky car on its
##        lane) that is in the air within reach of the sound, nearest first; with none, the pass is not played.
## TAKEOFF The far ship takeoff roar stayed on the launch pad while the ship climbed away: it now rides the ship
##        (and so does the seams340 tail of one that was handed over).
## PHASE  Copies of one loop started together played in step (junk_life's autoplay loops: the same file 35 m apart
##        combed into one hollow sound). A copy found in step with another is moved to a random point of its loop,
##        only while nobody can hear it (out of its range or faded right down), so the jump is never heard.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-emit347")
var log_on := OS.get_cmdline_user_args().has("--emit347-log")
var L: Node
var traffic: Node
var _ride := {}            # player instance id -> {kind: "ship"|"car", ref}
var _scan_t := 1.0
var _phased := {}          # player instance id -> true (checked)
var stats := { rides = 0, skipped = 0, takeoffs = 0, dephased = 0 }

var _loops: Array = []        # 3D players seen (node_added), for the in-step check
var _aes: Array = []
var _aes_t := 0.0

func _ready() -> void:
	L = get_parent()
	process_priority = 10000          # after the director, the ambient emitters and the traffic have moved their sounds
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(n: Node):
		if n is AudioStreamPlayer3D: _loops.append(n)
		elif S427.ON and _ae_found and (n.name == "AmbientEmitters" or (n.get_script() != null and String(n.get_script().resource_path).ends_with("ambient_emitters.gd"))): _ae_ids.append(n.get_instance_id()))
	_loops = get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)

func _note(s: String) -> void:
	if log_on: print("[emit347] ", s)

var _age := 0.0
func _process(dt: float) -> void:
	_age += dt
	if get_tree().paused: return
	if traffic == null or not is_instance_valid(traffic):
		traffic = preload("res://scripts/level/o1051/o1051.gd").named(L, "Traffic") if L and is_instance_valid(L) else null
	_flybys()
	_takeoffs()
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 2.0 if _age > 4.0 else 0.1   # (often while the level's autoplay loops are just starting)
		_dephase()

func _ear() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam: return cam.global_position
	return Game.player.global_position if Game.player else Vector3.ZERO

## flying craft now: [kind, ref, position]
func _craft() -> Array:
	var res: Array = []
	if traffic == null or not is_instance_valid(traffic): return res
	for s in traffic.get("ships") if traffic.get("ships") != null else []:
		if float(s.u) < 1.0 and is_instance_valid(s.node) and (s.node as Node3D).visible: res.append(["ship", s, (s.node as Node3D).global_position])
	for c in traffic.get("cars") if traffic.get("cars") != null else []:
		if String(c.mode) == "lane" or String(c.mode) == "haywire": res.append(["car", c, c.pos])
	return res

func _pos(r: Dictionary) -> Vector3:
	if r.kind == "ship": return (r.ref.node as Node3D).global_position if is_instance_valid(r.ref.node) else Vector3.INF
	return r.ref.pos

func _flybys() -> void:
	var ps: Array = []
	var dir: Node = Game.main.get_node_or_null("AudioDirector") if Game.main else null
	if dir and dir.get("flyby") != null and is_instance_valid(dir.flyby): ps.append(dir.flyby)
	_aes_t -= get_process_delta_time()
	if _aes_t <= 0.0:
		_aes_t = 5.0; _aes = _find_aes()
	for ae in _aes:
		if not is_instance_valid(ae): continue
		if ae.get("flyby_player") != null and is_instance_valid(ae.flyby_player): ps.append(ae.flyby_player)
	for p in ps:
		var id: int = p.get_instance_id()
		if not p.playing:
			_ride.erase(id); continue
		if not _ride.has(id):
			var ear := _ear()
			var reach: float = (p.max_distance if p.max_distance > 0.0 else 300.0) * 0.8
			var best = null; var bd := reach
			for c in _craft():
				# a pass should be a pass: prefer craft that are going to stay in the sky a while (ships not about to leave)
				var d: float = (c[2] as Vector3).distance_to(ear)
				if c[0] == "ship" and float(c[1].u) > 0.85: continue
				if d < bd: bd = d; best = c
			if best == null:
				p.stop(); stats.skipped += 1; _note("%s: no craft in the air within %.0f m, pass not played" % [p.name, reach]); continue
			_ride[id] = { kind = best[0], ref = best[1] }
			stats.rides += 1
			_note("%s rides a %s %.0f m away" % [p.name, best[0], bd])
		var at := _pos(_ride[id])
		if at == Vector3.INF:
			p.stop(); _ride.erase(id); continue
		p.global_position = at

func _takeoffs() -> void:
	if traffic == null or not is_instance_valid(traffic): return
	for p in traffic.get_children():
		if not (p is AudioStreamPlayer3D) or not p.playing or p.stream == null: continue
		var id: int = p.get_instance_id()
		var nm: String = p.stream.resource_path.get_file()
		# (a seams340 tail carries a copy of the stream with no path: the takeoff is the 7 s one)
		var take: bool = nm.begins_with("panic_ship_takeoff") or (nm == "" and p.has_meta("s340_tail") and absf(p.stream.get_length() - 7.0) < 0.1)
		if not take:
			if _ride.has(id) and _ride[id].get("take", false): _ride.erase(id)
			continue
		var r = _ride.get(id)
		if r == null or r.get("stream") != p.stream:
			# the ship that launched from where the roar was put (or, for a tail, the nearest ship in the air)
			var best = null; var bd := 80.0
			for s in traffic.ships:
				if float(s.u) >= 1.0 or not is_instance_valid(s.node): continue
				var d: float = minf((s.p0 as Vector3).distance_to(p.global_position), (s.node as Node3D).global_position.distance_to(p.global_position))
				if d < bd: bd = d; best = s
			if best == null: continue
			_ride[id] = { kind = "ship", ref = best, take = true, stream = p.stream }
			stats.takeoffs += 1
			_note("takeoff roar rides its %s" % best.kind)
		p.global_position = (_ride[id].ref.node as Node3D).global_position

## spike427: the whole-tree search for AmbientEmitters runs once; after that the nodes added since (node_added: by name,
## or by script, as ambient_emitters.gd names itself in _ready) are kept by instance id and filtered by name here
const S427 := preload("res://scripts/level/spike427/spike427.gd")
var _ae_found := false
var _ae_ids: Array = []
func _find_aes() -> Array:
	if not S427.ON or not _ae_found:
		var f := get_tree().root.find_children("AmbientEmitters", "", true, false)
		if S427.ON:
			_ae_found = true
			for n in f: _ae_ids.append(n.get_instance_id())
		return f
	var out: Array = []
	var keep: Array = []
	for id in _ae_ids:
		var n = instance_from_id(id)
		if n == null or not is_instance_valid(n): continue
		if keep.has(id): continue
		keep.append(id)
		if (n as Node).is_inside_tree() and String((n as Node).name) == "AmbientEmitters": out.append(n)
	_ae_ids = keep
	if S427.CHECK:
		var f := get_tree().root.find_children("AmbientEmitters", "", true, false)
		S427.check("emit347 aes", f.size() == out.size() and f.all(func(x): return out.has(x)), "%d vs %d" % [out.size(), f.size()])
	return out

## copies of one loop in step: move all but one to a random point of the loop, while unheard
func _dephase() -> void:
	if L == null or not is_instance_valid(L): return
	var ear := _ear()
	var groups := {}
	_loops = _loops.filter(func(n): return is_instance_valid(n))
	for p in _loops:
		if not p.is_inside_tree() or not p.playing or p.stream == null or Snd.pool3.has(p): continue
		var s: AudioStream = p.stream
		var looping: bool = s.get("loop") == true or (s.get("loop_mode") != null and int(s.get("loop_mode")) != 0)
		if not looping: continue
		var key = s.resource_path if s.resource_path != "" else s.get_instance_id()
		var q = s.get("packet_sequence")
		if q != null: key = q.get_instance_id()
		elif s is AudioStreamMP3 and s.resource_path == "": key = "mp3:" + str(snappedf(s.get_length(), 0.001))   # (a duplicated mp3 loop)
		if not groups.has(key): groups[key] = []
		groups[key].append(p)
	for key in groups:
		var g: Array = groups[key]
		if g.size() < 2: continue
		for i in g.size():
			var a: AudioStreamPlayer3D = g[i]
			if _phased.has(a.get_instance_id()): continue
			var ln: float = a.stream.get_length()
			if ln <= 1.0: continue
			var clash := false
			for j in g.size():
				if j == i: continue
				var b: AudioStreamPlayer3D = g[j]
				var off := absf(fposmod(a.get_playback_position() - b.get_playback_position() + ln * 0.5, ln) - ln * 0.5)
				if off < 0.08 and absf(a.pitch_scale - b.pitch_scale) < 0.01 and j < i: clash = true; break
			if not clash:
				_phased[a.get_instance_id()] = true; continue
			# unheard, or only just started (a loop's first instant is a hard start anyway: a new start point is not heard)
			var unheard: bool = (a.max_distance > 0.0 and a.global_position.distance_to(ear) > a.max_distance + 2.0) or a.volume_db < -50.0 \
					or a.get_playback_position() < 0.25
			if not unheard: continue   # (try again on the next scan)
			a.seek(randf_range(0.5, ln - 0.5))
			_phased[a.get_instance_id()] = true
			stats.dephased += 1
			_note("%s moved off its twin's step" % str(a.get_path()).right(50))

func _exit_tree() -> void:
	if log_on: print("[emit347] flyby passes on craft %d, passes with no craft skipped %d, takeoff roars on their ship %d, loops moved off step %d" % [stats.rides, stats.skipped, stats.takeoffs, stats.dephased])
