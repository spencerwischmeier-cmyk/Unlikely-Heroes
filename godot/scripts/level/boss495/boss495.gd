extends Node
## boss495 (`--no-boss495`): how the level 1 Crane Bot fight plays from start to finish. No health, damage or speed
## numbers change (those are crane_spec.gd's). What the fight logs showed, and what this does:
##   Variety      attacks were a plain random pick: three slams in a row, the same move twice running, and a Quake
##                Stomp seen in a third of fights (it only entered the pick below 25%, where the Live Deck and its drain
##                end the fight first). pick(): never three of a kind, phase 2 goes sweep / something else / sweep, a
##                move not seen yet in this phase goes first, and the last stand alternates Live Deck with the rest.
##                From the rip on the stomp is in the pick with ONE ring (the lesson); the last stand sends two. Every
##                stomp runs straight into a rivet fan: jump, land, sidestep. Overtime no longer cuts a stomp off in mid rear-up.
##   Double slam  (Normal and Spicy, once the crew calls start) phase 1 was one metronome: 1.7 s ring, drop, rest. Now
##                some slams come in pairs: the magnet snaps back up after a short beat and drops again with a quicker
##                ring. It is told from the start: the warning ring has a second ring inside it, "two rings, two drops".
##                The rest (and the long look at the grounded magnet) comes after the second.
##   Overtime     the crane stood through its own 2.6 s roar taking full damage, which cost it about a third of its last
##                stand. Shots now glance off the surge (a third gets through, with the rip's clang so it reads).
##   Waking up    a stunned crane went from limp to attacking with one beep. For its last WAKE s the engine turns over
##                in two coughs (smoke, a rock of the cab), so the end of the free damage can be read. Look and sound only.
##   Quake ring   the shockwave was additive orange, fading as it rolled: by the time it reached Vesk it was a tint on the
##                sunlit concrete. It gets a solid red band with dark edges like the slam's ring, which holds until RING_FADE
##                (PC only), and the steel crates hop as it passes under them.
## Hooks: cranebot.gd (one line each at pick, slam start, landing, hold end, quake, damage). The node half draws.

const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-boss495")
const PAIR_BEAT := 0.55        # how long the magnet lies there before a pair's second drop
const PAIR_TELL := 1.2         # the second ring (the first is spec.slam_tell); its last 0.4 s stand still, as always
const PAIR_ODDS := 0.5         # after the first one (always a pair) and never two pairs running
const SURGE := 0.34            # share of a hit that lands during the Overtime roar
const WAKE := 0.8
const RING_FADE := 14.0        # the shockwave band stays solid to here (m), gone at 18 as the ring is

# ------------------------------------------------------------------ the pick
## what the crane does next: `nxt` is the plain random pick out of `opts`
static func pick(b: Node3D, nxt: String, opts: Array, angry: bool) -> String:
	if not ON: return nxt
	var ph := int(b.phase)
	var h: Dictionary = b.get_meta("b495_hist") if b.has_meta("b495_hist") else {}
	if h.is_empty() or int(h.ph) != ph or bool(h.angry) != angry: h = { ph = ph, angry = angry, seq = [] }
	var seq: Array = h.seq
	var kinds: Array = []
	for o in opts: if not kinds.has(o): kinds.append(o)
	var last := String(b.last_attack)
	if angry and seq.is_empty() and b.pol and b.pol.deck_n > 0: last = "deck"     # (Overtime starts its first deck itself)
	var lead := "" if ph == 1 else ("deck" if kinds.has("deck") else "sweep")
	if lead != "" and last != lead and kinds.has(lead) and not seq.is_empty(): nxt = lead
	else:
		var fresh := kinds.filter(func(o): return not seq.has(o) and o != last)
		var run: bool = seq.size() >= 2 and seq[-1] == seq[-2]
		if ph == 1 and not run and seq.size() < 2: pass                # the fight opens as it always did
		elif fresh.has("quake"): nxt = "quake"                          # its newest move, while there is time to learn it
		elif not fresh.is_empty(): nxt = fresh.pick_random()
		elif nxt == last and (run or ph == 2):
			var rest := kinds.filter(func(o): return o != last)
			if not rest.is_empty(): nxt = rest.pick_random()
	seq.append(nxt); h.seq = seq
	b.set_meta("b495_hist", h)
	return nxt

## the stomp joins the pick for the whole of phase 2 (cranebot adds it itself in the last stand)
static func options(b: Node3D, opts: Array, angry: bool) -> void:
	if ON and int(b.phase) == 2 and not angry and int(b.sweeps_done) > 0: opts.append("quake")

## seconds until the stomp's second ring: none before the last stand
static func second_ring(b: Node3D) -> float:
	return 0.85 if not ON or b.hp < b.BOSS_HP * 0.25 else -1.0

## how long it stands after the stomp: with one ring it is back on Vesk while the ring still rolls (two: as before)
static func quake_len(b: Node3D) -> float:
	return 1.9 if second_ring(b) > 0.0 else 1.2

## the stomp runs into a rivet fan: jump the ring, land, sidestep the lanes. (Without it the stomp simply took the
## fan's place in phase 2, and paired runs showed a good player losing less hull than before.)
static func follow(b: Node3D) -> bool:
	if not ON or b.hp <= 0.0 or (b.fin and b.fin.shut_t > 0.0): return false
	b.state = "spray"; b.st_t = 0.8; b.sprays = 2
	S496.cue("rivet_load", b.center())
	if Engine.has_meta("et_log"): print("[boss495] stomp into rivet fan")
	return true

## the Overtime roar waits for a stomp to land (it used to cut the rear-up off half way)
static func roar_ok(b: Node3D) -> bool:
	return not ON or not (String(b.state) in ["quake_wind", "quake"])

# ------------------------------------------------------------------ the double slam
static func _m(b: Node3D, k: String) -> int:
	return int(b.get_meta(k)) if b.has_meta(k) else 0

## a slam starts: will it be a pair? (b495_pair: 2 = first of a pair, 1 = its second drop, 0 = a plain slam)
static func slam_start(b: Node3D) -> void:
	if not ON: return
	var pair := false
	if Game.difficulty > 0 and int(b.phase) == 1 and b.hp < b.BOSS_HP * b.spec.crew_at and not b.pending_rip:
		var last := _m(b, "b495_last")
		pair = last == 0 or (last == 1 and randf() < PAIR_ODDS)
		b.set_meta("b495_last", 2 if pair else 1)
	b.set_meta("b495_pair", 2 if pair else 0)
	if pair: S496.cue("pair_tell", b.position)

## the magnet has landed: how long it lies there
static func hold_time(b: Node3D, secs: float) -> float:
	return PAIR_BEAT if ON and _m(b, "b495_pair") == 2 else secs

## the hold is over: true if the magnet goes straight up for the second drop
static func again(b: Node3D) -> bool:
	if not ON or _m(b, "b495_pair") != 2: return false
	b.set_meta("b495_pair", 1)
	if b.pending_rip or int(b.phase) != 1: return false
	b.state = "slam"; b.st_t = PAIR_TELL; b.warn.visible = true
	Snd.at("crane_warn", b.position, 2, 0.0)
	if not S496.cue("hoist", b.magnet.global_position): Snd.at("crane_move", b.magnet.global_position, 0, 0.1)
	FX.sparks(b.magnet.global_position, Color(1, 0.6, 0.3), 14, 5.0)
	if Engine.has_meta("et_log"): print("[boss495] second drop")
	return true

# ------------------------------------------------------------------ the Overtime roar
static func guard(b: Node3D, amount: float, point: Vector3) -> float:
	if not ON or Game.difficulty <= 0 or String(b.state) != "overtime": return amount
	if b.pol: b.pol.on_busy_hit(point)
	return amount * SURGE

# ------------------------------------------------------------------ the drawn half
var boss: Node3D
var twin: MeshInstance3D         # the ring inside the ring
var inks := {}                   # quake ring instance id -> [dark edge ring, red band]
var bands: Array = []            # their shared [mesh, material] pairs, built once
var hops: Array = []             # [crate, seconds]
var hopped := {}                 # "ring id/crate id"
var wakes := 0

func _process(dt: float) -> void:
	if boss == null or not is_instance_valid(boss):
		boss = get_tree().get_first_node_in_group("boss") as Node3D
		if boss == null: return
	_twin()
	_quakes()
	_hop(dt)

func _physics_process(dt: float) -> void:
	if boss == null or not is_instance_valid(boss) or boss.dead or boss.state != "stunned": return
	var s: float = boss.stun_t
	for at in [WAKE, WAKE * 0.45]:
		if s <= at and s + dt > at: _cough(at == WAKE)

func _cough(first: bool) -> void:
	wakes += 1
	boss.rock_v += Vector2(1.6 if first else 2.4, randf_range(-0.8, 0.8))
	for st in boss.stacks: FX.smoke_trail((st as Node3D).global_position, 1.2 if first else 1.8)
	if not S496.cue("cough1" if first else "cough2", boss.center()): Snd.at("crane_jam_sputter" if first else "crane_move", boss.center(), 0.0 if first else 3.0, 0.05, 0.1)

func _twin() -> void:
	var w: MeshInstance3D = boss.warn
	var on: bool = _m(boss, "b495_pair") == 2 and not boss.dead and boss.state in ["slam", "drop"] and w.is_visible_in_tree()
	if not on:
		if twin: twin.visible = false
		return
	if twin == null:
		var rm := TorusMesh.new(); rm.inner_radius = 0.95; rm.outer_radius = 1.25; rm.rings = 40
		twin = MeshInstance3D.new(); twin.name = "Boss495Twin"; twin.mesh = rm; twin.top_level = true
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(twin)
		preload("res://scripts/level/aim519/aim519.gd").ring(twin, boss.warn_mat, 0.95, 1.25)
	twin.material_override = boss.warn_mat
	twin.global_transform = w.global_transform
	twin.visible = true

func _quakes() -> void:
	var live := {}
	var pos: Vector3 = boss.global_position
	for q in boss.quake_rings:
		var n: MeshInstance3D = q.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id(); live[id] = true
		var r: float = q.r
		for c in boss.crates:
			if not is_instance_valid(c) or c.dead or c.dropping: continue
			var key := "%d/%d" % [id, c.get_instance_id()]
			if hopped.has(key) or Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() > r: continue
			hopped[key] = true; hops.append([c, 0.0])
			S496.cue("crate_hop", c.global_position)
			FX.puff(c.global_position + Vector3(0, 0.1, 0), Color(0.85, 0.75, 0.6))
		if Device.phone(): continue
		if not inks.has(id):
			inks[id] = [_band(0), _band(1)]
		for i in 2:
			var k: MeshInstance3D = inks[id][i]
			k.global_position = n.global_position - Vector3(0, 0.08 - 0.03 * i, 0)
			k.scale = Vector3(r, 0.1, r)
			k.transparency = smoothstep(RING_FADE, 18.0, r)
	for id in inks.keys():
		if live.has(id): continue
		for k in inks[id]: k.queue_free()
		inks.erase(id)
	if live.is_empty(): hopped.clear()

func _band(i: int) -> MeshInstance3D:
	if bands.is_empty():
		for d in [[0.83, 1.05, Color(0.05, 0.03, 0.03, 0.65)], [0.89, 1.0, Color(1, 0.19, 0.12, 0.85)]]:
			var tm := TorusMesh.new(); tm.inner_radius = d[0]; tm.outer_radius = d[1]; tm.rings = 64; tm.ring_segments = 6
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = d[2]; m.render_priority = bands.size() - 2     # under the glow
			bands.append([tm, m])
	var k := MeshInstance3D.new(); k.mesh = bands[i][0]; k.material_override = bands[i][1]; k.top_level = true
	k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(k)
	return k

## crates jump on the shockwave (the model only: its collision stays on the deck)
func _hop(dt: float) -> void:
	for i in range(hops.size() - 1, -1, -1):
		var c = hops[i][0]
		hops[i][1] += dt
		var u: float = hops[i][1] / 0.38
		if not is_instance_valid(c) or c.dead or u >= 1.0:
			if is_instance_valid(c) and c.model: c.model.position.y = 0.0; c.model.rotation.z = 0.0
			hops.remove_at(i); continue
		c.model.position.y = sin(u * PI) * 0.45
		c.model.rotation.z = sin(u * TAU) * 0.08

func _exit_tree() -> void:
	if Engine.has_meta("et_log"): print("[boss495] wake coughs %d" % wakes)
