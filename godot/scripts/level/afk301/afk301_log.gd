extends Node
## afk301 idle logger (`--afk301-log[=tag]`, `--afk301-secs=N`, default 600): the player puts the controller down. No input at all
## from 3 s in; Vesk stays where the start put him (`--at=<spot>`, with `--story-from=<zone>` for the story point). Optional
## `--afk301-unfocus` sends the window focus-out at 3 s (focus213 pauses when Esc could). Rows `[afk301]` per event, a per-minute
## line `[afk301-min]`, and `[afk301-sum]` at 1, 3 and 10 minutes:
##   line    a cast line started (Snd.line_started): repeats = the same line set again within the run
##   toast / banner / prompt  HUD cards, the big banner, the interaction prompt
##   music   Snd.music_name changes; the music players playing (a cue stuck on = the same file playing over 6 min unbroken)
##   stare   citizens within 5 m of Vesk and facing him (dot > 0.7): count now, longest continuous stare by one person
##   hurt / fall, save (the save file's write time), nodes (node count, orphans), cam (yaw / pitch / boom drift), vesk (moved m)
var tag := "run"
var secs := 600.0
var t := 0.0
var lines: Array = []       # [t, id]
var ev: Array = []          # [t, kind, key]
var _toasts := {}
var _banner := ""
var _prompt := ""
var _music := ""
var _stare := {}            # person id -> start t
var stare_max := 0.0
var stare_who := ""
var _who := OS.get_cmdline_user_args().has("--afk301-who")
var stare_now := 0
var hurts := 0
var _save_mt := 0
var saves := 0
var n0 := 0
var cam0 := Vector3.ZERO
var p0 := Vector3.ZERO
var _min := 0
var _mp_since := {}         # music player id -> [file, t0]
var stuck := ""
var _crowd: Node = null
var paused_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 260
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--afk301-log="): tag = a.substr(13)
		if a.begins_with("--afk301-secs="): secs = float(a.substr(14))
	Snd.line_started.connect(func(id, _s, _x): lines.append([t, id]); _ev("line", id))
	Game.player_hurt.connect(func(_h): hurts += 1; _ev("hurt", str(_h)))
	Game.player_fell.connect(func(): _ev("fall", ""))
	_start.call_deferred()

func _start() -> void:
	await get_tree().create_timer(2.0).timeout
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--afk301-pad="):     # stand 2.5 m from a side job's start pad (not on it)
			var sj: Node = Game.main.get_node_or_null("SideJobs") if Game.main else null
			if sj and sj.get("pads") != null and (sj.pads as Dictionary).has(a.substr(13)) and Game.player:
				var pp: Vector3 = sj.pads[a.substr(13)].pos
				Game.player.global_position = pp + Vector3(2.5, 0.3, 0); Game.player.velocity = Vector3.ZERO
				print("[afk301] %s near pad %s at %s" % [tag, a.substr(13), pp])
	await get_tree().create_timer(1.0).timeout
	for a in InputMap.get_actions(): if Input.is_action_pressed(a): Input.action_release(a)
	if Game.cam: cam0 = Vector3(Game.cam.yaw, Game.cam.pitch, Game.cam.arm.spring_length)
	if Game.player: p0 = Game.player.global_position
	_save_mt = FileAccess.get_modified_time(Game.SAVE_PATH) if FileAccess.file_exists(Game.SAVE_PATH) else 0
	if OS.get_cmdline_user_args().has("--afk301-unfocus"):
		get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)

func _ev(kind: String, key: String) -> void:
	ev.append([t, kind, key])
	print("[afk301] %s t=%.1f %s %s" % [tag, t, kind, key])

func _process(dt: float) -> void:
	dt = get_process_delta_time()
	t += dt
	if get_tree().paused: paused_t += dt
	if n0 == 0 and t >= 30.0: n0 = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)     # (the level's slow builders are done by then)
	var h = Game.hud
	if h and is_instance_valid(h):
		var box = h.get("toast_box")
		if box != null:
			for c in box.get_children():
				if _toasts.has(c.get_instance_id()): continue
				_toasts[c.get_instance_id()] = true
				_ev("toast", str((c.get_meta("d", {}) as Dictionary).get("title", "")))
		var b := str(h.get("banner_title"))
		if b != _banner:
			_banner = b
			if b != "" and float(h.get("banner_t")) > 0.0: _ev("banner", b)
		var pr := str(h.get("ext_prompt"))
		if pr != _prompt:
			_prompt = pr
			if pr != "": _ev("prompt", pr)
	if Snd.music_name != _music: _music = Snd.music_name; _ev("music", _music)
	for p in Snd.music_players:
		var k: int = p.get_instance_id()
		var f: String = String(p.stream.resource_path).get_file() if p.playing and p.stream else ""
		if not _mp_since.has(k) or _mp_since[k][0] != f: _mp_since[k] = [f, t]
		elif f != "" and t - float(_mp_since[k][1]) > 360.0 and stuck == "": stuck = f; _ev("music_stuck", f)
	# saves
	if FileAccess.file_exists(Game.SAVE_PATH):
		var mt := FileAccess.get_modified_time(Game.SAVE_PATH)
		if mt != _save_mt and t > 4.0: _save_mt = mt; saves += 1; _ev("save", "")
	# stares (every frame is fine: a few dozen people near)
	if _crowd == null or not is_instance_valid(_crowd):
		if Game.level and int(t * 2) % 4 == 0: _crowd = Game.level.find_child("Crowd", true, false)
	var pl: Node3D = Game.player
	if pl and int(t * 4) != int((t - dt) * 4):     # 4 times a second
		var pp := pl.global_position
		var seen := {}
		var cands: Array = []
		if _crowd and _crowd.get("people") != null:
			for pe in _crowd.people:
				if pe is Dictionary and pe.get("active", true) and pe.has("pos"): cands.append([(pe.node.get_instance_id() if is_instance_valid(pe.get("node")) else hash(pe.pos)), pe.pos, float(pe.get("yaw", 0.0)), "crowd %s %s %s" % [pe.get("species", "?"), pe.get("role", "?"), pe.get("state", "?")], pe])
		for n in get_tree().get_nodes_in_group("ambient_citizens"):
			if n is Node3D and (n as Node3D).is_visible_in_tree(): cands.append([n.get_instance_id(), (n as Node3D).global_position, (n as Node3D).global_rotation.y, "ambient %s" % n.name, n])
		for c in cands:
			var q: Vector3 = c[1]
			if q.distance_to(pp) > 5.0 or absf(q.y - pp.y) > 2.5: continue
			var fwd := Vector2(sin(float(c[2])), cos(float(c[2])))
			var to := Vector2(pp.x - q.x, pp.z - q.z)
			if to.length() < 0.1 or fwd.dot(to.normalized()) < 0.7: continue
			var id: int = c[0]
			seen[id] = true
			if not _stare.has(id): _stare[id] = t
			if t - float(_stare[id]) > stare_max: stare_who = "%s at %s" % [c[3], q.snapped(Vector3.ONE * 0.1)]
			stare_max = maxf(stare_max, t - float(_stare[id]))
			if _who and t - float(_stare[id]) > 60.0 and int(t) % 30 == 0 and int(t - dt) % 30 != 0:
				var o = c[4]
				print("[afk301-who] t=%.0f %.0f s: %s %s" % [t, t - float(_stare[id]), c[3], ({"state": o.get("state"), "t": o.get("t"), "react": o.get("react"), "anim": o.get("anim"), "lib": o.get("lib"), "near": o.get("near"), "speed": o.get("speed"), "pos": o.get("pos"), "pi": o.get("pi"), "path": (o.get("path") as Array).size() if o.get("path") is Array else -1} if o is Dictionary else {"name": o.name, "meta": o.get_meta("c77", {}) if o.has_meta("c77") else {}, "script": o.get_script().resource_path if o.get_script() else ""})])
		for id in _stare.keys(): if not seen.has(id): _stare.erase(id)
		stare_now = seen.size()
	if int(t / 60.0) > _min:
		_min = int(t / 60.0)
		_minute()
		if _min in [1, 3, 10]: summary(_min)
	if t >= secs + 3.0:
		secs = 1e9
		summary(-1)
		get_tree().quit()

func _count(kind: String, a: float, b: float) -> int:
	return ev.filter(func(e): return e[1] == kind and e[0] >= a and e[0] < b).size()

func _minute() -> void:
	var a := (_min - 1) * 60.0; var b := _min * 60.0
	var nodes: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orph: int = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var cd := Vector3.ZERO
	if Game.cam: cd = Vector3(Game.cam.yaw, Game.cam.pitch, Game.cam.arm.spring_length) - cam0
	var mv: float = Game.player.global_position.distance_to(p0) if Game.player else 0.0
	print("[afk301-min] %s min %d: lines %d toasts %d prompts %d banners %d music %d hurts %d saves %d | stare now %d longest %.0f s | nodes %+d orphans %d | cam drift yaw %.2f pitch %.2f boom %.2f | vesk moved %.1f m | paused %.0f s" % [
		tag, _min, _count("line", a, b), _count("toast", a, b), _count("prompt", a, b), _count("banner", a, b), _count("music", a, b),
		_count("hurt", a, b), _count("save", a, b), stare_now, stare_max, nodes - n0, orph, cd.x, cd.y, cd.z, mv, paused_t])

func summary(m: int) -> void:
	var b := t if m < 0 else m * 60.0
	var sets := {}
	for l in lines:
		if l[0] > b: continue
		var s: String = String(l[1]).rstrip("0123456789").trim_suffix("_")
		sets[s] = int(sets.get(s, 0)) + 1
	var rep := []
	for s in sets: if sets[s] > 1: rep.append("%s x%d" % [s, sets[s]])
	var nl := lines.filter(func(l): return l[0] <= b).size()
	print("[afk301-sum] %s at %s: lines %d (%.1f/min) repeats [%s] | toasts %d prompts %d banners %d | music changes %d stuck %s | hurts %d saves %d | stare longest %.0f s (%s) | nodes %+d | paused %.0f s" % [
		tag, ("%d min" % m) if m > 0 else "end", nl, nl / maxf(b / 60.0, 0.01), ", ".join(rep), _count("toast", 0, b), _count("prompt", 0, b), _count("banner", 0, b),
		_count("music", 0, b), stuck if stuck != "" else "-", _count("hurt", 0, b), _count("save", 0, b), stare_max, stare_who, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - n0, paused_t])
