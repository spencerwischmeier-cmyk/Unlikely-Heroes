extends Node
## teach415 logger (`--teach415-log=<tsv>`): for a first-time player, when each level 1 verb and enemy is first
## needed, first used, and first shown (toast, voice line or subtitle, objective, banner, float text, a hint sign in
## view), and whether Vesk failed around it (hurt, fall, knockout). Clock: the teaching director's (Teach.inst.t), so
## the lines line up with `--teach-log`. One TSV row per event: t, zone, type, key, detail. tools/teach415_sum.py
## turns it into the first-need / first-shown / gap / first-try-fail table.
## Types: SHOW (any teaching-looking text; the summariser matches verbs by keyword), VOICE (id + text), SPAWN / SEEN /
## CLOSE (per enemy kind: spawned, on screen within 30 m, within 6 m), USE (per verb: the first time Vesk does it),
## NEED (per verb: the moment the game first asks for it), HURT (hull hit, with the nearest bot's kind), FALL, DOWN,
## ZONE (enter / clear), EVENT (combat_event kinds).
## `--teach415-quit=<s>` quits that many seconds after the run's last zone clear (zone tests) or after a boss down.

var path := ""
var f: FileAccess
var t0 := -1.0
var quit_after := -1.0
var secs := -1.0             # --teach415-secs: quit this long after the start (first-need windows only)
var _quit_t := -1.0
var used := {}
var seen := {}
var _scan := 0.0
var _signs: Array = []        # [Label3D, text]
var _signs_seen := {}
var _sub_prev := ""
var _ban_prev := ""
var _hook_prev = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--teach415-log="): path = a.substr(15)
		elif a.begins_with("--teach415-quit="): quit_after = float(a.substr(16))
		elif a.begins_with("--teach415-secs="): secs = float(a.substr(16))
	if path == "": path = "user://teach415.tsv"
	f = FileAccess.open(path, FileAccess.WRITE)
	_setup.call_deferred()

func now() -> float:
	var T = preload("res://scripts/systems/teach.gd")
	return float(T.inst.t) if T.inst else 0.0

func zone() -> String:
	return preload("res://scripts/systems/teach.gd").zone_id()

func ev(type: String, key: String, detail := "") -> void:
	if f == null: return
	f.store_line("%.2f\t%s\t%s\t%s\t%s" % [now(), zone(), type, key, detail.replace("\t", " ").replace("\n", " ")])
	f.flush()

func _setup() -> void:
	while Game.hud == null or Game.player == null:
		await get_tree().process_frame
	Snd.line_started.connect(func(id, sp, text): ev("VOICE", str(id), "%s: %s" % [sp, text]))
	Game.objective_set.connect(func(id, text): ev("SHOW", "objective", "%s | %s" % [id, text]))
	Game.zone_entered.connect(func(id): ev("ZONE", "enter", str(id)))
	Game.zone_cleared.connect(func(id): ev("ZONE", "clear", str(id)); _arm())
	Game.player_hurt.connect(func(h): ev("HURT", _nearest_kind(), "hull %d" % h))
	Game.player_fell.connect(func(): ev("FALL", "fall", _pos()))
	Game.player_downed.connect(func(): ev("DOWN", "down", _nearest_kind()))
	Game.combat_event.connect(func(k, _at): ev("EVENT", str(k), ""))
	Game.boss_started.connect(func(n): ev("NEED", "boss", str(n)))
	Game.boss_defeated.connect(func(n): ev("ZONE", "boss_down", str(n)); _arm())
	Game.cutscene_started.connect(func(id): ev("ZONE", "cutscene", str(id)))
	var hud = Game.hud
	if "toast_box" in hud: (hud.toast_box as Node).child_entered_tree.connect(_on_toast)
	get_tree().node_added.connect(_on_node)
	for n in get_tree().root.find_children("*", "Label3D", true, false):
		if n.has_meta("hint"): _signs.append(n)
	ev("ZONE", "start", "signs %d" % _signs.size())

func _arm() -> void:
	if quit_after >= 0.0: _quit_t = quit_after

func _pos() -> String:
	var p: Vector3 = Game.player.global_position
	return "%.1f,%.1f,%.1f" % [p.x, p.y, p.z]

func _on_toast(card: Node) -> void:
	var d: Dictionary = card.get_meta("d", {})
	ev("SHOW", "toast", "%s | %s" % [d.get("title", ""), d.get("sub", "")])

func _on_node(n: Node) -> void:
	if n is Label3D:
		if n.has_meta("hint"): _signs.append(n); return
		_float.call_deferred(n)
	elif n is Node3D and n.has_method("kind"): _spawned.call_deferred(n)

## every bot as it joins (story-auto kills them within half a second, so a scan misses some)
func _spawned(b) -> void:
	if not is_instance_valid(b) or not b.is_in_group("bots") or b.get("dead") == true: return
	var k: String = _kind(b)
	if seen.has("SPAWN:" + k): return
	seen["SPAWN:" + k] = true
	ev("SPAWN", k, "%.0f m" % (b as Node3D).global_position.distance_to(Game.player.global_position))

func _float(n) -> void:
	if is_instance_valid(n) and (n as Label3D).billboard != 0:
		var s: String = (n as Label3D).text
		if s.length() > 6 and s == s.to_upper() and s.contains(" "): ev("SHOW", "float", s)

func _kind(b) -> String:
	return "plated" if b.get("plated") == true else str(b.kind())

func _nearest_kind() -> String:
	var best := ""
	var bd := 1e9
	var p: Vector3 = Game.player.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not b.has_method("kind"): continue
		var d: float = (b as Node3D).global_position.distance_to(p)
		if d < bd: bd = d; best = "%s@%.0f" % [_kind(b), d]
	return best

func _use(key: String, detail := "") -> void:
	if used.has(key): return
	used[key] = true
	ev("USE", key, detail)

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or f == null: return
	if secs > 0.0 and now() > secs and _quit_t < 0.0: _quit_t = 0.01
	if _quit_t > 0.0:
		_quit_t -= dt
		if _quit_t <= 0.0: ev("ZONE", "quit", ""); f.flush(); get_tree().quit(0); return
	# verbs Vesk did
	if float(pl.get("dash_t")) > 0.0: _use("dash")
	if float(pl.get("melee_t")) > 0.0: _use("wrench")
	if pl.get("riding") == true: _use("rail")
	if pl.get("swing_hook") != null and _hook_prev == null: _use("swing")
	_hook_prev = pl.get("swing_hook")
	if float(pl.get("ledge_t")) > 0.0: _use("ledge")
	# HUD text the toast hook misses
	var hud = Game.hud
	if hud:
		if str(hud.sub_text) != _sub_prev and float(hud.sub_t) > 0.0:
			_sub_prev = str(hud.sub_text); ev("SHOW", "sub", "%s: %s" % [hud.sub_who, hud.sub_text])
		if float(hud.sub_t) <= 0.0: _sub_prev = ""
		if str(hud.banner_title) != _ban_prev and float(hud.banner_t) > 0.0:
			_ban_prev = str(hud.banner_title); ev("SHOW", "banner", "%s | %s" % [hud.banner_title, hud.banner_sub])
		if float(hud.banner_t) <= 0.0: _ban_prev = ""
	_scan -= dt
	if _scan > 0.0: return
	_scan = 0.2
	var cam := get_viewport().get_camera_3d()
	var p: Vector3 = pl.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not b.has_method("kind"): continue
		var k: String = _kind(b)
		var bp: Vector3 = (b as Node3D).global_position
		var d := bp.distance_to(p)
		if not seen.has("SPAWN:" + k): seen["SPAWN:" + k] = true; ev("SPAWN", k, "%.0f m" % d)
		if not seen.has("SEEN:" + k) and d < 30.0 and cam and cam.is_position_in_frustum(bp):
			seen["SEEN:" + k] = true; ev("SEEN", k, "%.0f m" % d)
		if not seen.has("CLOSE:" + k) and d < 6.0: seen["CLOSE:" + k] = true; ev("CLOSE", k, "%.1f m" % d)
		if k.begins_with("crew") and not seen.has("NEED:glint") and b.get("glint") and d < 26.0:
			var g = b.get("glint")
			if g is Node3D and (g as Node3D).visible: seen["NEED:glint"] = true; ev("NEED", "glint", "%.0f m" % d)
		if b.get("state") == "fuse" and not seen.has("NEED:fuse") and d < 8.0: seen["NEED:fuse"] = true; ev("NEED", "fuse", "%.1f m" % d)
	# hint signs in view within 16 m (a sign Vesk could read)
	if cam:
		for l in _signs:
			if not is_instance_valid(l) or _signs_seen.has(l.get_instance_id()): continue
			var lp: Vector3 = (l as Node3D).global_position
			if lp.distance_to(p) < 16.0 and cam.is_position_in_frustum(lp):
				_signs_seen[l.get_instance_id()] = true
				var tx: String = (l as Label3D).text
				if not _signs_seen.has(tx): _signs_seen[tx] = true; ev("SHOW", "sign", tx)

func _exit_tree() -> void:
	if f: ev("ZONE", "end", ""); f.flush()
