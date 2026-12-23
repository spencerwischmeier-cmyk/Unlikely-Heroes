extends Node
## foes228: a believable pre-fight life for the level 1 bots (Scrap Roller, Plated Roller, Tin Hornet, Work Crew).
##
## Until now every bot went straight for Vesk the moment it landed. Now a bot that has not noticed him yet carries on with
## its own business, then has a clear "noticed you" beat before it attacks:
##   - Rollers (and Plated Rollers) potter about on short loops around where they dropped in and stop now and then to look around.
##   - Hornets drift on a slow, wide loop around their drop point (lazier, no shooting) instead of circling Vesk at once.
##   - The Work Crew stands about near its drop point: the rollers sway on their slots, one hammers at nothing now and then,
##     and the usual crew grumble chat carries on.
##   - The beat: it turns to face Vesk, stops for a moment (0.7 s; 0.45 s if he is close), the eye flares, a "!" pops up and
##     the existing alert bark plays (roller wake, hornet buzz, crew grumble). Hornets hold their first shot for a moment
##     after it. Bots close by that see this start looking too; a bot that is hit goes straight to fighting.
## What makes a bot notice: Vesk inside its sight range (rollers 12 m, crew 11 m, hornets 16 m), a hit on it or a neighbour
## within 10 m, or 7 s of nothing. So it only ever delays an attack (level 1 stays gentle) and can never stall a wave.
## Left alone: boss fights and the Crew Chief's squad (no idle beat there), ai212 bot pathing and foes205 hit feedback
## (the hooks only replace the "want" steering while a bot is unaware; once aware nothing changes).
## Hooks are one line each in enemy_roller.gd, enemy_hornet.gd and enemy_crew.gd. Off with `--no-foes228`.
static var off: bool = OS.get_cmdline_user_args().has("--no-foes228")
const I367 := preload("res://scripts/level/idle367/idle367.gd")
const E496 := preload("res://scripts/level/eanim496/eanim496.gd")     # eanim496: one head turn in the notice beat
const Foes21 := preload("res://scripts/chars/foes21.gd")
static var inst: Node = null
static var sight_mul := 1.0     # dev stills only (foes228_shots.gd)
static var log_on: bool = OS.get_cmdline_user_args().has("--foes228-log")
const SIGHT_ROLLER := 12.0
const SIGHT_CREW := 11.0
const SIGHT_HORNET := 16.0
const MAX_WAIT := 7.0
const ALERT_R := 10.0

var skip := false        # boss fight or the Chief's squad: bots go straight in
var _scan := 0.0
var _text_t := 0.0
var n_notice := 0

func _ready() -> void:
	inst = self
	Game.bot_hit.connect(_on_hit)
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[foes228] notice beats: %d" % n_notice))

func _process(dt: float) -> void:
	_text_t -= dt
	_scan -= dt
	if _scan > 0.0: return
	_scan = 1.0
	skip = not get_tree().get_nodes_in_group("boss").is_empty()
	if not skip:
		for b in get_tree().get_nodes_in_group("bots"):
			if b.get_script() != null and String(b.get_script().resource_path).ends_with("enemy_chief.gd"): skip = true; break

func _on_hit(bot: Node, _amount: float) -> void:
	if is_instance_valid(bot) and bot is Node3D: alert_near((bot as Node3D).global_position, bot)

## Bots and crews within ALERT_R of `p` that have not noticed Vesk yet look round (a beat without the "!").
func alert_near(p: Vector3, except: Node = null) -> void:
	for n in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("crews"):
		if n == except or not is_instance_valid(n) or not n is Node3D: continue
		var pos: Vector3 = (n as Node3D).global_position
		if Vector2(pos.x - p.x, pos.z - p.z).length() > ALERT_R: continue
		if n.has_meta("f228"): (n.get_meta("f228") as Dictionary)["alerted"] = true

# ---- shared awareness ---------------------------------------------------------------------------------------------

## heap512 (phones): letters over 64 px go on glyph pages four times as big: this one "!" cost ~4 MB of heap for good, 64 px costs 1
static var SMALL512: bool = preload("res://scripts/device.gd").phone() and not OS.get_cmdline_user_args().has("--no-heap512")

static func _st(bot: Node3D) -> Dictionary:
	if bot.has_meta("f228"): return bot.get_meta("f228")
	var d := {"ph": 0, "age": 0.0, "t": 0.0, "home": bot.global_position, "alerted": false, "wp": Vector3.INF,
		"wp_t": 0.0, "look_t": 0.0, "look_a": 0.0, "work_t": randf_range(1.5, 3.5), "seed": randf() * TAU, "gate": 0.0}
	bot.set_meta("f228", d)
	return d

## 0 = has not noticed Vesk (carries on), 1 = noticing (the beat), 2 = fighting. `hit` = the bot (or its crew) is hurt.
static func phase(bot: Node3D, dt: float, sight: float, hit: bool, kind: String) -> int:
	if off or inst == null or bot.get("player") == null: return 2
	var d := _st(bot)
	var ph: int = d.ph
	if ph == 2: return 2
	if inst.skip or Game.input_locked: d.ph = 2; return 2
	var pp: Vector3 = (bot.get("player") as Node3D).global_position
	var dist := Vector2(pp.x - bot.global_position.x, pp.z - bot.global_position.z).length()
	if ph == 0:
		d.age += dt
		if hit: d.ph = 2; return 2
		var why := ""
		if dist < sight * sight_mul: why = "sight"
		elif d.alerted: why = "alert"
		elif d.age > MAX_WAIT: why = "wait"
		if why == "": return 0
		d.ph = 1
		d.t = (0.45 if dist < 8.0 else 0.7) if why == "sight" else randf_range(0.25, 0.5)
		_cue(bot, kind, why == "sight")
		if why == "sight": inst.alert_near(bot.global_position, bot)
		return 1
	d.t -= dt
	if hit or d.t <= 0.0: d.ph = 2; return 2
	return 1

static func _cue(bot: Node3D, kind: String, shout: bool) -> void:
	inst.n_notice += 1
	var c: Vector3 = bot.call("center") if bot.has_method("center") else bot.global_position + Vector3(0, 0.8, 0)
	match kind:
		"roller": Snd.at("chars_roller_wake", bot.global_position, -8, 0.12, 0.1)
		"hornet": Snd.at("hornet_buzz", bot.global_position, -5, 0.12, 0.1)
		_: Snd.at("chars_crew_grumble", c, -5, 0.15, 0.1)
	if shout:
		# the "!" rides on the bot's own head (the crew's lead roller) for its short life, game float-text style
		var host: Node3D = bot
		if kind == "crew" and not (bot.get("members") as Array).is_empty(): host = (bot.get("members") as Array)[0]
		var l := Label3D.new()
		l.text = "!"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
		l.font_size = 96; l.outline_size = 16; l.pixel_size = 0.007; l.modulate = Color(1.0, 0.82, 0.3)
		if SMALL512: l.font_size = 64; l.outline_size = 11; l.pixel_size = 0.0105   # same size on screen
		host.add_child(l)
		var top := 1.9 if kind != "hornet" else 1.1
		l.position = Vector3(0, top, 0)
		var tw := l.create_tween().set_parallel().set_ignore_time_scale(true)
		tw.tween_property(l, "position:y", top + 0.35, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
		tw.chain().tween_callback(l.queue_free)
	var pv = bot.get("pop")
	if pv != null: bot.set("pop", maxf(float(pv), 0.5))

static func _floor_ok(bot: Node3D, p: Vector3) -> bool:
	var sp := bot.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.6, 0), 1)
	var h := sp.intersect_ray(q)
	return not h.is_empty() and absf(float(h.position.y) - bot.global_position.y) < 0.7

static func _wall_free(bot: Node3D, p: Vector3) -> bool:
	var sp := bot.get_world_3d().direct_space_state
	var a := bot.global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(a, Vector3(p.x, a.y, p.z), 1)
	return sp.intersect_ray(q).is_empty()

# ---- Scrap Roller / Plated Roller --------------------------------------------------------------------------------------

## Called in the roller's chase steering. Returns true while the roller is unaware or noticing (it sets its own velocity).
static func roller(b: CharacterBody3D, dt: float) -> bool:
	var ph := phase(b, dt, SIGHT_ROLLER, b.hp < b.max_hp or b.daze > 0.0, "roller")
	if ph == 2: return false
	var d := _st(b)
	var pp: Vector3 = b.player.global_position
	var to := pp - b.global_position; to.y = 0
	var tgt := Vector2.ZERO
	var cap: Node3D = b.cap
	if ph == 1:
		# the beat: stop, turn to face Vesk, the eye flares
		tgt = Vector2.ZERO
		if cap and to.length() > 0.1: cap.rotation.y = lerp_angle(cap.rotation.y, atan2(to.x, to.z), 1.0 - exp(-14.0 * dt))
		if b.eye_mat: Game.glow(b.eye_mat, 14.0)
		b.eye_open = 1.0
	else:
		d.wp_t -= dt; d.look_t -= dt
		if d.look_t > 0.0:
			# stopped to look around
			if cap: cap.rotation.y = lerp_angle(cap.rotation.y, float(d.look_a) + sin(b.t * 2.2 + float(d.seed)) * 0.5, 1.0 - exp(-5.0 * dt))
		else:
			if d.wp == Vector3.INF or d.wp_t <= 0.0:
				d.wp_t = randf_range(2.0, 3.4)
				d.wp = Vector3.INF
				for k in 3:
					var a := randf() * TAU
					var p: Vector3 = d.home + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 3.0)
					p.y = b.global_position.y
					var mid := b.global_position.lerp(p, 0.5)
					if _floor_ok(b, p) and _floor_ok(b, mid) and _wall_free(b, p): d.wp = p; break
				if d.wp == Vector3.INF or randf() < 0.3:
					d.look_t = randf_range(1.0, 1.8); d.look_a = randf() * TAU; d.wp_t = 0.0
			if d.wp != Vector3.INF:
				var w: Vector3 = d.wp - b.global_position; w.y = 0
				if w.length() < 0.4: d.wp_t = 0.0
				else: tgt = Vector2(w.x, w.z).normalized() * b.SPEED * 0.4
	b.velocity.x = lerpf(b.velocity.x, tgt.x, 1.0 - exp(-3.0 * dt))
	b.velocity.z = lerpf(b.velocity.z, tgt.y, 1.0 - exp(-3.0 * dt))
	return true

# ---- Tin Hornet ---------------------------------------------------------------------------------------------------------

## The point a hornet circles. Unaware it is a slowly wandering spot over its drop point instead of Vesk; it also holds its
## first shot until a moment after the beat.
static func hornet(b: Node3D, pp: Vector3, dt: float) -> Vector3:
	if off or inst == null: return pp
	var d := _st(b)
	if float(b.get("spawn_t")) > 0.0: return pp
	var was: int = d.ph
	var ph := phase(b, dt, SIGHT_HORNET, b.hp < b.max_hp, "hornet")
	if ph == 2:
		if was != 2: b.fire_t = maxf(b.fire_t, 1.6)       # its first shot waits a beat after it notices
		return pp
	b.fire_t = maxf(b.fire_t, 2.6)
	if ph == 1:
		for e in b.eyes: Game.glow(e.mat as StandardMaterial3D, 16.0)
		return pp
	var h: Vector3 = d.home
	var s: float = d.seed
	return Vector3(h.x + sin(b.t * 0.21 + s) * 3.5, pp.y, h.z + cos(b.t * 0.17 + s) * 3.5)

## Steering strength: lazy while unaware, nearly still during the beat.
static func hk(b: Node3D) -> float:
	if off or not b.has_meta("f228"): return 1.0
	var ph: int = (b.get_meta("f228") as Dictionary).ph
	return 1.0 if ph == 2 else (0.15 if ph == 1 else 0.55)

## Where a hornet looks: along its drift while unaware (not at Vesk), at him otherwise.
static func hface(b: Node3D, hero_c: Vector3) -> Vector3:
	if off or not b.has_meta("f228") or (b.get_meta("f228") as Dictionary).ph != 0: return hero_c
	var v: Vector3 = b.get("velocity")
	if v.length() < 0.4: return hero_c
	return b.global_position + v

# ---- Work Crew ----------------------------------------------------------------------------------------------------------

## Called each frame of the crew's march. Returns true while the crew is unaware or noticing (it places its members itself).
static func crew(c: Node3D, lead: CharacterBody3D, dt: float) -> bool:
	if off or inst == null or c.state != "march": return false
	for m in c.members:
		if not m.landed: return false
	var hit := false
	for m in c.members:
		if m.hp < m.max_hp: hit = true
	var ph := phase(c, dt, SIGHT_CREW, hit, "crew")
	if ph == 2: return false
	var d := _st(c)
	var pp: Vector3 = c.player.global_position
	var n: int = c.members.size()
	var side := Vector3(-c.heading.z, 0, c.heading.x)
	for i in n:
		var m: CharacterBody3D = c.members[i]
		m.has_goal = true
		if ph == 1:
			m.goal = m.global_position
			var to := pp - m.global_position; to.y = 0
			m.face_dir = to.normalized() if to.length() > 0.1 else c.heading
			if m.cap and to.length() > 0.1 and not (E496.ON and Foes21.turn): m.cap.rotation.y = lerp_angle(m.cap.rotation.y, atan2(to.x, to.z), 1.0 - exp(-12.0 * dt))
		elif not I367.crew_member(c, m, (d.home as Vector3) + side * (float(i) - float(n - 1) * 0.5) * 1.7, dt):   # idle367: own busy work
			var tt: float = m.t
			m.goal = (d.home as Vector3) + side * (float(i) - float(n - 1) * 0.5) * 1.7 + c.heading * sin(tt * 0.5 + i * 2.0) * 0.5 + side * sin(tt * 0.37 + i) * 0.35
			m.speed_mul = 0.45
			m.face_dir = c.heading
	if ph == 0:
		d.work_t -= dt
		if d.work_t <= 0.0:
			d.work_t = randf_range(3.0, 5.5)
			var w: CharacterBody3D = c.members.pick_random()
			if not I367.ON and w.build_t <= 0.0 and w.shoot_t < 0.0:   # idle367: the draws above stay (same global RNG); members hammer on their own clocks
				w.build_t = 1.0
				for k in 3:
					get_tree_of(c).create_timer(0.15 + 0.3 * k, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
						if is_instance_valid(w) and not w.dead and not off:
							Snd.at("melee_hit", w.global_position + Vector3(0, 0.8, 0), -16, 0.2, 0.05)
							FX.sparks(w.global_position + w.face_dir * 0.8 + Vector3(0, 0.6, 0), Color(1, 0.8, 0.4), 3, 2.5))
	return true

static func get_tree_of(n: Node) -> SceneTree:
	return n.get_tree()
