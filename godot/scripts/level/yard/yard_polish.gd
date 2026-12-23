extends Node3D
## The live half of the Relay Pylon / Hold the Gate / Container Row polish (built by
## scripts/level/areas/w_yard_polish.gd, which has the overview and the flags). Checks run ~10 times a second:
##   - Hold the Gate: the crews wait until Dodger has said what the job is (his line may be queued behind other
##     talk); his "lined up in threes" line comes as the first Work Crew marches in; Grudd's "update the sign"
##     PA (which used to be dropped: it fired while the clear lines were still playing) goes out once the cast
##     is quiet, if Vesk is still on the gate island
##   - Container Row: the first wave waits for Grudd's "five-minute break" PA; at the mid-point breather
##     (story.gd breather_wave) Dodger drops Vesk a repair cell and calls the second half
##   - finds, each remembered in the save; a payout and its lines wait for a quiet moment (out of a fight,
##     no cutscene, nobody talking):
##       pylon:phone   the lineman's test phone on the pylon deck (wrench or shoot it: it rings; a crossed line)
##       pylon:perch   the storm perch off the pylon top: the view swings round to the Crane Yard and its crane
##       yard:clock    the punch clock on the gate guard booth (stamps Vesk's card; overtime pay)
##       yard:unit42   Unit Forty-Two, on his break in a quench tank behind the Row's containers
##       yard:suggest  the singed suggestion box by the smelter (wrench it open)
## Lines are voiced (audio/voice/yp_*, art/voice_yard_polish.py, script.json "yard_polish"); a missing file shows
## as a subtitle with a chirp (junk_opening.gd say()). Props are built once; wobbles animate only while they move.

const Teach := preload("res://scripts/systems/teach.gd")
const G552 := preload("res://scripts/level/gag552/gag552.gd")
const Junk := preload("res://scripts/level/junkyard/junk_opening.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")

var fight := true
var phone_at := Vector3.INF
var phone_yaw := 0.0
var perch := Rect2()
var perch_y := 24.6
var perch_look := Vector3.ZERO      # what the view turns toward (the arena's overhead crane)
var clock_at := Vector3.INF
var clock_yaw := 0.0
var unit_at := Vector3.INF
var unit_yaw := 0.0
var box_at := Vector3.INF
var box_yaw := 0.0
var gate_isl := Rect2()

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const KEY_PHONE := "pylon:phone"
const KEY_PERCH := "pylon:perch"
const KEY_CLOCK := "yard:clock"
const KEY_UNIT := "yard:unit42"
const KEY_BOX := "yard:suggest"

var _tick := 0.0
var _pending: Array = []            # [key, Callable]: payoffs waiting for a quiet moment
var _perch_done := false
var _look_t := -1.0
var _turn := 0.0
var _tin: MeshInstance3D
var _unit_done := false
var _unit: Node3D
var _unit_hop := -1.0
var _gate_on := false               # Hold the Gate is running (its lead-in and crew line are watched)
var _gate_crew_said := false
var _gate_pa := -1.0                # > 0: seconds of quiet still needed before Grudd's gate PA
var _gate_pa_said := false
var _row_on := false
var _row_breath_said := false
var _log := OS.get_cmdline_user_args().has("--yard-polish-log")
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if fight:
		Game.zone_entered.connect(_on_zone)
		Game.zone_cleared.connect(_on_cleared)
		Snd.line_started.connect(_on_line)
	if phone_at != Vector3.INF: _make_phone()
	if clock_at != Vector3.INF: _make_clock()
	if unit_at != Vector3.INF: _make_unit()
	if box_at != Vector3.INF: _make_box()
	_perch_done = perch.size.x <= 0.0 or _data().get(KEY_PERCH, false)
	if not _perch_done: _make_tin()
	_unit_done = unit_at == Vector3.INF or _data().get(KEY_UNIT, false)
	F1011.add(self)
	if OS.get_cmdline_user_args().has("--yard-polish-test"): _self_test.call_deferred()

## f1011: Continue has read the save
func reload_from_save() -> void:
	if F1011.taken(KEY_PERCH):
		_perch_done = true
		if is_instance_valid(_tin): _tin.queue_free()
		_tin = null
	if F1011.taken(KEY_UNIT): _unit_done = true

static func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

static func _quiet() -> bool:
	return not Game.input_locked and not Teach.hard_fight() and not (Snd.voice_player and Snd.voice_player.playing)

func _say(who: String, text: String, id: String) -> void:
	Junk.say(who, text, id)

func _plog(s: String) -> void:
	if _log: print("[yard-polish] t=%.1f %s" % [_t, s])

## `--yard-polish-test` (headless, with --no-bots): visits each find in turn and prints what it paid and saved
func _self_test() -> void:
	Snd.line_started.connect(func(id, who, txt): print("[yp-test] line %s %s: %s" % [id, who, txt]))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	var pl: Node3D = Game.player
	var hits := []
	for c in get_children(): if c is Whack: hits.append(c)
	for w in hits:
		var n0: int = Game.nuts()
		pl.global_position = w.global_position + Vector3(0, 0.2, 0) + w.global_transform.basis.z * 1.6; pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
		for i in w.need: w.damage(1.0, w.global_position + Vector3(0, 1, 0), Vector3.FORWARD); await get_tree().create_timer(0.4).timeout
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 5.0): return
		print("[yp-test] %s: wallet %d -> %d, keys %s" % [w.key, n0, Game.nuts(), _keys()])
	if _unit:
		var n0: int = Game.nuts()
		pl.global_position = _unit.global_position + _unit.global_transform.basis.z * 2.6 + Vector3(0, 0.2, 0); pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
		print("[yp-test] unit42: wallet %d -> %d, keys %s" % [n0, Game.nuts(), _keys()])
	if perch.size.x > 0.0:
		var n0: int = Game.nuts()
		pl.global_position = Vector3(perch.get_center().x, perch_y + 0.1, perch.get_center().y); pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 9.0): return
		print("[yp-test] perch: wallet %d -> %d, keys %s at %s" % [n0, Game.nuts(), _keys(), pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
	var left := [KEY_PHONE, KEY_PERCH, KEY_CLOCK, KEY_UNIT, KEY_BOX].filter(func(k): return not _keys().has(k))      # t859: a verdict, not only a log
	print("[yp-test] %s" % ("ALL PASS: every find paid" if left.is_empty() else "FAIL: never paid %s" % [left]))
	get_tree().quit(0 if left.is_empty() else 1)

func _keys() -> Array:
	var out := []
	for k in [KEY_PHONE, KEY_PERCH, KEY_CLOCK, KEY_UNIT, KEY_BOX]: if _data().get(k, false): out.append(k)
	return out

# ---------------------------------------------------------------- story pacing
func _on_zone(id: String) -> void:
	var st = Game.story
	match id:
		"yard_gate":
			_gate_on = st != null and st.zones[st.index].get("kind", "") == "setpiece"
			_gate_crew_said = false
		"yard_row":
			# the first wave waits for Grudd's PA (yard_life.gd queues it behind any talk), at most ~8 s
			_row_on = true; _row_breath_said = false; _gate_pa = -1.0
			if st and ResourceLoader.exists("res://audio/voice/yard_row_1.mp3"):
				st.cue_wait = 8.0
				_plog("row: first wave waits for the PA")

func _on_line(id, _who, _txt) -> void:
	match String(id):
		"yard_row_1":
			var st = Game.story
			if st and st.current_id() == "yard_row" and st.wave == 0 and st.cue_wait > 0.0:
				st.cue_wait = -1.0
				_plog("row: PA started, first wave in %.1f s" % st.wave_delay)
		"yard_gate_1": _gate_pa_said = true; _gate_pa = -1.0

func _on_cleared(id: String) -> void:
	match id:
		"yard_gate":
			_gate_on = false
			if not _gate_pa_said: _gate_pa = 2.0
		"yard_row": _row_on = false

func _story_tick(dt: float) -> void:
	var st = Game.story
	if st == null: return
	if _gate_on: _gate_tick(st)
	if _gate_pa > 0.0:
		# Grudd's "update the sign" PA: once nobody is talking, while Vesk is still on the gate island
		var pp: Vector3 = Game.player.global_position
		if not gate_isl.grow(2.0).has_point(Vector2(pp.x, pp.z)) or st.current_id() != "yard_row" or st.active: _gate_pa = -1.0
		elif _quiet():
			_gate_pa -= dt
			if _gate_pa <= 0.0:
				var life: Node = Game.level.get_node_or_null("YardLife")
				if life and life.has_method("announce") and life.announce("yard_gate_1"): _gate_pa_said = true; _plog("gate PA out")
				else: _gate_pa = 1.0     # the harbour PA is busy: try again in a moment
		else: _gate_pa = maxf(_gate_pa, 1.5)
	if _row_on and st.current_id() == "yard_row" and st.active and st.breathed and not _row_breath_said:
		_row_breath_said = true
		_breather()

func _gate_tick(st) -> void:
	var sp: Node = Game.main.get_node_or_null("Setpieces") if Game.main else null
	if sp == null or (sp.run as Dictionary).get("id", "") != "gate": return
	var run: Dictionary = sp.run
	# the lead-in holds while Dodger's "Gate's jammed" is still waiting behind other talk (at most ~8 s more)
	if run.get("phase", "") == "intro" and Snd.voice_queue.has("sp_gate_1") and run.t < 8.0:
		run.intro = maxf(float(run.intro), 2.4)
	# "Work crews, lined up in threes": as the first crew marches in (first try only: it is a first look)
	if not _gate_crew_said and int(run.get("try", 0)) == 0:
		for b in run.get("bots", []):
			if is_instance_valid(b) and b.get("members") is Array:
				_gate_crew_said = true
				if not (Snd.voice_player and Snd.voice_player.playing): Game.say("sky_yard_gate_1")
				_plog("gate: crew line")
				break

## Container Row's mid-point: Dodger drops a repair cell by Vesk and calls the second half
func _breather() -> void:
	_plog("row: breather")
	var pl: Node3D = Game.player
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var dd: Node3D = dg.get("drone") if dg else null
	var at: Vector3 = pl.global_position + Vector3(0, 2.5, 0)
	if dd and is_instance_valid(dd) and dd.global_position.distance_to(pl.global_position) < 8.0: at = dd.global_position
	if Game.combat and Game.combat.hull < Game.combat.max_hull: Game.combat.drop_cell(at)
	_say("dodger", "Half of them down! Here, a repair cell. More coming!", "yp_row_half")

# ---------------------------------------------------------------- the loop
func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null: return
	_t += dt
	if _look_t >= 0.0: _perch_tick(dt)
	if _unit_hop >= 0.0: _unit_tick(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1
	if fight: _story_tick(0.1)
	if not _pending.is_empty() and _quiet():
		var job: Array = _pending.pop_front()
		_data()[job[0]] = true
		(job[1] as Callable).call()
	var p := pl.global_position
	if not _perch_done and perch.has_point(Vector2(p.x, p.z)) and absf(p.y - perch_y) < 0.7 and _quiet() and pl.is_on_floor():
		_perch_done = true
		_start_perch(pl)
	if not _unit_done and _unit and p.distance_to(_unit.global_position) < 3.6 and _quiet():
		_unit_done = true
		_unit_wave()

## a payoff: now if it is quiet, else when it is
func _pay(key: String, f: Callable) -> void:
	if _paid(key): return
	if _quiet(): _data()[key] = true; f.call()
	else: _pending.append([key, f])

## found (saved), or found and waiting for its quiet moment
func _paid(key: String) -> bool:
	if _data().get(key, false): return true
	for j in _pending: if j[0] == key: return true
	return false

# ---------------------------------------------------------------- whackable props
## A prop that takes wrench hits and shots: each hit wobbles it and calls `on_hit(self, n)`.
class Whack extends StaticBody3D:
	var dead := false
	var key := ""
	var need := 1               # hits to pay (tests)
	var hits := 0
	var on_hit: Callable
	var body: Node3D
	var wob := 0.0
	var size := Vector3.ONE
	func _ready() -> void:
		collision_layer = 1 | 4; collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size
		cs.shape = sh; cs.position.y = size.y * 0.5; add_child(cs)
		add_to_group("targets"); add_to_group("crate")      # crate: never a lock-on target in a fight
		set_process(false)
	func center() -> Vector3:
		return global_position + Vector3(0, size.y * 0.6, 0)
	func damage(_amount: float, point: Vector3, dir: Vector3) -> bool:
		wob = 1.0; set_process(true)
		FX.hit_sparks(point, dir, Color(1, 0.85, 0.55), 4)
		Snd.at("melee_hit", point, -12, 0.15, 0.05)
		hits += 1
		if on_hit.is_valid(): on_hit.call(self, hits)
		return false
	func _process(dt: float) -> void:
		wob = maxf(0.0, wob - dt * 2.5)
		if body: body.rotation = Vector3(sin(wob * 20.0) * 0.05 * wob, 0, cos(wob * 15.0) * 0.05 * wob)
		if wob <= 0.0: set_process(false)

func _whack(at: Vector3, yaw: float, size: Vector3, key: String, f: Callable) -> Whack:
	var w := Whack.new(); w.size = size; w.key = key; w.on_hit = f
	w.body = Node3D.new(); w.add_child(w.body)
	add_child(w); w.global_position = at; w.rotation.y = yaw
	return w

# ---------------------------------------------------------------- pylon: the lineman's test phone
func _make_phone() -> void:
	var w := _whack(phone_at, phone_yaw, Vector3(0.5, 1.6, 0.4), KEY_PHONE, _phone_hit)
	var b := w.body
	K.bx(b, Vector3(0, 0.6, -0.05), Vector3(0.1, 1.2, 0.1), "steel")              # post
	K.bx(b, Vector3(0, 1.3, 0), Vector3(0.42, 0.55, 0.26), "yellow_obj")           # the box
	K.bx(b, Vector3(0, 1.58, 0.02), Vector3(0.48, 0.06, 0.32), "dark")             # rain lid
	K.bx(b, Vector3(-0.1, 1.33, 0.14), Vector3(0.1, 0.32, 0.08), "dark")           # handset
	K.bx(b, Vector3(0.1, 1.38, 0.135), Vector3(0.1, 0.1, 0.02), "cream")           # dial plate
	K.cy(b, Vector3(0.13, 1.12, 0.14), 0.035, 0.03, "glow_amber", Vector3(PI / 2, 0, 0), 8)   # call lamp
	K.cy(b, Vector3(0.0, 0.95, 0.0), 0.02, 0.5, "cable", Vector3(0, 0, 0.5), 6)   # the line down to the deck
	G552.phone(b)
	w.need = 1

func _phone_hit(w: Whack, _n: int) -> void:
	Snd.at("gizmart_chime" if Snd.has_sound("gizmart_chime") else "checkpoint", w.center(), -6, 0.05, 0.0)
	if _paid(KEY_PHONE): return
	_pay(KEY_PHONE, func():
		Snd.at("gizmart_chime" if Snd.has_sound("gizmart_chime") else "checkpoint", w.center(), -4, 0.05, 0.0)
		_say("dodger", "Crossed line! Someone in the yard just ordered forty pizzas. Extra bolts.", "yp_phone_1")
		_say("vesk", "Put it on Grudd's tab.", "yp_phone_2")
		if Game.combat: Game.combat.drop_nuts(w.center() + Vector3(0, 0.3, 0), 8)
		Game.hud.toast_small("CROSSED LINE", Color(1.0, 0.85, 0.45)))

# ---------------------------------------------------------------- pylon: the storm perch view
func _make_tin() -> void:
	var c := perch.get_center()
	_tin = K.part(self, K.cyl_mesh(0.16, 0.16, 0.26, 12), K.mat("brass"), Vector3.ZERO)
	_tin.global_position = Vector3(c.x + 0.6, perch_y + 0.13, c.y + 0.5)

func _start_perch(pl: Node3D) -> void:
	_data()[KEY_PERCH] = true
	_look_t = 0.0
	var cam = Game.cam
	if cam and "yaw" in cam:
		var to := perch_look - (cam as Node3D).global_position
		_turn = clampf(angle_difference(float(cam.yaw), atan2(to.x, to.z)) * 0.6, -0.6, 0.6)
	Snd.at("gull_call" if Snd.has_sound("gull_call") else "checkpoint", pl.global_position + Vector3(3, 2, 0), -6, 0.1, 0.0)
	if _tin and is_instance_valid(_tin):
		var c := _tin.global_position
		FX.sparks(c, Color(1, 0.8, 0.3), 12, 4.0); Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat: Game.combat.drop_nuts(c, 10)
		_tin.queue_free(); _tin = null

## the view opens and swings toward the Crane Yard, holds while they talk, then settles back (real seconds)
func _perch_tick(dt: float) -> void:
	var was := _look_t
	_look_t += dt
	var t := _look_t
	if was < 0.6 and t >= 0.6:
		_say("dodger", "Vesk? That big crane over the yard. Was it pointing at us before?", "yp_perch_1")
	if was < 0.8 and t >= 0.8: Game.hud.toast_small("LOOKOUT FOUND", Color(1.0, 0.85, 0.45))
	if was < 5.6 and t >= 5.6: _say("vesk", "It's a crane. It points at everything.", "yp_perch_2")
	var cam = Game.cam
	if cam and "extra_fov" in cam:
		var k := 0.0
		if t < 1.0: k = sin(t / 1.0 * PI * 0.5)
		elif t < 6.5: k = 1.0
		elif t < 8.5: k = 0.5 + 0.5 * cos((t - 6.5) / 2.0 * PI)
		cam.extra_fov = 8.0 * k; cam.extra_boom = 1.5 * k; cam.extra_pitch = 0.08 * k
		cam.extra_yaw = _turn * k
	if t > 8.5 or Game.input_locked or Teach.hard_fight():
		_look_t = -1.0
		if cam and "extra_fov" in cam:
			cam.extra_fov = 0.0; cam.extra_boom = 0.0; cam.extra_pitch = 0.0; cam.extra_yaw = 0.0

# ---------------------------------------------------------------- gate: the punch clock
func _make_clock() -> void:
	var w := _whack(clock_at, clock_yaw, Vector3(0.6, 1.7, 0.4), KEY_CLOCK, _clock_hit)
	var b := w.body
	K.bx(b, Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12), "dark")                  # stand
	K.bx(b, Vector3(0, 1.3, 0), Vector3(0.56, 0.6, 0.32), "red")                     # the clock case
	K.cy(b, Vector3(0, 1.42, 0.165), 0.17, 0.02, "cream", Vector3(PI / 2, 0, 0), 16) # clock face
	K.bx(b, Vector3(0, 1.48, 0.18), Vector3(0.02, 0.12, 0.01), "dark")              # hands
	K.bx(b, Vector3(0.05, 1.42, 0.18), Vector3(0.1, 0.02, 0.01), "dark")
	K.bx(b, Vector3(0, 1.12, 0.17), Vector3(0.3, 0.05, 0.04), "dark")               # card slot
	K.bx(b, Vector3(-0.42, 1.25, 0.05), Vector3(0.22, 0.5, 0.06), "steel")          # card rack
	for i in 3: K.bx(b, Vector3(-0.42 + (i - 1) * 0.05, 1.42, 0.09), Vector3(0.04, 0.18, 0.005), "cream")
	G552.clock(b)
	w.need = 1

func _clock_hit(w: Whack, _n: int) -> void:
	Snd.at("os_bell" if Snd.has_sound("os_bell") else "checkpoint", w.center(), -8, 0.05, 0.0)
	if _paid(KEY_CLOCK): return
	_pay(KEY_CLOCK, func():
		Snd.at("os_bell" if Snd.has_sound("os_bell") else "checkpoint", w.center(), -5, 0.02, 0.0)
		FX.sparks(w.center() + Vector3(0, 0.3, 0.2), Color(1, 0.9, 0.6), 8, 3.0)
		_say("dodger", "Clocked in: Vesk. Job: intruder. Overtime: yes!", "yp_clock_1")
		_say("vesk", "Pays better than the junkyard.", "yp_clock_2")
		if Game.combat: Game.combat.drop_nuts(w.center() + Vector3(0, 0.3, 0.3), 10)
		Game.hud.toast_small("CLOCKED IN", Color(1.0, 0.85, 0.45)))

# ---------------------------------------------------------------- Container Row: Unit Forty-Two
func _make_unit() -> void:
	var root := K.node(self, Vector3.ZERO, 0.0, "Unit42")
	root.global_position = unit_at; root.rotation.y = unit_yaw
	# the quench tank: a squat steel tub with warm orange water, a towel over the rim, a little sign stake
	K.bx(root, Vector3(0, 0.35, 0), Vector3(2.0, 0.7, 1.4), "yellow_obj")
	for e in [[Vector3(0, 0.72, 0.7), Vector3(2.06, 0.06, 0.08)], [Vector3(0, 0.72, -0.7), Vector3(2.06, 0.06, 0.08)],
			[Vector3(1.0, 0.72, 0), Vector3(0.08, 0.06, 1.46)], [Vector3(-1.0, 0.72, 0), Vector3(0.08, 0.06, 1.46)]]:
		K.bx(root, e[0], e[1], "dark")                                              # rim
	K.bx(root, Vector3(0, 0.66, 0), Vector3(1.8, 0.04, 1.2), "glow_amber")
	K.bx(root, Vector3(0.95, 0.72, 0.3), Vector3(0.12, 0.08, 0.6), "cream")
	G552.tank(root)
	K.add_collider(root, Vector3(2.0, 0.7, 1.4), Vector3(0, 0.35, 0))
	K.smoke(root, Vector3(0, 0.9, 0), 0.35)
	_unit = K.node(root, Vector3(-0.2, 0.15, -0.1), 0.0, "Bot")
	K.model(_unit, "docks/dock_bot", Vector3.ZERO, 0.0, 1.1, false)
	# a folded paper hat (a work order), so he reads as "on his break"
	K.bx(_unit, Vector3(0, 1.16, 0), Vector3(0.36, 0.14, 0.04), "cream")

func _unit_wave() -> void:
	_data()[KEY_UNIT] = true
	_unit_hop = 0.0
	_say("dodger", "It's Unit Forty-Two! In the quench tank. On his break.", "yp_unit_1")
	_say("vesk", "We never saw you.", "yp_unit_2")
	Snd.at("chars_dodger_happy" if Snd.has_sound("chars_dodger_happy") else "checkpoint", _unit.global_position + Vector3(0, 1, 0), -10, 0.1, 0.0)

## he bobs up, tosses a fistful of sprockets as a "please don't tell", and sinks back down
func _unit_tick(dt: float) -> void:
	var was := _unit_hop
	_unit_hop += dt
	var t := _unit_hop
	_unit.position.y = 0.15 + 0.45 * sin(clampf(t / 1.6, 0.0, 1.0) * PI)
	_unit.rotation.y = sin(t * 9.0) * 0.25 * (1.0 - clampf(t / 1.6, 0.0, 1.0))
	if was < 0.7 and t >= 0.7:
		var c := _unit.global_position + Vector3(0, 1.2, 0)
		Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat: Game.combat.drop_nuts(c, 12)
	if t > 1.6: _unit_hop = -1.0; _unit.position.y = 0.15; _unit.rotation.y = 0.0

# ---------------------------------------------------------------- Container Row: the suggestion box
func _make_box() -> void:
	var w := _whack(box_at, box_yaw, Vector3(0.8, 1.6, 0.6), KEY_BOX, _box_hit)
	var b := w.body
	# Grudd red with a yellow lid, a little scorched on the smelter side
	K.bx(b, Vector3(0, 0.5, 0), Vector3(0.12, 1.0, 0.12), "dark")
	K.bx(b, Vector3(0, 1.2, 0), Vector3(0.72, 0.5, 0.5), "red")
	K.bx(b, Vector3(0, 1.48, 0), Vector3(0.78, 0.07, 0.56), "yellow_obj")
	K.bx(b, Vector3(-0.3, 1.2, 0), Vector3(0.14, 0.52, 0.52), "dark")             # the scorch
	K.bx(b, Vector3(0, 1.32, 0.255), Vector3(0.36, 0.05, 0.02), "dark")             # the slot
	K.bx(b, Vector3(0.12, 1.33, 0.27), Vector3(0.16, 0.12, 0.01), "cream")          # a note sticking out
	K.bx(b, Vector3(0, 1.1, 0.255), Vector3(0.4, 0.14, 0.01), "yellow_obj")         # label plate
	G552.box(b)
	w.need = 2

func _box_hit(w: Whack, n: int) -> void:
	if _paid(KEY_BOX) or n < 2: return
	var c := w.center() + Vector3(0, 0.4, 0)
	FX.sparks(c, Color(0.95, 0.92, 0.85), 16, 3.5)
	Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
	_pay(KEY_BOX, func():
		_say("dodger", "Suggestions: more breaks. Fewer cranes. Please send help.", "yp_box_1")
		if Game.combat: Game.combat.drop_nuts(c, 10)
		Game.hud.toast_small("SUGGESTION NOTED", Color(1.0, 0.85, 0.45)))
