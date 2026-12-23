extends Node
## Gadget locks, the live part (locks36). The level registers its locks with scripts/level/gadget_locks.gd
## (Skyharbor: scripts/level/areas/w_locks36.gd, the bank vault). This node:
##   - pulses each padlock's status light (red: locked, green: Vesk has the gadget)
##   - has Dodger quip when Vesk walks up to a lock he can't open (the lock's `quips`, in order, the last one
##     repeating; at most one every QUIP_GAP seconds per lock; the first is remembered in the save)
##   - opens a lock when Vesk walks up with its gadget owned (Game.has(gadget)): the padlock drops, the door
##     swings, its colliders switch off, the rewards come out (pages / washers: the level's pickup spots with
##     `lock = <id>`; "nibs": Chrome Nibs, kept in Game.data.chrome_nibs until the mod shop exists)
##   - keeps the state in the save (Game.data.locks, gadget_locks.gd is_open) and re-applies it on Continue /
##     New Game (reload_from_save)
## Hooks for later gadgets: open(id) opens one lock, try_open(id) opens it only if the gadget is owned,
## open_for(gadget) tries every lock that gadget fits; Game.item_unlocked turns the matching lights green.
## Debug: debug_unlock(id) (also `--unlock-locks` at start, for screenshots) opens a lock without its gadget.
## `--lock-test` (headless, with --no-title --no-bots --no-cutscenes): checks the vault is shut in level 1, that
##   Dodger quips on approach and nothing opens it without the gadget, that debug_unlock opens it (colliders off,
##   page out), that the state survives save + load (and a blank save shuts it again), and that owning the gadget
##   opens it on approach; prints PASS/FAIL per check and quits.
## `--no-locks36` turns all of it off.

const GL := preload("res://scripts/level/gadget_locks.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const QUIP_GAP := 40.0

const H352 := preload("res://scripts/level/hinge352/hinge352.gd")
var locks: Array = []
var t := 0.0
var _last_quip := {}      # id -> t of the last quip
var _quip_n := {}         # id -> quips said this session
var quips_said := 0       # for --lock-test
var _fails := 0
var _args := OS.get_cmdline_user_args()

func _ready() -> void:
	if not GL.on(): set_process(false); return
	_setup.call_deferred()
	Game.item_unlocked.connect(func(_id): _refresh_lights())

func _setup() -> void:
	locks = GL.list(Game.level)
	if locks.is_empty(): set_process(false); return
	for lk in locks: _apply(lk, GL.is_open(lk.id), false)
	if _args.has("--unlock-locks"):
		for lk in locks: debug_unlock(lk.id)
	if _args.has("--lock-test"): _run_test()

func reload_from_save() -> void:
	for lk in locks: _apply(lk, GL.is_open(lk.id), false)

func find(id: String) -> Dictionary:
	for lk in locks: if lk.id == id: return lk
	return {}

## the hook a gadget calls: opens the lock (saved), with its show unless `quiet`
func open(id: String, quiet := false) -> bool:
	var lk := find(id)
	if lk.is_empty() or GL.is_open(id): return false
	GL.set_open(id, true)
	_apply(lk, true, not quiet)
	if not quiet: _payout(lk)
	Game.save()
	return true

func try_open(id: String) -> bool:
	var lk := find(id)
	if lk.is_empty() or not Game.has(lk.gadget): return false
	return open(id)

func open_for(gadget: String) -> int:
	var n := 0
	for lk in locks: if lk.gadget == gadget and open(lk.id): n += 1
	return n

func debug_unlock(id: String) -> bool:
	return open(id, false)

# ---------------------------------------------------------------- state
func _apply(lk: Dictionary, open_: bool, animate: bool) -> void:
	lk["open_now"] = open_
	var pad: Node3D = lk.get("pad")
	var body: Node3D = pad.get_parent() if pad else null
	if open_: preload("res://scripts/level/f1037/f1037.gd").home([lk.get("node"), lk.get("door")])     # f1037: the wheel, bar and clamps go with their door and lock again
	if body:
		if open_ and animate:
			var tw := body.create_tween()
			tw.tween_property(pad, "position:y", pad.position.y - 0.25, 0.12)
			tw.tween_property(body, "position:y", body.position.y - 2.0, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_callback(func(): body.visible = false)
		else:
			body.visible = not open_
	var door: Node3D = lk.get("door")
	if door:
		var leaf := Kit.find_part(door, "door")
		if leaf:
			if not leaf.has_meta("shut_yaw"): leaf.set_meta("shut_yaw", leaf.rotation.y)
			var to: float = float(leaf.get_meta("shut_yaw")) + (float(lk.get("hinge", 1)) * 1.9 if open_ else 0.0)
			if open_ and H352.ON: to = H352.swing_to(leaf, float(leaf.get_meta("shut_yaw")), float(lk.get("hinge", 1)) * 1.9)   # hinge352: stop short of the wall
			if animate and H352.ON:      # hinge352: a heavy door eases in and out (no jolt, no overshoot) and creaks as it goes
				leaf.create_tween().tween_property(leaf, "rotation:y", to, 1.6).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				if open_: get_tree().create_timer(0.5, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if is_instance_valid(leaf): preload("res://scripts/level/docks/anim.gd").Snd3.at(leaf, "junkyard_creak", leaf.global_position + Vector3(0, 1.2, 0), -6.0, 40.0))
			elif animate: leaf.create_tween().tween_property(leaf, "rotation:y", to, 1.6).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else: leaf.rotation.y = to
	var late := open_ and animate and H352.ON and door != null    # hinge352: the doorway stays solid until the leaf is mostly open
	for cs in lk.get("blockers", []):
		if not is_instance_valid(cs): continue
		if late: get_tree().create_timer(1.05, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if is_instance_valid(cs) and lk.get("open_now", false): (cs as CollisionShape3D).set_deferred("disabled", true))
		else: (cs as CollisionShape3D).set_deferred("disabled", open_)
	for n in lk.get("display", []):
		if is_instance_valid(n): (n as Node3D).visible = not open_
	_rewards(lk, open_)
	_refresh_lights()

## drops the lock's pickups once it is open (or takes them back if a blank save shut it again)
func _rewards(lk: Dictionary, open_: bool) -> void:
	var col := get_parent().get_node_or_null("Collectibles")
	if col == null or Game.level == null: return
	for s in Game.level.pickup_spots:
		if s.get("lock", "") != lk.id: continue
		var have := -1
		for i in col.items.size():
			if col.items[i].kind == s.kind and col.items[i].id == s.id: have = i
		if open_ and have < 0 and not Game.is_collected(s.kind, s.id): col._spawn(s.kind, s.id, s.pos)
		elif not open_ and have >= 0:
			if is_instance_valid(col.items[have].node): col.items[have].node.queue_free()
			col.items.remove_at(have)

func _payout(lk: Dictionary) -> void:
	var at: Vector3 = (lk.node as Node3D).global_position + Vector3(0, 1.4, 0)
	FX.sparks(at, Color(0.5, 1.0, 0.6), 24, 5.0)
	FX.ring(at, Color(0.5, 1.0, 0.6), 0.8)
	Snd.play("checkpoint", -3, 0.0, 0.0)
	for r in lk.get("rewards", []):
		if r.kind == "nibs":
			Game.data["chrome_nibs"] = int(Game.data.get("chrome_nibs", 0)) + int(r.n)
			if Game.hud and Game.hud.has_method("toast"): Game.hud.toast("+%d CHROME NIBS" % int(r.n), "Rare parts for weapon mods.", Color(0.8, 0.9, 1.0))

func _refresh_lights() -> void:
	for lk in locks:
		var ready: bool = Game.has(lk.gadget) or bool(lk.get("open_now", false))
		var m: StandardMaterial3D = lk.get("light")
		if m: m.emission = GL.READY_GREEN if ready else GL.LOCKED_RED
		# the door's own lamp (the kit's "lock_light"), only when it changes
		if lk.get("door") and lk.get("lamp_ready", null) != ready:
			lk["lamp_ready"] = ready
			Kit.set_glow(lk.door, "lock_light", GL.READY_GREEN if ready else GL.LOCKED_RED)

# ---------------------------------------------------------------- live
func _process(dt: float) -> void:
	t += dt
	var p: Node3D = Game.player
	if p == null: return
	for lk in locks:
		if lk.get("open_now", false): continue
		var node: Node3D = lk.node
		var d := p.global_position.distance_to(node.global_position)
		var m: StandardMaterial3D = lk.get("light")
		if m and d < 45.0: m.emission_energy_multiplier = 2.2 + 1.6 * maxf(0.0, sin(t * 2.4))
		if d > float(lk.get("near", 6.0)) or Game.input_locked: continue
		# only from the front (not through the wall from inside or behind)
		var front := node.global_transform.basis.z
		if front.dot(p.global_position - node.global_position) < 0.0: continue
		if Game.has(lk.gadget):
			open(lk.id)
			_say_line(["dodger", "Got just the gizmo for this. Stand back!", ""])
			continue
		if t - float(_last_quip.get(lk.id, -999.0)) < QUIP_GAP: continue
		_last_quip[lk.id] = t
		_quip(lk)

func _quip(lk: Dictionary) -> void:
	var qs: Array = lk.get("quips", [])
	if qs.is_empty(): return
	var first_key := "lock_" + str(lk.id)
	var n: int = _quip_n.get(lk.id, 0) + (1 if Teach.seen(first_key) else 0)
	_quip_n[lk.id] = int(_quip_n.get(lk.id, 0)) + 1
	var beat: Array = qs[mini(n, qs.size() - 1)]
	var key := first_key if n == 0 else "%s_%d" % [first_key, n]
	var pos: Vector3 = (lk.node as Node3D).global_position + Vector3(0, 1.0, 0)
	var show := func():
		quips_said += 1
		if lk.get("light"): (lk.light as StandardMaterial3D).emission_energy_multiplier = 7.0
		if Snd.has_sound("shop_deny"): Snd.at("shop_deny", pos, -10)
		var dur := 0.0
		for i in beat.size():
			var line: Array = beat[i]
			if i == 0: dur = _say_line(line)
			else: get_tree().create_timer(dur + 0.25, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): _say_line(line))
		return dur + 1.0
	Teach.request(key, show, { prio = 2, ttl = 4.0, persist = n == 0 })

## a voiced line if it is recorded, else a subtitle; returns about how long it runs
func _say_line(line: Array) -> float:
	var vid: String = line[2] if line.size() > 2 else ""
	if vid != "" and Snd.has_voice(vid):
		var d := Snd.voice(vid)
		if d > 0.0: return d
	if Game.hud and Game.hud.has_method("_subtitle"): Game.hud._subtitle("", line[0], line[1])
	return 1.2 + str(line[1]).length() * 0.06

# ---------------------------------------------------------------- --lock-test
func _run_test() -> void:
	var check := func(name_: String, ok: bool) -> void:
		print("[lock-test] %s %s" % ["PASS" if ok else "FAIL", name_])
		if not ok: _fails += 1
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	var lk := find("sky_vault")
	var col := get_parent().get_node_or_null("Collectibles")
	var page_out := func() -> bool:
		for it in col.items: if it.kind == "page" and it.id == "p1": return true
		return false
	var blocked := func() -> bool:
		var bs: Array = lk.get("blockers", [])
		if bs.is_empty(): return false
		for cs in bs: if (cs as CollisionShape3D).disabled: return false
		return true
	check.call("vault registered (door, padlock, blockers %d)" % lk.get("blockers", []).size(), not lk.is_empty() and lk.get("door") != null and lk.get("pad") != null)
	if lk.is_empty():
		get_tree().quit(1); return
	Game.reset_data(); reload_from_save()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	check.call("level 1: vault shut, door blocks, page not out", not GL.is_open("sky_vault") and blocked.call() and not page_out.call())
	check.call("no Pulse Key in level 1", not Game.has("pulse_key"))
	# walk Vesk up to it: Dodger quips, it stays shut
	var p: Node3D = Game.player
	var front: Vector3 = (lk.node as Node3D).global_transform.basis.z
	p.global_position = (lk.node as Node3D).global_position + front * 3.0 + Vector3(0, 0.2, 0)
	if "velocity" in p: p.velocity = Vector3.ZERO
	var q0 := quips_said
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if quips_said > q0: break
	check.call("Dodger quips on approach", quips_said > q0)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	check.call("still shut after the approach", not GL.is_open("sky_vault") and blocked.call())
	check.call("try_open without the gadget fails", not try_open("sky_vault") and not GL.is_open("sky_vault"))
	# the debug unlock
	p.global_position = (lk.node as Node3D).global_position + front * 30.0 + Vector3(0, 0.2, 0)
	check.call("debug_unlock opens it", debug_unlock("sky_vault") and GL.is_open("sky_vault"))
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if H352.ON: check.call("hinge352: doorway still solid as the door starts to swing", blocked.call())
	else: check.call("open: door colliders off, page out", not blocked.call() and page_out.call())
	var leaf := Kit.find_part(lk.door, "door")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.5): return
	if H352.ON: check.call("open: door colliders off, page out", not blocked.call() and page_out.call())
	if leaf: print("[lock-test] leaf swing %.2f rad" % absf(leaf.rotation.y - float(leaf.get_meta("shut_yaw", 0.0))))
	check.call("door leaf swung open", leaf == null or absf(leaf.rotation.y - float(leaf.get_meta("shut_yaw", 0.0))) > (1.3 if H352.ON else 1.5))
	# save and load
	Game.save()
	var txt := FileAccess.get_file_as_string(Game.SAVE_PATH)
	check.call("save file holds the lock", txt.contains("skyharbor:sky_vault"))
	Game.reset_data(); reload_from_save()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	check.call("blank save: shut again, page back in", not GL.is_open("sky_vault") and blocked.call() and not page_out.call())
	Game.load_save(); reload_from_save()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	check.call("load: open again, page out", GL.is_open("sky_vault") and not blocked.call() and page_out.call())
	# a later gadget opens it on approach
	Game.reset_data(); reload_from_save()
	Game.data.unlocked["pulse_key"] = true
	p.global_position = (lk.node as Node3D).global_position + front * 3.0 + Vector3(0, 0.2, 0)
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	check.call("with the gadget it opens on approach", GL.is_open("sky_vault"))
	Game.reset_data(); Game.reset_save()
	print("[lock-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
