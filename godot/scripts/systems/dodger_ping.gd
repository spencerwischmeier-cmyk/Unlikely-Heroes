extends Node
## Dodger Ping: Dodger's button ability, unlocked once he is back in the air ("dodger_launch" cleared).
## Press it (R / RB / the PING touch button) when the charge pip is full: Dodger zips out ahead and lets off a
## radar pulse (24 m) that
##   - marks every bot in range for a few seconds (lime corner brackets on screen, no health bars)
##   - stuns small flyers in 16 m for a moment (Tin Hornets drop their aim, wobble and see stars; a new enemy
##     can take part with `func ping_stun(secs)`); ground bots flinch
##   - reveals collectibles, crates, secret caches (and anything in group "ping_reveal") in 30 m with pins
##   - when Vesk has wandered for a while without getting closer to the objective, lays a trail of glowing
##     dots toward it (and Dodger flies along it)
## The charge fills from fighting (hits, kills), exploring (distance covered, finds, new areas) and a slow
## trickle. The pip sits under the jet/dash strip in the HUD. First time it unlocks Dodger explains it.
## Flags: `--no-dodger-ping` (off), `--ping-test` (headless check: prints [ping-test] PASS/FAIL and quits; `--ping-test-break` = must fail),
## `--ping-full` (starts charged and unlocked, for screenshots).

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011: what counts as a find in free roam
const R245 := preload("res://scripts/level/roam245/roam245.gd")   # roam245 (`--no-roam245`)
const R495 := preload("res://scripts/level/roam495/roam495.gd")   # roam495 (`--no-roam495`)
const W495 := preload("res://scripts/level/way495/way495.gd")   # way495 (`--no-way495`): the LOST? card's Ping lays the trail
const W496 := preload("res://scripts/level/way496/way496.gd")   # way496 (`--no-way496`)
const P273 := preload("res://scripts/level/ping273/ping273.gd")   # ping273 (`--no-ping273`): the dots follow the real route
const HD := preload("res://scripts/ui/hud_draw.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const Device := preload("res://scripts/device.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const ACTION := "dodger_ping"
const PING_COL := Color(0.62, 1.0, 0.35)     # lime (deliberately not Dodger's lens colour)
const MAX := 100.0
const RADIUS := 24.0
const STUN_R := 16.0
const STUN_SECS := 1.8
const REVEAL_R := 30.0
const MARK_T := 6.0
const REVEAL_T := 8.0
const TRAIL_T := 7.0
const STALL_T := 45.0                        # seconds without getting closer to the objective
const TRAIL_DOTS := 10
const HINT_KEY := "hint:dodger_ping"

static var _args := OS.get_cmdline_user_args()
var off := _args.has("--no-dodger-ping")
var charge := 0.0
var unlocked := false
var since_unlock := 0.0
var marks: Array = []        # { node, t, stun }
var reveals: Array = []      # { pos, icon, col, t }
var uses := 0
var deny_t := 0.0
var ready_pop := 0.0
var use_pop := 0.0
var pip_a := 0.0
var was_full := false
var t := 0.0
# wandering / trail
var stall_t := 0.0
var best_d := INF
var obj_idx := -99
var nudged := false
var trail: Array = []        # MeshInstance3D pool
var trail_t := 0.0
var trail_n := 0
var pend := {}               # ping273: a route search in flight { from, to, t }
var last_pos := Vector3.INF
# visuals (built once, reused every ping)
var rings: Array = []
var ui: Control
var font: Font

func _ready() -> void:
	if off: return
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION, 0.5)
		var k := InputEventKey.new(); k.physical_keycode = KEY_R; InputMap.action_add_event(ACTION, k)
		var j := InputEventJoypadButton.new(); j.button_index = JOY_BUTTON_RIGHT_SHOULDER; InputMap.action_add_event(ACTION, j)
	font = HD.head_font()
	Game.bot_hit.connect(func(_b, amount: float): _gain(2.5 * minf(amount, 4.0)))
	Game.bot_killed.connect(func(_b, _p, _k): _gain(10.0))
	Game.collectible_found.connect(func(_k, _id): _gain(15.0))
	Game.zone_entered.connect(func(_id): _gain(10.0))
	Game.checkpoint_reached.connect(func(_p): _gain(5.0))
	_build_visuals.call_deferred()
	if _args.has("--ping-full"): charge = MAX; Game.data.collected[HINT_KEY] = true
	if _args.has("--ping-test"): _selftest.call_deferred()

func _dodger() -> Node:
	return Game.main.get_node_or_null("Dodger") if Game.main else null

func _drone() -> Node3D:
	var d := _dodger()
	return d.get("drone") if d else null

func is_unlocked() -> bool:
	return not off and unlocked

func frac() -> float:
	return clampf(charge / MAX, 0.0, 1.0)

func _gain(n: float) -> void:
	if off or not unlocked: return
	charge = minf(MAX, charge + n)

## the key / button name for prompts on the device in use
func key_name() -> String:
	if Device.touch(): return "PING"
	if Game.player and Game.player.get("using_pad") == true: return preload("res://scripts/pad.gd").btn(ACTION)
	return preload("res://scripts/pc_settings.gd").label(ACTION, "R")   # settings: rebound ping key

## the same in a sentence
func key_word() -> String:
	return preload("res://scripts/level/pad500/pad500.gd").ping_word(key_name(), Game.player != null and Game.player.get("using_pad") == true)

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if off or Game.player == null: return
	t += dt
	var d := _dodger()
	unlocked = d != null and d.get("state") == "follow"
	_tick_fx(dt)
	if not pend.is_empty(): _poll_route(dt)
	if not unlocked: return
	since_unlock += dt
	var p: Vector3 = Game.player.global_position
	if not Game.input_locked:
		charge = minf(MAX, charge + 0.7 * dt)
		if last_pos != Vector3.INF:
			var step := Vector2(p.x - last_pos.x, p.z - last_pos.z).length()
			if step < 1.5: charge = minf(MAX, charge + step * 0.5)   # walking, riding, flying (not respawn jumps)
		_track_stall(dt, p)
		if not Game.data.collected.get(HINT_KEY, false) and _tutorial_due(): _tutorial()
		if Input.is_action_just_pressed(ACTION): try_ping()
	last_pos = p
	var full := charge >= MAX
	if full and not was_full:
		ready_pop = 1.0
		Snd.play("dodger_ping_ready", -8, 0.03)
		var dr := _dodger()
		if dr and dr.has_method("_emote"): dr._emote("happy", 1.0)
	was_full = full

## When to teach it. With the teaching director it waits for the Dock Plaza fight to be won (the first
## breather after the launch, and the Cargo Docks ahead are where a ping pays off), or 3 minutes of flying
## (a save that skipped ahead); without, 5 s after the launch as before.
func _tutorial_due() -> bool:
	if not Teach.on(): return since_unlock > 5.0
	return Game.is_complete("plaza") or since_unlock > 180.0

## first use: Dodger explains it (voiced) and a toast names the button; the pip starts full
func _tutorial() -> void:
	if not Teach.on():
		if Snd.voice_player and Snd.voice_player.playing and since_unlock < 20.0: return
		_tutorial_show(); return
	Teach.request("dodger_ping", _tutorial_show, { prio = 1, dur = 7.5 })

func _tutorial_show() -> float:
	Game.data.collected[HINT_KEY] = true
	charge = MAX
	Snd.voice("dodger_pingFirst_1")
	var dr := _dodger()
	if dr and dr.has_method("_emote"): dr._emote("happy", 2.0)
	if Game.hud and Game.hud.has_method("toast"):
		Game.hud.toast("DODGER PING", preload("res://scripts/level/pad498/pad498.gd").words("%s: Dodger marks bots, stuns flyers and sniffs out secrets. Charges as you fight and explore." % key_word(), [key_word]), PING_COL, 7.0, "dodger")
	return 7.5

## how long Vesk has gone without getting any closer to the objective (fights and arrival reset it)
func _track_stall(dt: float, p: Vector3) -> void:
	var w = _objective()
	if preload("res://scripts/level/lost279/lost279.gd").ping_stall(self, dt, p, w): return     # lost279: held at finds, LOST? also 15 s after the lost marker
	var idx: int = Game.story.index if Game.story and "index" in Game.story else -1
	if w == null:
		stall_t = 0.0; best_d = INF; nudged = false; return
	var dist := p.distance_to(w)
	if idx != obj_idx or dist < 9.0:
		obj_idx = idx; best_d = dist; stall_t = 0.0; nudged = false; return
	if dist < best_d - 4.0:
		best_d = dist; stall_t = 0.0; nudged = false
	else:
		stall_t += dt
	if stall_t > STALL_T and charge >= MAX and not nudged:
		nudged = true
		if Game.hud and Game.hud.has_method("toast"):
			Teach.request("lost", func(): Game.hud.toast("LOST?", preload("res://scripts/level/pad498/pad498.gd").words("%s: Dodger Ping shows the way." % key_word(), [key_word]), PING_COL, 4.0, "dodger"), { prio = 2, ttl = 15.0, dur = 4.5, persist = false })

func _objective() -> Variant:
	if Game.hud and Game.hud.has_method("_objective_world"): return Game.hud._objective_world()
	return null

# ---------------------------------------------------------------- the ping
func try_ping() -> bool:
	if not is_unlocked() or Game.input_locked: return false
	if charge < MAX:
		deny_t = 0.4
		Snd.play("ammo_empty", -12, 0.05)
		return false
	_ping()
	return true

func _ping() -> void:
	charge = 0.0; was_full = false; use_pop = 1.0; uses += 1
	var pl: Node3D = Game.player
	var o := pl.global_position + Vector3(0, 1.2, 0)
	var yaw: float = pl.get("face_yaw") if pl.get("face_yaw") != null else 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var dr := _dodger()
	var drone := _drone()
	var from := drone.global_position if drone else o
	# Dodger zips out in front, spins and pings
	if dr and dr.has_method("ping_zip"): dr.ping_zip(o + fwd * 1.6 + Vector3(0, 1.1, 0), 0.75)
	if dr and dr.has_method("_emote"): dr._emote("surprised", 0.5)
	if drone:
		var tw := drone.create_tween()
		tw.tween_property(drone, "rotation:y", drone.rotation.y + TAU, 0.45).set_trans(Tween.TRANS_BACK)
		tw.tween_callback(func(): if dr and dr.has_method("_emote"): dr._emote("smug", 1.4))
	Snd.at("dodger_ping", from, -2, 0.03)
	FX.ring(from, PING_COL, 0.6)
	FX.sparks(from, PING_COL, 10, 4.0)
	_pulse(o)
	# bots: mark, stun the small flyers, startle the rest
	var marked := 0
	var stunned := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or not (b is Node3D) or b.get("dead") == true or b.is_in_group("boss"): continue
		var bp: Vector3 = (b as Node3D).global_position
		var dist := bp.distance_to(o)
		if dist > RADIUS: continue
		var st := false
		if dist <= STUN_R: st = _stun(b, o)
		if st: stunned += 1
		marks.append({ node = b, t = MARK_T + dist * 0.02, stun = STUN_SECS if st else 0.0, born = dist / 40.0 })
		marked += 1
	# hidden things
	var finds := _reveal(o)
	# lost? a trail to the objective
	var trailed := false
	if stall_t >= STALL_T or W495.wants_trail(self) or _args.has("--ping-trail") or R245.trail_ok(): trailed = _lay_trail(pl.global_position)   # roam245: free roam, to what's left
	# Dodger's line
	if not (Snd.voice_player and Snd.voice_player.playing):
		if trailed and not R245.level_done(): Snd.voice("dodger_pingTrail_1")   # (roam245: "going in circles" is for the story trail)
		elif finds > 0: Snd.voice("dodger_pingFind_%d" % (randi() % 2 + 1))
		elif not F1011.quiet_ping(marked) and (randf() < 0.5 or uses == 1): Snd.voice("dodger_ping_%d" % (randi() % 3 + 1))
	if Game.hud and Game.hud.has_method("toast_small"):
		var bits := []
		if marked > 0: bits.append("%d BOT%s MARKED" % [marked, "" if marked == 1 else "S"])
		if stunned > 0: bits.append("%d STUNNED" % stunned)
		if finds > 0: bits.append("%d FIND%s" % [finds, "" if finds == 1 else "S"])
		if bits.is_empty() and not trailed: bits.append_array(F1011.places(get_tree(), o, REVEAL_R))     # f1011: the pins that are no finds
		if trailed: bits.append("FOLLOW THE DOTS")
		# in a boss fight the boss kit shows its own weak-point text, so skip the empty "all quiet" toast
		if not (bits.is_empty() and not get_tree().get_nodes_in_group("boss").is_empty()):
			Game.hud.toast_small("PING!  " + ("  ·  ".join(bits) if not bits.is_empty() else "ALL QUIET"), PING_COL)

## a small flyer seizes up for a moment: drops its aim, wobbles, sinks a little
func _stun(b: Node, o: Vector3) -> bool:
	if b.has_method("ping_stun"):
		b.ping_stun(STUN_SECS); return true
	if "wobble" in b and "fire_t" in b:   # Tin Hornet
		b.stun = maxf(float(b.stun), STUN_SECS)
		b.fire_t = maxf(float(b.fire_t), STUN_SECS + 1.2)
		b.wobble = 1.0
		if b.get("aiming") == true:
			b.aiming = false
			var al = b.get("aim_line")
			if al is Node3D: al.visible = false
			if b.has_meta("lock_click"): b.remove_meta("lock_click")
		if "velocity" in b: b.velocity = b.velocity * 0.3 + Vector3(0, -2.5, 0)
		if "pop" in b: b.pop = maxf(float(b.pop), 0.7)
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position
		FX.sparks(c, PING_COL, 8, 3.0)
		return true
	# ground bots just flinch
	if b.has_method("can_startle") and b.has_method("_startle") and b.can_startle() and b.get("startle_cd") is float and float(b.startle_cd) <= 0.0:
		var away: Vector3 = (b as Node3D).global_position - o; away.y = 0
		b._startle(away.normalized() if away.length() > 0.05 else Vector3.FORWARD, 0.35)
		b.startle_cd = 1.5
	return false

const MAX_PINS := 14
func _reveal(o: Vector3) -> int:
	var n := 0
	var col := get_parent().get_node_or_null("Collectibles")
	if col and "items" in col:
		for it in col.items:
			var node = it.get("node")
			if is_instance_valid(node) and node is Node3D and node.is_inside_tree():
				n += _add_reveal(node.global_position, it.get("kind", "washer"), Color(1.0, 0.82, 0.3) if it.get("kind") != "page" else Color(1.0, 0.55, 0.78), o)
	for c in get_tree().get_nodes_in_group("crate"):
		if c is Node3D and c.get("dead") != true and not c.is_in_group("hazard") and not c.has_meta("no_ping"): n += _add_reveal(c.global_position + Vector3(0, 0.8, 0), "sprocket", Color(1.0, 0.78, 0.35), o, false)
	var sec = Game.level.get_node_or_null("Secrets") if Game.level else null
	if sec and "caches" in sec:
		for c in sec.caches:
			if not c.get("open", true): n += _add_reveal(c.pos + Vector3(0, 0.6, 0), "star", Color(1.0, 0.85, 0.4), o)
	for x in get_tree().get_nodes_in_group("ping_reveal"):
		if x is Node3D and x.is_visible_in_tree() and x.get("dead") != true: n += _add_reveal(x.global_position, String(x.get_meta("ping_icon", "star")), PING_COL, o, F1011.counts(x))
	# keep the nearest pins only, so a crowded spot can't push close finds off the list
	if reveals.size() > MAX_PINS:
		reveals.sort_custom(func(a, b): return R495.pin_order(a, o) < R495.pin_order(b, o))   # roam495: by distance; in free roam crates come last
		reveals.resize(MAX_PINS)
	return n

## returns 1 if it counts as a find (crates show, but only treasure counts for Dodger's line)
func _add_reveal(p: Vector3, icon: String, c: Color, o: Vector3, counts := true) -> int:
	if p.distance_to(o) > REVEAL_R: return 0
	reveals.append({ pos = p, icon = icon, col = c, t = REVEAL_T, born = p.distance_to(o) / 40.0 })
	FX.sparks(p, PING_COL, 6, 2.5)
	return 1 if counts else 0

# ---------------------------------------------------------------- trail to the objective
func _lay_trail(from: Vector3, to_in := Vector3.INF, route_in: Variant = null) -> bool:
	var to: Vector3 = to_in
	if to_in == Vector3.INF:
		var w = _objective() if not R245.level_done() else R245.find_target(from)   # roam245: after the level, the nearest find
		if w == null or trail.is_empty(): return false
		to = w
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var dist := flat.length()
	if dist < 6.0 and not W496.hard(from, to): return false      # way496: not when it is high over his head
	var dir := flat / maxf(dist, 0.01)
	var space := Game.player.get_world_3d().direct_space_state
	var y := from.y
	trail_n = 0
	var route = route_in
	if to_in == Vector3.INF:
		route = P273.dots(from, to, TRAIL_DOTS, 2.2, 2.4)   # ping273: dots along the real route (null: the straight line below)
		if route is String:      # the search runs on a worker thread: the dots come when it is done (_poll_route)
			pend = { from = from, to = to, t = 0.0 }
			return true
		pend = {}
	for i in TRAIL_DOTS:
		var d := 2.2 + i * 2.4
		var p := from + dir * d
		if route != null:
			if i >= route.size(): break
			p = route[i]; y = p.y
		else:
			if d > dist - 2.0: break
			p.y = y
			# sit on the floor below when there is one (keep the last height over gaps), rising toward the target
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 8.0, 0), 1)
			q.exclude = [Game.player.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty(): y = (hit.position as Vector3).y
			# marker369: on the straight line (no route: phone, or none found) a dot over a gap with no floor under it, or
			# one that would sit inside a wall or a tall prop (the ray starts inside it and finds the floor beneath), is left out
			if M369.ON and (hit.is_empty() or M369.solid(space, Vector3(p.x, y + 0.35, p.z), 0.2, q.exclude)): continue
		var m: MeshInstance3D = trail[trail_n]
		m.global_position = Vector3(p.x, y + 0.35, p.z)
		m.scale = Vector3.ONE * 0.01
		m.visible = true
		m.set_meta("delay", i * 0.09)
		trail_n += 1
	for i in range(trail_n, trail.size()): trail[i].visible = false
	if trail_n == 0: return false
	trail_t = TRAIL_T
	# Dodger leads the way along it for a moment
	var dr := _dodger()
	if dr and dr.has_method("ping_zip"):
		var lead: Vector3 = trail[mini(3, trail_n - 1)].global_position + Vector3(0, 1.2, 0)
		var wd: WeakRef = weakref(dr)     # fix165: weak, a lambda capturing a freed node errors when it is called
		get_tree().create_timer(0.8, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): var d = wd.get_ref(); if d != null: d.ping_zip(lead, 1.4))
	stall_t = 0.0; nudged = false
	return true

## ping273: the route search finished (or took too long / found nothing): lay the dots (the straight line when there is no route)
func _poll_route(dt: float) -> void:
	pend.t += dt
	var r = P273.dots(pend.from, pend.to, TRAIL_DOTS, 2.2, 2.4)
	if r is String and pend.t < 6.0: return
	var pd := pend
	pend = {}
	_lay_trail(pd.from, pd.to, null if r is String else r)

# ---------------------------------------------------------------- visuals
func _build_visuals() -> void:
	var rm := TorusMesh.new(); rm.inner_radius = 0.96; rm.outer_radius = 1.0; rm.rings = 48; rm.ring_segments = 4
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(PING_COL.r, PING_COL.g, PING_COL.b, 0.9); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var mi := MeshInstance3D.new(); mi.mesh = rm; mi.material_override = mat; mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		preload("res://scripts/level/marker369/marker369.gd").per_frame(mi)   # marker369: tweened per drawn frame
		add_child(mi); rings.append(mi)
	var dm := SphereMesh.new(); dm.radius = 0.2; dm.height = 0.4; dm.radial_segments = 10; dm.rings = 5
	var dmat := StandardMaterial3D.new(); dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = PING_COL * 1.6
	for i in TRAIL_DOTS:
		var mi := MeshInstance3D.new(); mi.mesh = dm; mi.material_override = dmat; mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		preload("res://scripts/level/marker369/marker369.gd").per_frame(mi)   # marker369: popped per drawn frame, re-placed per trail
		add_child(mi); trail.append(mi)
	# screen overlay (brackets, pins, the charge pip) rides on the HUD layer, so it hides with the HUD
	ui = Control.new(); ui.name = "DodgerPingUI"; ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.draw.connect(_draw_ui)
	if Game.hud:
		Game.hud.add_child(ui)
	else:
		var l := CanvasLayer.new(); add_child(l); l.add_child(ui)

## two radar rings sweep out from Vesk to the ping radius
func _pulse(o: Vector3) -> void:
	for i in rings.size():
		var mi: MeshInstance3D = rings[i]
		var tw0 = mi.get_meta("tw") if mi.has_meta("tw") else null
		if tw0 is Tween and tw0.is_valid(): tw0.kill()
		mi.global_position = o - Vector3(0, 0.4 + i * 0.3, 0)
		mi.scale = Vector3(0.5, 1, 0.5); mi.transparency = 0.0; mi.visible = true
		var tw := mi.create_tween()
		mi.set_meta("tw", tw)
		tw.tween_interval(i * 0.14)
		tw.tween_property(mi, "scale", Vector3(RADIUS, 1.0, RADIUS), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mi, "transparency", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): mi.visible = false)

func _tick_fx(dt: float) -> void:
	deny_t = maxf(0.0, deny_t - dt)
	ready_pop = maxf(0.0, ready_pop - dt * 2.0)
	use_pop = maxf(0.0, use_pop - dt * 2.5)
	for m in marks:
		m.t -= dt; m.born -= dt; m.stun -= dt
	marks = marks.filter(func(m): return m.t > 0.0 and is_instance_valid(m.node) and m.node.get("dead") != true)
	for r in ([] if preload("res://scripts/level/scaled453/scaled453.gd").hold_pins(get_tree()) else reveals):   # scaled453: find pins wait out the Crane Bot's fall
		r.t -= dt; r.born -= dt
	reveals = reveals.filter(func(r): return r.t > 0.0)
	if trail_t > 0.0:
		trail_t -= dt
		var age := TRAIL_T - trail_t
		for i in trail_n:
			var m: MeshInstance3D = trail[i]
			var k := clampf((age - float(m.get_meta("delay", 0.0))) / 0.25, 0.0, 1.0)
			var out := clampf(trail_t / 0.6, 0.0, 1.0)
			# springy pop-in, then a wave of brightness running toward the objective
			var wave := 0.75 + 0.45 * maxf(0.0, sin(age * 5.0 - i * 0.7))
			var s := (1.0 + 0.25 * sin(k * PI)) * k * out * wave
			m.scale = Vector3.ONE * maxf(s, 0.01)
		if trail_t <= 0.0:
			for m in trail: m.visible = false
	var target := 1.0 if unlocked and not Game.input_locked else 0.0
	pip_a = move_toward(pip_a, target, dt * 3.0)
	if ui: preload("res://scripts/level/hudrest510/hudrest510.gd").ping(self)

func _draw_ui() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and not Game.input_locked:
		for m in marks: _draw_mark(cam, m)
		if preload("res://scripts/level/scaled453/scaled453.gd").hold_pins(get_tree()): pass   # scaled453: no find pins over the falling crane
		elif M369.ON:
			var lay := _pin_layout(cam)
			lay.reverse()      # the far (tucked) pins first, under the near ones
			for e in lay: _draw_reveal(cam, e[0], e[2])
		else:
			for r in reveals: _draw_reveal(cam, r)
	if pip_a > 0.01 and not preload("res://scripts/level/hudrest510/hudrest510.gd").ON: _draw_pip()      # (else in parts: hudrest510)

## lime corner brackets round a marked bot (stars circle a stunned one)
func _draw_mark(cam: Camera3D, m: Dictionary) -> void:
	if m.born > 0.0: return
	var b: Node3D = m.node
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.8, 0)
	c = preload("res://scripts/level/marker369/marker369.gd").at(b, c)   # marker369: on the bot as drawn, not its last tick
	if cam.is_position_behind(c): return
	var sp := cam.unproject_position(c)
	if not _on_screen(sp): return
	var d := cam.global_position.distance_to(c)
	var a := clampf(m.t / 0.8, 0.0, 1.0)
	var pop := clampf(-m.born / 0.25, 0.0, 1.0)
	var s := clampf(700.0 / maxf(d, 1.0), 20.0, 70.0) * (1.6 - 0.6 * pop)
	var arm := s * 0.45
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = sp + q * s
		var pts := PackedVector2Array([corner - Vector2(q.x * arm, 0), corner, corner - Vector2(0, q.y * arm)])
		ui.draw_polyline(pts, Color(HD.INK, 0.8 * a), 7.0, true)
		ui.draw_polyline(pts, Color(PING_COL, a), 3.5, true)
	if m.stun > 0.0:
		for i in 3:
			var ang := t * 5.0 + TAU * i / 3.0
			HD.icon(ui, "star", sp + Vector2(cos(ang) * s * 0.7, -s * 0.95 + sin(ang) * s * 0.2), 7.0, Color(1, 0.95, 0.5), a)

## a projected point near enough the screen to draw at. A point just off the camera's side projects to huge
## coordinates, where the icon polygons fail to triangulate (an engine error each frame).
func _on_screen(sp: Vector2) -> bool:
	return ui.get_viewport_rect().grow(300.0).has_point(sp)

const M369 := preload("res://scripts/level/marker369/marker369.gd")
## marker369: where each find pin lands on screen, nearest first. A pin that would sit mostly on top of a nearer one (crates
## stacked in a corner, a washer behind a crate) is tucked: drawn smaller and fainter, without its pulse ring and distance,
## so the nearer pin stays readable instead of a pile of overlapping diamonds and numbers. [reveal, rect, tucked]
func _pin_layout(cam: Camera3D) -> Array:
	var outl := []
	var placed: Array = []
	var cp := cam.global_position
	var list := reveals.filter(func(r): return r.born <= 0.0 and not cam.is_position_behind(r.pos))
	list.sort_custom(func(a, b): return (a.pos as Vector3).distance_squared_to(cp) < (b.pos as Vector3).distance_squared_to(cp))
	for r in list:
		var sp := cam.unproject_position(r.pos)
		if not _on_screen(sp): continue
		var rc := _pin_rect(sp)
		var tucked := false
		for q: Rect2 in placed:
			if rc.intersection(q).get_area() > 0.25 * rc.get_area(): tucked = true; break
		if not tucked: placed.append(rc)
		outl.append([r, rc, tucked])
	return outl

## the screen box of a full pin drawn for a point at `sp` (diamond above the point, distance under it)
func _pin_rect(sp: Vector2) -> Rect2:
	return Rect2(sp + Vector2(-22, -46), Vector2(44, 70))

## a small pin with the find's icon and its distance
func _draw_reveal(cam: Camera3D, r: Dictionary, tucked := false) -> void:
	if r.born > 0.0 or cam.is_position_behind(r.pos): return
	var sp := cam.unproject_position(r.pos)
	if not _on_screen(sp): return
	var a := clampf(r.t / 0.8, 0.0, 1.0)
	var pop := clampf(-r.born / 0.3, 0.0, 1.0)
	var yields := preload("res://scripts/level/i674/i674.gd").pin_yields(sp, ui.get_viewport_rect().size)      # i674: small and faint over the middle of a fight
	if yields: tucked = true; a *= 0.6
	var k := 0.6 + 0.4 * pop + 0.25 * sin(pop * PI)
	if tucked: k *= 0.6; a *= 0.7
	var p := sp + Vector2(0, (-26 if not tucked else -16) + sin(t * 3.0) * 3.0)
	var pulse := fposmod(t * 1.2, 1.0)
	if not tucked: ui.draw_arc(sp, 10 + pulse * 22, 0, TAU, 24, Color(PING_COL, 0.6 * (1.0 - pulse) * a), 2.5, true)
	var dia := PackedVector2Array([p + Vector2(0, -20) * k, p + Vector2(17, 0) * k, p + Vector2(0, 20) * k, p + Vector2(-17, 0) * k])
	ui.draw_colored_polygon(dia, Color(HD.INK, 0.92 * a))
	ui.draw_polyline(HD._closed(dia), Color(PING_COL, a), 2.5, true)
	HD.icon(ui, r.icon, p, 9.0 * k, r.col, a)
	if tucked: return
	var txt := "%d m" % int(round(cam.global_position.distance_to(r.pos)))
	HD.text(ui, font, p + Vector2(0, 38 * k), txt, A497.fs(15), Color(0.9, 1, 0.8), 1, 4, a)

## where the ping meter sits (screen)
func pip_rect() -> Rect2:
	if not A497.big(): return Rect2(232, 140, 188, 32)
	var o: Control = Game.hud.objective
	return Rect2(Vector2(232, o.offset_top + 46.0 * o.scale.y + 6.0), Vector2(188, 32) * A497.PIP)

## the charge pip: under the jet / dash strip, clear of the REPAIR chip and the objective panel
## `part` (hudrest510): 0 = all of it, 1 = the panel, 2 = the glow over it, 3 = the rest
func _draw_pip(ci: CanvasItem = ui, part := 0) -> void:
	var a := pip_a
	var full := charge >= MAX
	var shake := Vector2(sin(t * 70.0) * 4.0 * deny_t / 0.4, 0)
	var r := Rect2(Vector2(232, 140) + shake, Vector2(188, 32))
	var big := A497.big()         # a11y497: the meter hangs under the (lower) objective chip and grows
	var xo := Vector2.ZERO
	var xk := 1.0
	if big: xo = pip_rect().position; xk = A497.PIP; r.position = shake; ci.draw_set_transform(xo, 0.0, Vector2(xk, xk))
	var acc := PING_COL if full else Color(0.55, 0.68, 0.5)
	var glow := (0.5 + 0.5 * sin(t * 5.0)) if full else 0.0
	if part < 2: HD.panel(ci, r, acc, 10, -0.2, a)
	if full and (part == 0 or part == 2): ci.draw_colored_polygon(HD.rrect(r.grow(3.0 + glow * 2.0), 12, -0.2), Color(PING_COL, 0.12 * glow * a))
	if part == 1 or part == 2: return
	var bs := 1.0 + ready_pop * 0.5 + use_pop * 0.3
	var ic := r.position + Vector2(22, 16)
	HD.badge(ci, ic, 15 * bs, acc, a)
	HD.icon(ci, "dodger", ic + Vector2(0, 1), 10 * bs, acc, a)
	if full:
		HD.text(ci, font, r.position + Vector2(44, 23), "PING READY", 15, PING_COL.lightened(0.3), 0, 4, a)
		if not Device.touch():
			ci.draw_set_transform(xo + (r.position + Vector2(r.size.x - 20, 16)) * xk, 0.0, Vector2(0.72, 0.72) * xk * A497.v(1.0, 1.06))
			HD.keycap(ci, Vector2.ZERO, key_name(), Game.player != null and Game.player.get("using_pad") == true, a)
			ci.draw_set_transform(Vector2.ZERO)
		if big: ci.draw_set_transform(Vector2.ZERO)
		return
	HD.text(ci, font, r.position + Vector2(44, 23), "PING", 15, acc, 0, 4, a)
	# five charge cells
	var x0 := r.position.x + 92.0
	var n := 5
	var w := 16.0
	for i in n:
		var cr := Rect2(x0 + i * (w + 3.0), r.position.y + 11, w, 10)
		ci.draw_colored_polygon(HD.rrect(cr, 3, -0.3), Color(HD.SLOT, a))
		var f := clampf(frac() * n - i, 0.0, 1.0)
		if f > 0.01:
			ci.draw_colored_polygon(HD.rrect(Rect2(cr.position, Vector2(w * f, 10)), 3, -0.3), Color(acc.lightened(0.15 if f >= 1.0 else -0.1), a))
	if big: ci.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- headless test
## `--ping-test`: unlocks, checks the tutorial, input binding, marking, hornet stun, a reveal and the trail.
func _selftest() -> void:
	# self-contained: whatever save.json holds is put back untouched at the end
	var save_path := ProjectSettings.globalize_path(Game.SAVE_PATH)
	var had_save := FileAccess.file_exists(Game.SAVE_PATH)
	var save_txt := FileAccess.get_file_as_string(Game.SAVE_PATH) if had_save else ""
	while Game.player == null or Game.main == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	# skip any cutscene / wait out locks (intro, title) so input reaches the ping
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	var wait := 0.0
	while (Game.input_locked or (cs and cs.get("playing") != "")) and wait < 60.0:
		if cs and cs.get("playing") != "" and cs.has_method("_skip"): cs._skip()
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
		wait += 0.25
	if Game.input_locked: Game.input_locked = false
	var fails := []
	var dr := _dodger()
	if dr == null: print("[ping-test] FAIL no Dodger"); get_tree().quit(1); return
	if Game.combat: Game.combat.invuln = 999.0
	# before the launch it is locked
	var was_locked := not is_unlocked() if dr.state == "crashed" else true
	dr.state = "follow"
	Game.data.collected.erase(HINT_KEY)
	Game.data.completed["%s:plaza" % Game.data.level] = true    # (the teaching director holds it until the plaza is won)
	for i in 100:   # the tutorial waits ~5 s, and for a quiet moment in the voice channel
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
		if Game.data.collected.get(HINT_KEY, false): break
	if not is_unlocked(): fails.append("not unlocked after launch")
	if not Game.data.collected.get(HINT_KEY, false): fails.append("no tutorial")
	if not was_locked: fails.append("unlocked before launch")
	# binding: R and RB, no other action shares them
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_R
	var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	for a in InputMap.get_actions():
		if a == ACTION or String(a).begins_with("ui_"): continue
		if InputMap.event_is_action(ev, a, true) or InputMap.event_is_action(jb, a, true): fails.append("binding clash with " + a)
	# empty charge is refused
	charge = 10.0
	if try_ping(): fails.append("pinged without charge")
	# bots: a hornet and a roller in range
	var p: Node3D = Game.player
	var f := Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
	var h: Node3D = Game.main.spawn_bot("hornet", p.global_position + f * 9.0)
	var ro: Node3D = Game.main.spawn_bot("roller", p.global_position + f * 12.0 + Vector3(-f.z, 0, f.x) * 3.0)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.5): return
	charge = MAX
	var u0 := uses
	var e := InputEventAction.new(); e.action = ACTION; e.pressed = true; e.strength = 1.0
	Input.parse_input_event(e)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var e2 := InputEventAction.new(); e2.action = ACTION; e2.pressed = false
	Input.parse_input_event(e2)
	if uses != u0 + 1: fails.append("button press did not ping (uses %d)" % uses)
	if charge > 5.0: fails.append("charge not spent")
	var marked_h := marks.any(func(m): return m.node == h)
	var marked_r := marks.any(func(m): return m.node == ro)
	if not (marked_h and marked_r): fails.append("bots not marked (h=%s r=%s)" % [marked_h, marked_r])
	var hstun: float = h.stun if is_instance_valid(h) else 0.0
	if hstun < 1.0 or (is_instance_valid(h) and h.aiming): fails.append("hornet not stunned (%.2f)" % hstun)
	print("[ping-test] marks=%d hornet stun=%.2f fire_t=%.2f" % [marks.size(), hstun, h.fire_t if is_instance_valid(h) else -1.0])
	for b in [h, ro]: if is_instance_valid(b) and b.has_method("die"): b.die(true)
	# a reveal: a test find 12 m in front of Vesk (save state may have every collectible taken)
	var probe := Node3D.new(); probe.add_to_group("ping_reveal"); probe.set_meta("ping_icon", "washer")
	Game.main.add_child(probe)
	probe.global_position = p.global_position + f * 12.0 + Vector3(0, 1.0, 0)
	reveals.clear(); charge = MAX
	try_ping()
	if not reveals.any(func(r): return (r.pos as Vector3).distance_to(probe.global_position) < 0.1): fails.append("test find not revealed")
	print("[ping-test] reveals=%d" % reveals.size())
	probe.queue_free()
	# the trail: pretend Vesk has wandered
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	fails.append_array(await _trail_test(p))
	# plaza178: the plaza Gizmart shows up as a "shop" pin from a few metres away
	var gks := get_tree().get_nodes_in_group("ping_reveal").filter(func(n): return String(n.name).begins_with("Gizmart"))
	if not _args.has("--no-plaza178"):
		if gks.is_empty(): fails.append("no Gizmart in the ping group")
		else:
			p.global_position = (gks[0] as Node3D).global_position + Vector3(4, 0.5, 0)
			reveals.clear(); charge = MAX
			try_ping()
			if not reveals.any(func(r): return r.icon == "shop"): fails.append("Gizmart not revealed by the ping")
			print("[ping-test] gizmart pins=%d" % reveals.filter(func(r): return r.icon == "shop").size())
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	# put the save back as it was (the tutorial hint and charge gains wrote it)
	if had_save:
		var fw := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		if fw: fw.store_string(save_txt)
	elif FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(save_path)
	print("[ping-test] %s %s" % ["PASS" if fails.is_empty() else "FAIL", ", ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)

## t725: the trail, on every leg of the story: Vesk stands in one zone and has wandered, the Ping has to lead to the next one.
## `--no-bots` never starts the story, so there was no objective and this check skipped itself in every run. The zone list and the
## index are set here and the story stays held: nothing is spawned, cleared or saved. `--ping-test-break` lays the trails the wrong way.
func _trail_test(p: Node3D) -> Array:
	const FR := preload("res://scripts/level/flake265/flake265.gd")
	var st = Game.story
	if st == null or Game.level == null or Game.level.zones.is_empty(): return ["no story to follow"]
	var t := 0.0
	while P273.on and P273.inst != null and not P273.inst.ready_ and t < 90.0:      # the walk map bakes after the Ping is unlocked
		if not await FR.wait(self, 0.25): return []
		t += 0.25
	if P273.on and P273.inst != null and not P273.inst.ready_: return ["the walk map was not ready in 90 s"]
	var was := [st.zones, st.index, st.active, st.is_physics_processing()]
	st.set_physics_process(false); st.zones = Game.level.zones; st.active = false
	var fails := []; var legs := 0; var short := 0
	for i in range(1, st.zones.size()):
		var a: Rect2 = st.zones[i - 1].rect
		st.index = i
		p.global_position = Vector3(a.get_center().x, float(st.zones[i - 1].get("y", 0.0)) + 0.6, a.get_center().y); p.velocity = Vector3.ZERO
		if not await FR.wait(self, 0.8): return []
		var w = _objective(); var nm := "%s -> %s" % [st.zones[i - 1].id, st.zones[i].id]
		if w == null: fails.append("%s: no objective" % nm); continue
		var from := p.global_position
		for m in trail: m.visible = false
		trail_n = 0; stall_t = STALL_T + 1.0; charge = MAX
		if _args.has("--ping-test-break"): _lay_trail(from, from * 2.0 - (w as Vector3))
		else: try_ping()
		var pw := 0.0
		while not pend.is_empty() and pw < 8.0:   # ping273: the route search runs on a worker thread
			if not await FR.frame(self): return []
			pw += get_process_delta_time()
		var dots := trail.filter(func(m): return m.visible).map(func(m): return m.global_position)
		var far := from.distance_to(w); var bad := []
		if far < 6.0:
			if not dots.is_empty(): bad.append("%d dots with the goal %.0f m away" % [dots.size(), far])
			short += 1
		else:
			legs += 1
			# t1115: dots lie 2.2, 4.6, 7.0 m out and stop 2 m short of the goal, so a straight way under 9 m has room for two
			if dots.size() < (3 if far > 9.0 else 2): bad.append("only %d dots" % dots.size())
			else:
				if from.distance_to(dots[0]) > 5.0: bad.append("starts %.1f m from him" % from.distance_to(dots[0]))
				for d: Vector3 in dots:
					if not await _floor_by(p, d): bad.append("the dot at %s hangs over nothing" % d.snapped(Vector3.ONE * 0.1))
				var gain := _way(from, w) - _way(dots[-1], w)
				if gain < 4.0: bad.append("its end is no nearer the goal (%.1f m)" % gain)
		print("[ping-test] trail %s: %s, %d dots, goal %.0f m away" % [nm, "ok" if bad.is_empty() else "BAD", dots.size(), far])
		for b in bad: fails.append("trail %s: %s" % [nm, b])
	print("[ping-test] trails: %d legs checked, %d with the goal at his feet" % [legs, short])
	if legs < 8: fails.append("only %d story legs had a trail to check" % legs)
	st.zones = was[0]; st.index = was[1]; st.active = was[2]; st.set_physics_process(was[3])
	return fails

## something to stand on within a step under the dot or beside it (a dot may sit over the slit between two ledges, or where a lift
## stops: the lift gets 25 s to come by)
func _floor_by(p: Node3D, d: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); box.size = Vector3(1.4, 1.4, 1.4)
	q.shape = box; q.transform.origin = d + Vector3.DOWN * 0.75; q.collision_mask = 1; q.exclude = [p.get_rid()]
	for k in 100:
		if not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): return true
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return false
	return false

## metres from a to b along the walk map (as the crow flies when it knows no way)
func _way(a: Vector3, b: Vector3) -> float:
	var n: int = P273.inst.node_near(a, 3, 3.0, 2.0) if P273.on and P273.inst != null else -1
	var g: int = P273.inst.node_near(b, 6, 10.0, 3.0) if n >= 0 else -1
	var path = P273.inst._route(n, g, true) if g >= 0 else null
	if not path is PackedInt32Array or path.size() < 2: return a.distance_to(b)
	var m := 0.0; var at := a
	for k in path: m += at.distance_to(P273.inst._pos(k)); at = P273.inst._pos(k)
	return m + at.distance_to(b)
