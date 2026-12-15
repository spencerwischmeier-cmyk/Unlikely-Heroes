extends Node
## gate421 logger (dev, `--gate421-log[=<file>]`): every level 1 blocker and opener, from the level's own lists:
## the force-field gates (L.gates), locked rails (L.rails[i].locked), movers waiting for power (L.movers), and the zones
## that open them (open_gates / unlock_rails / power). Per physics tick:
##   EV     zone cleared, gate taken out of L.gates (the open call), gate node gone, rail unlocked, mover powered
##   TRAP   Vesk, a live bot or a citizen inside a gate's colliders (grown 0.35 m) while it stands or sinks
##   SIDE   Vesk on the far side of a gate that is still shut (beyond it, toward the zones it guards)
##   STATE  2 s after the level settles (after a Continue's resume) and at every zone change: what is shut / open, the
##          story zone, and BAD lines for anything that disagrees with the save (a done zone's gate still up, ...)
## `--gate421-cpsaves=<dir>` copies the save file each time a new checkpoint is touched (story-auto: one save per
## checkpoint, for Continue runs). `--gate421-secs=<s>` quits after that long (game time).
var out := ""
var f: FileAccess
var L: Node
var t := 0.0
var secs := 0.0
var cpdir := ""
var stagedir := ""
var ko_at := -1.0
var walk := ""
var every := 0.0
var _cp_last = null
var _cp_n := 0
var _gates_prev := {}
var _rails_prev := []
var _movers_prev := {}
var _zone_prev := ""
var _state_t := 2.0
var _opener := {}          # "gate:id" / "rail:i" / "mover:id" -> zone id
var _cleared := {}         # zone id -> t
var _boxes := {}           # gate id -> [AABB...] (world, from its collision shapes)
var _gate_center := {}
var _nodes := {}
var _gate_normal := {}
var _traps := {}           # "who|gate" -> count (ticks)
var _sides := {}
var rows: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gate421-log"): out = a.get_slice("=", 1) if a.contains("=") else ""
		if a.begins_with("--gate421-secs="): secs = a.substr(15).to_float()
		if a.begins_with("--gate421-cpsaves="): cpdir = a.substr(18); DirAccess.make_dir_recursive_absolute(cpdir)
		if a.begins_with("--gate421-stagesaves="): stagedir = a.substr(21); DirAccess.make_dir_recursive_absolute(stagedir)
		if a.begins_with("--gate421-ko="): ko_at = a.substr(13).to_float()
		if a.begins_with("--gate421-push"): walk = "push"
		if a.begins_with("--gate421-every="): every = a.substr(16).to_float()
	if out != "": DirAccess.make_dir_recursive_absolute(out.get_base_dir()); f = FileAccess.open(out, FileAccess.WRITE)
	L = get_parent()
	Game.zone_cleared.connect(func(id): _cleared[id] = t; _p("EV %.2f zone_cleared %s" % [t, id]))
	if Game.has_signal("player_respawned"): Game.player_respawned.connect(func(p): _p("EV %.2f respawned %s" % [t, str(p)]); _state_t = 1.0)
	if Game.has_signal("player_downed"): Game.player_downed.connect(func(): _p("EV %.2f downed at %s" % [t, Game.player.global_position if Game.player else Vector3.ZERO]))
	tree_exiting.connect(_finish)
	_setup.call_deferred()     # (before a Continue's resume takes done zones' gates out)

func _p(s: String) -> void:
	print("[g421] ", s)
	if f: f.store_line(s)

func _setup() -> void:
	for z in L.zones:
		for g in z.get("open_gates", []): _opener["gate:" + g] = z.id
		for r in z.get("unlock_rails", []): if int(r) >= 0: _opener["rail:%d" % int(r)] = z.id
		for m in z.get("power", []): _opener["mover:" + m] = z.id
	for id in L.gates:
		var n: Node3D = L.gates[id]
		_nodes[id] = n
		_boxes[id] = _shape_boxes(n)
		_gate_center[id] = n.global_position
		# the side the gate guards: toward the first zone after its opener
		var nrm := Vector3.ZERO
		var oi := -1
		for i in L.zones.size(): if L.zones[i].id == _opener.get("gate:" + id, ""): oi = i
		if oi >= 0 and oi + 1 < L.zones.size():
			var r: Rect2 = L.zones[oi + 1].rect
			var c := Vector3(r.get_center().x, 0, r.get_center().y) - n.global_position
			var ab: AABB = _boxes[id][0] if not _boxes[id].is_empty() else AABB()
			nrm = Vector3(0, 0, signf(c.z)) if ab.size.x > ab.size.z else Vector3(signf(c.x), 0, 0)
		_gate_normal[id] = nrm
	_gates_prev = {}
	for id in L.gates: _gates_prev[id] = true
	_rails_prev = []
	for r in L.rails: _rails_prev.append(bool(r.get("locked", false)))
	for m in L.movers: _movers_prev[m.id] = bool(m.get("powered", true))
	_p("SETUP gates %s openers %s" % [str(_gates_prev.keys()), str(_opener)])
	for id in _gate_center: _p("GATE %s at %s guards side %s boxes %d" % [id, (_gate_center[id] as Vector3).snapped(Vector3.ONE * 0.1), _gate_normal[id], (_boxes[id] as Array).size()])
	if walk == "push": _push.call_deferred()

func _shape_boxes(n: Node3D) -> Array:
	var r: Array = []
	for cs in n.find_children("*", "CollisionShape3D", true, false):
		var s := (cs as CollisionShape3D).shape
		if s is BoxShape3D:
			var e: Vector3 = (s as BoxShape3D).size * 0.5
			var xf := (cs as Node3D).global_transform
			var ab := AABB(xf.origin - e, e * 2.0)
			r.append(ab)
	return r

func _physics_process(dt: float) -> void:
	if L == null or not ("gates" in L): return
	if _opener.is_empty(): return
	t += dt
	if secs > 0.0 and t > secs: get_tree().quit(); return
	# gates opened / gone
	for id in _gates_prev.keys():
		if _gates_prev[id] == true and not L.gates.has(id):
			_gates_prev[id] = false
			var oz: String = _opener.get("gate:" + id, "?")
			_p("EV %.2f gate_open %s (opener %s cleared %s, delay %s)" % [t, id, oz, str(_cleared.get(oz, "-")), str(snappedf(t - float(_cleared[oz]), 0.01)) if _cleared.has(oz) else "-"])
	for i in L.rails.size():
		var lk := bool(L.rails[i].get("locked", false))
		if i < _rails_prev.size() and _rails_prev[i] != lk:
			_rails_prev[i] = lk
			var oz: String = _opener.get("rail:%d" % i, "?")
			_p("EV %.2f rail %d %s (opener %s, delay %s)" % [t, i, "locked" if lk else "unlocked", oz, str(snappedf(t - float(_cleared[oz]), 0.01)) if _cleared.has(oz) else "-"])
	for m in L.movers:
		var pw := bool(m.get("powered", true))
		if _movers_prev.get(m.id, pw) != pw:
			_movers_prev[m.id] = pw
			var oz: String = _opener.get("mover:" + m.id, "?")
			_p("EV %.2f mover %s %s (opener %s, delay %s)" % [t, m.id, "powered" if pw else "off", oz, str(snappedf(t - float(_cleared[oz]), 0.01)) if _cleared.has(oz) else "-"])
	_traps_tick()
	if ko_at >= 0.0 and t >= ko_at:
		ko_at = -1.0; _p("EV %.2f drive knockout in zone %s" % [t, _zone_prev]); Game.player_downed.emit()
	var st: Node = Game.story if "story" in Game else null
	var zid: String = st.current_id() if st and st.has_method("current_id") else ""
	if zid != _zone_prev:
		_zone_prev = zid; _state_t = 0.5
		if stagedir != "" and zid != "": _stage_save(zid)
	_state_t -= dt
	if _state_t <= 0.0 and _state_t > -dt * 1.5: _state()
	if every > 0.0 and fmod(t, every) < dt: _state()
	_cp_tick()

func _who() -> Array:
	var r: Array = []
	if Game.player: r.append(["vesk", Game.player.global_position + Vector3(0, 0.9, 0)])
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and b.is_inside_tree() and b.get("dead") != true: r.append(["bot:" + str(b.name), (b as Node3D).global_position + Vector3(0, 0.6, 0)])
	var m := get_tree().root.get_node_or_null("Main")
	var crowd: Node = m.find_child("Crowd", true, false) if m else null
	if crowd and crowd.get("people") is Array:
		var i := 0
		for p in crowd.people:
			if p is Dictionary and p.has("pos"): r.append(["citizen:%d" % i, (p.pos as Vector3) + Vector3(0, 0.9, 0)])
			i += 1
	return r

func _traps_tick() -> void:
	var who := _who()
	for id in _boxes:
		var n = L.gates.get(id)
		var gone: bool = n == null
		if gone:
			# a sinking gate is out of L.gates but its node lives until the tween ends: follow it by its first box
			continue
		var boxes: Array = _shape_boxes(n)
		for w in who:
			var p: Vector3 = w[1]
			for ab in boxes:
				if (ab as AABB).grow(0.35).has_point(p):
					var k: String = "%s|%s" % [String(w[0]).get_slice(":", 0), id]
					_traps[k] = int(_traps.get(k, 0)) + 1
					if _traps[k] == 1 or _traps[k] % 600 == 0: _p("TRAP %.2f %s in gate %s at %s" % [t, w[0], id, p.snapped(Vector3.ONE * 0.1)])
					break
		# far side of a shut gate (Vesk only): beyond the doorway, toward the zones it guards, within 25 m of it
		var nrm: Vector3 = _gate_normal.get(id, Vector3.ZERO)
		if nrm != Vector3.ZERO and Game.player:
			var d: Vector3 = Game.player.global_position - (_gate_center[id] as Vector3)
			if d.dot(nrm) > 1.0 and Vector2(d.x, d.z).length() < 25.0 and absf(d.y) < 4.0:
				var k2: String = "side|" + id
				_sides[k2] = int(_sides.get(k2, 0)) + 1
				if _sides[k2] == 1: _p("SIDE %.2f vesk beyond shut gate %s at %s" % [t, id, Game.player.global_position.snapped(Vector3.ONE * 0.1)])

func _state() -> void:
	var st: Node = Game.story if "story" in Game else null
	var zid: String = st.current_id() if st and st.has_method("current_id") else ""
	var shut: Array = L.gates.keys()
	var locked: Array = []
	for i in L.rails.size(): if bool(L.rails[i].get("locked", false)): locked.append(i)
	var off: Array = []
	for m in L.movers: if not bool(m.get("powered", true)): off.append(m.id)
	var bad: Array = []
	for k in _opener:
		var oz: String = _opener[k]
		var done := Game.is_complete(oz)
		var kind: String = k.get_slice(":", 0); var id: String = k.get_slice(":", 1)
		var is_shut := (kind == "gate" and shut.has(id)) or (kind == "rail" and locked.has(int(id))) or (kind == "mover" and off.has(id))
		if done and is_shut: bad.append("%s still shut, %s done" % [k, oz])
		if not done and not is_shut and kind != "mover": bad.append("%s open, %s not done" % [k, oz])
	var doors := ""
	var yl: Node = L.find_child("YardLife", true, false)
	if yl and yl.get("doors") is Array:
		for d in yl.doors: doors += " door %s %.2f" % [d.id, float(d.open)]
	var sink := ""
	for id in _gate_center:
		var n = _nodes.get(id)
		if n != null and is_instance_valid(n) and not L.gates.has(id): sink += " %s sinking y %.2f vis %s" % [id, (n as Node3D).position.y, (n as Node3D).visible]
	var menu: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	_p("STATE %.2f zone %s at %s shut %s locked_rails %s unpowered %s%s%s title %s%s" % [t, zid, Game.player.global_position.snapped(Vector3.ONE * 0.1) if Game.player else "-", shut, locked, off, doors, sink,
		str(menu.title_root.visible and menu.title_root.modulate.a > 0.01) if menu and menu.get("title_root") else "-",
		"" if bad.is_empty() else " BAD " + str(bad)])

func _cp_tick() -> void:
	if cpdir == "": return
	var cp = Game.data.get("checkpoint_pos")
	if str(cp) == str(_cp_last): return
	_cp_last = cp
	if cp == null: return
	_cp_n += 1
	var n := _cp_n
	await get_tree().create_timer(0.5, false).timeout     # (the save is written as the checkpoint is touched)
	Game.save()
	var dst := "%s/cp%02d.json" % [cpdir, n]
	DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH), dst)
	_p("CPSAVE %.2f %s at %s zone %s" % [t, dst, str(cp), _zone_prev])

func _finish() -> void:
	_p("SUMMARY traps %s sides %s" % [str(_traps), str(_sides)])
	if f: f.flush()

## a save as the story stands at this zone change, with the checkpoint nearest Vesk (where a player who just cleared the
## last zone would be standing): <stagedir>/NN_<zone>.json, for Continue runs
var _stage_n := 0
func _stage_save(zid: String) -> void:
	_stage_n += 1
	var n := _stage_n
	await get_tree().create_timer(0.6, false).timeout
	if Game.player == null: return
	var best = null; var bd := INF
	for c in L.checkpoints:
		var d: float = Vector2(c.pos.x - Game.player.global_position.x, c.pos.z - Game.player.global_position.z).length() + absf(c.pos.y - Game.player.global_position.y) * 2.0
		if d < bd: bd = d; best = c.pos
	if best == null: return
	Game.data.checkpoint_pos = [best.x, best.y, best.z]
	Game.save()
	var dst := "%s/%02d_%s.json" % [stagedir, n, zid]
	DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH), dst)
	_p("STAGESAVE %.2f %s checkpoint %s" % [t, dst, str(best)])

## `--gate421-push` (with --no-title --no-bots --no-cutscenes): for each shut gate, Vesk runs into it from the near
## side for 2.5 s (must stay on the near side, never inside), then the gate opens with him pressed against it (he
## must walk through within 3 s, not pinned, lifted or dropped), then he walks back over the spot. PUSH lines.
func _push() -> void:
	var pl: CharacterBody3D = Game.player
	for id in _gate_center.keys():
		var nrm: Vector3 = _gate_normal[id]
		if nrm == Vector3.ZERO or not L.gates.has(id): continue
		var c: Vector3 = _gate_center[id]
		var y := c.y + 0.1
		pl.global_position = Vector3(c.x, y, c.z) - nrm * 2.5
		pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		Game.cam.yaw = atan2(nrm.x, nrm.z); pl.set("face_yaw", Game.cam.yaw)
		for i in 30: await get_tree().physics_frame
		Input.action_press("move_forward")
		var inside := 0
		for i in 300:
			await get_tree().physics_frame
			Game.cam.yaw = atan2(nrm.x, nrm.z)
			for ab in _shape_boxes(L.gates[id]): if (ab as AABB).grow(0.2).has_point(pl.global_position + Vector3(0, 0.9, 0)): inside += 1
		var d1: float = (pl.global_position - c).dot(nrm)
		var y1 := pl.global_position.y
		_p("PUSH %s shut: ended %.2f m from the field (want < 0), inside %d ticks, y %.2f" % [id, d1, inside, y1])
		var t0 := t
		L.open_gate(id)
		var through := -1.0
		var ymin := 99.0; var ymax := -99.0
		for i in 360:
			await get_tree().physics_frame
			Game.cam.yaw = atan2(nrm.x, nrm.z)
			ymin = minf(ymin, pl.global_position.y); ymax = maxf(ymax, pl.global_position.y)
			if through < 0.0 and (pl.global_position - c).dot(nrm) > 1.0: through = t - t0
		Input.action_release("move_forward")
		_p("PUSH %s open: through after %s s, y %.2f..%.2f (floor %.2f)" % [id, str(snappedf(through, 0.01)) if through >= 0.0 else "NEVER", ymin, ymax, y])
	_p("PUSH done")
	get_tree().quit()
