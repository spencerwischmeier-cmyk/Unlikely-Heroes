extends RefCounted
## Hit reactions for Grudd Works bots, shared by every enemy (enemy.gd calls in; `--no-hit-react` turns
## all of it off and leaves the older lean/pop/stagger).
##   on_hit()   directional flinch: the model is shoved back along the hit, squashes and twists if the hit
##              was off-centre, all scaled by how hard the hit was. Light hits jolt a bot for a beat;
##              heavy ones (wrench swings, charged shots, slams) stagger it, hop it back and shove it.
##              A light hit never shoves a ground bot off a ledge; a heavy one can, and then it tumbles,
##              flails and breaks up below (it still counts as a kill and its sprockets drop at the edge).
##   Wear       no health bars: as a bot gets low a panel pops off and one hangs loose and rattles, then it
##              shudders, sparks and its eyes flicker (smoke wisps come from enemy.gd's _wear()).
##   death()    a few ways to go per type (pop apart, topple over, spin out, get launched by a heavy blow,
##              sputter down for hover bots), never the same one twice in a row for a type.
## Sound (hr_*, art/sfx_new_features2.py; `--no-new-sfx2` puts back the older placeholders): a clank when the
## panel pops off, a quiet sputter-and-crackle with the battered shudder (one at a time across all bots, near
## the camera only), a sound per death (topple thud, spin-out whir, pop-apart burst, launch whoosh, a hover
## bot's engine cutting out) and a falling whistle-wail when a bot goes over a ledge. Variants never repeat
## back to back (Snd.pick) and the pitch varies a little.
## Cost: no new materials (the loose panel uses the bot's own paint and one shared mesh), death tweens on
## the bot itself, debris and sparks from the pooled FX/ScrapBurst; phones skip the in-between sparks.

const Device := preload("res://scripts/device.gd")
const ScrapBurst := preload("res://scripts/chars/scrap_burst.gd")
const E122 := preload("res://scripts/chars/enemy122.gd")
const E495 := preload("res://scripts/level/eanim495/eanim495.gd")   # eanim495: a bot shot in mid-air keeps falling
const HEAVY := 1.8                 # at or above this a hit counts as heavy (wrench 2+, charged shots, slams)

static var off: bool = OS.get_cmdline_user_args().has("--no-hit-react")
static var _phone: bool = Device.tier() == "phone"
static var _last := {}             # kind -> last death variant (no identical repeats back to back)
static var _panel_mesh: Mesh

## 0.2 (a scatter pellet) .. 1.2 (a big charged shot), divided by how heavy the bot is.
static func power(bot: Node, amount: float) -> float:
	return clampf(amount / 3.0, 0.2, 1.2) / float(bot.react_mass)

static func on_hit(bot: Node, amount: float, point: Vector3, push: Vector3) -> void:
	var p := power(bot, amount)
	var heavy: bool = amount >= HEAVY and bot.react_mass < 2.0
	# the body jolts back along the hit and springs home; light hits squash less than heavy ones
	bot.flinch_v += push * (1.4 + 2.6 * p)
	bot.pop = 0.4 + 0.6 * minf(p, 1.0)
	# an off-centre hit twists it round a little
	var off_c: Vector3 = point - bot.center(); off_c.y = 0
	var side := push.cross(off_c).y
	bot.twist_v += clampf(side * 6.0, -1.0, 1.0) * (2.0 + 4.0 * p) + randf_range(-0.6, 0.6) * p
	if bot.loose: bot.loose_v += randf_range(5.0, 9.0) * (1.0 if randf() < 0.5 else -1.0) * (0.5 + p)
	if not bot.flier and bot.react_mass < 2.0 and bot.is_on_floor():
		if heavy:
			# stagger: a hop back, a longer stun, and a shove that can carry it over an edge
			bot.velocity += push * (1.0 + 1.2 * p) + Vector3(0, 1.6 + 1.0 * p, 0)
			bot.stun = maxf(bot.stun, 0.3 + 0.05 * p)
			bot.knocked_t = 1.8
			bot.ledge_pos = bot.global_position
		elif not _floor_at(bot, bot.global_position + push * 1.1):
			# light hits never shove a bot off a ledge: it teeters instead (the floor ray only for light hits)
			bot.velocity.x *= 0.2; bot.velocity.z *= 0.2
			bot.twist_v += 3.0
	elif heavy:
		bot.stun = maxf(bot.stun, 0.3)
		bot.velocity += push * 1.5
	_wear_stage(bot, push)

## Damage stages from health left (no bars): 1 under two thirds, 2 under a third.
static func _wear_stage(bot: Node, push: Vector3) -> void:
	if bot.react_mass >= 2.0 or bot.hp <= 0.0: return
	var f: float = bot.hp / bot.max_hp
	var st := 2 if f <= 0.34 else (1 if f <= 0.67 else 0)
	if st <= bot.wear_stage: return
	var c: Vector3 = bot.center()
	if bot.wear_stage < 1:
		# a panel pops off, and another is left hanging by a corner
		_snd("hr_panel_pop", "chars_bot_break", c, -5.0, -14.0, 0.12, 0.08)
		ScrapBurst.burst(bot.get_parent(), c + push * 0.2, 0.55 * bot.burst_scale, bot.chunk_mats, 2)
		_hang_panel(bot, push)
	if st >= 2:
		FX.sparks(c, Color(1, 0.75, 0.35), 8, 4.0)
		FX.wisp(c + Vector3(0, 0.3, 0), 0.8 * bot.burst_scale)
		bot.hic_t = 0.4
		_sputter(c)
	bot.wear_stage = st

static func _hang_panel(bot: Node, push: Vector3) -> void:
	if bot.model == null or bot.loose or bot.chunk_mats.is_empty(): return
	if _panel_mesh == null:
		var pb := BoxMesh.new(); pb.size = Vector3(0.24, 0.2, 0.035)
		_panel_mesh = preload("res://scripts/level/debris505/debris505.gd").panel(pb.size) if preload("res://scripts/level/debris505/debris505.gd").ON else pb     # debris505: a bent sheet with bolts
	var hinge := Node3D.new()
	var model: Node3D = bot.model
	# on the side the hit came from, near the top of the body
	var d := -push; d.y = 0
	d = (d.normalized() if d.length() > 0.01 else Vector3.FORWARD).rotated(Vector3.UP, randf_range(-0.7, 0.7))
	var local_c: Vector3 = model.global_transform.affine_inverse() * bot.center()
	var r: float = bot.hull_r * bot.model_scale
	hinge.position = local_c + model.global_basis.inverse() * d * r + Vector3(0, 0.12, 0)
	hinge.rotation.y = atan2(d.x, d.z)
	var mi := MeshInstance3D.new(); mi.mesh = _panel_mesh; mi.material_override = bot.chunk_mats[randi() % bot.chunk_mats.size()]
	mi.position = Vector3(0.08, -0.1, 0.02); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hinge.add_child(mi)
	model.add_child(hinge)
	bot.loose = hinge; bot.loose_a = 0.6; bot.loose_v = 4.0
	bot.break_parts.append(hinge)

## Per physics tick (from enemy.tick_common): springs, the loose panel, the low-health shudder, ledge falls.
## Returns false while the bot is at rest (springs settled, no loose panel, shudder or knock): nothing to
## do or pose then (most bots, most ticks), so enemy.gd skips pose().
static func tick(bot: Node, dt: float) -> bool:
	var fl: Vector3 = bot.flinch; var fv: Vector3 = bot.flinch_v
	var tw: float = bot.twist; var twv: float = bot.twist_v
	if bot.loose == null and bot.wear_stage < 2 and bot.shudder <= 0.0 and bot.knocked_t <= 0.0 and bot.tumble == 0.0 \
			and fl.length_squared() < 1e-8 and fv.length_squared() < 1e-6 and absf(tw) < 1e-4 and absf(twv) < 1e-3:
		if fl == Vector3.ZERO and fv == Vector3.ZERO and tw == 0.0 and twv == 0.0: return false
		bot.flinch = Vector3.ZERO; bot.flinch_v = Vector3.ZERO; bot.twist = 0.0; bot.twist_v = 0.0
		return true     # one last pose at exactly rest
	fv += (-fl * 240.0 - fv * 17.0) * dt
	fl = (fl + fv * dt).limit_length(preload("res://scripts/level/flinch403/flinch403.gd").flinch_cap())   # flinch403: stays on its collider
	bot.flinch = fl; bot.flinch_v = fv
	twv += (-tw * 150.0 - twv * 10.0) * dt
	bot.twist_v = twv
	bot.twist = clampf(tw + twv * dt, -0.7, 0.7)
	if bot.loose:
		var sp: float = Vector2(bot.velocity.x, bot.velocity.z).length()
		bot.loose_v += (-(bot.loose_a - 0.25) * 55.0 - bot.loose_v * 2.5 + sin(bot.t * 13.0) * sp * 2.0) * dt
		bot.loose_a = clampf(bot.loose_a + bot.loose_v * dt, -0.4, 1.4)
		(bot.loose as Node3D).rotation.z = bot.loose_a
	# battered: every second or two it shudders, crackles and its eyes stutter
	if bot.wear_stage >= 2:
		bot.hic_t -= dt
		if bot.hic_t <= 0.0:
			bot.hic_t = randf_range(1.2, 2.2); bot.shudder = 0.28
			if not _phone: FX.sparks(bot.center() + Vector3(0, 0.3, 0), Color(1, 0.8, 0.4), 4, 2.5)
			if randf() < 0.5: _sputter(bot.center())
	bot.shudder = maxf(0.0, bot.shudder - dt)
	bot.knocked_t = maxf(0.0, bot.knocked_t - dt)
	if bot.flier or bot.react_mass >= 2.0: return true
	if bot.is_on_floor():
		bot.tumble = 0.0
		return true
	# knocked off an edge: it tumbles and flails, then breaks up below the ledge
	if bot.knocked_t > 0.0 and bot.ledge_pos != Vector3.INF and bot.global_position.y < bot.ledge_pos.y - 1.6:
		if bot.tumble == 0.0 and not bot.has_meta("hr_fell"):
			bot.set_meta("hr_fell", true)
			Snd.at("hr_ledge_fall", bot.center(), -1.0, 0.1, 0.25)
		bot.tumble += dt * 9.0
		bot.knocked_t = maxf(bot.knocked_t, 0.5)
		if bot.global_position.y < bot.ledge_pos.y - 6.0:
			if bot.combat and bot.nuts > 0:
				bot.combat.drop_nuts(bot.ledge_pos + Vector3(0, 0.6, 0), preload("res://scripts/level/f888/f888.gd").pay(bot.nuts)); bot.nuts = 0
			bot.death_mode = "pop"
			bot.die()
	return true

## Model transform extras on top of enemy.gd's lean and squash.
static func pose(bot: Node) -> void:
	var m: Node3D = bot.model
	var sh: float = bot.shudder
	var jit := Vector3(sin(bot.t * 71.0), 0, cos(bot.t * 63.0)) * 0.035 * sh / 0.28 if sh > 0.0 else Vector3.ZERO
	m.position = (bot.global_basis.inverse() * bot.flinch) + jit
	if bot.tumble > 0.0:
		m.rotation += Vector3(bot.tumble, 0, bot.tumble * 0.6)
	m.rotation.y += bot.twist

## Eye open factor while shuddering (the eyes stutter).
static func eye_k(bot: Node) -> float:
	return 0.25 if bot.shudder > 0.14 else 1.0

## ---- Deaths ----

## Pick a death for this bot: never the one its type used last.
static func pick(bot: Node, options: Array) -> String:
	var k: String = bot.kind()
	var last: String = _last.get(k, "")
	var opts := options.filter(func(o): return o != last)
	if opts.is_empty(): opts = options
	var v: String = opts[randi() % opts.size()]
	if bot.last_hit >= 2.4 and "launch" in opts and randf() < 0.6: v = "launch"
	_last[k] = v
	return v

static func death(bot: Node) -> void:
	var opts: Array = ["pop", "sputter", "spin"] if bot.flier else ["pop", "topple", "spin"]
	if bot.last_hit >= HEAVY: opts.append("launch")
	var v: String = bot.death_mode if bot.death_mode != "" else pick(bot, opts)
	bot.set_meta(&"d407_mode", v)     # death407 logger: which death this bot got
	if v == "pop" or bot.model == null:
		# a ledge fall ends in a pop far below: its whistle already said it
		if not bot.has_meta("hr_fell"): Snd.at("hr_popapart", bot.center(), -4.0, 0.1, 0.05)
		if v == "pop" and bot.model != null and not bot.has_meta("hr_fell") and E122.pop_tell(bot):
			FX.stop(bot.kill_stop() * 0.8); return     # enemy122: a squash and swell before the burst
		bot._burst(); bot.queue_free(); return
	FX.stop(bot.kill_stop() * 0.8)
	var m: Node3D = bot.model
	var push: Vector3 = bot.last_push
	var inv: Basis = (bot.global_basis as Basis).inverse()
	var axis: Vector3 = inv * Vector3(push.z, 0, -push.x)     # tipping away from the hit, in the bot's space
	var c: Vector3 = bot.center()
	var gp: Vector3 = bot.global_position
	var r0: Vector3 = m.rotation
	var p0: Vector3 = m.position
	var dur := 0.4
	var tw: Tween = bot.create_tween().set_parallel()
	match v:
		"topple":
			dur = 0.36
			E495.fall(bot, tw, dur)
			FX.sparks(c, Color(1, 0.8, 0.4), 8, 4.0)
			Snd.at("chars_bot_break", c, -10 if not Snd.has_sound("hr_topple") else -16, 0.15, 0.05)
			if not preload("res://scripts/level/death407/death407.gd").topple(tw, m, r0, axis, dur):     # death407: lurch, then fall
				tw.tween_property(m, "rotation", r0 + axis * 1.45, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(m, "position", p0 + inv * (push * 0.35) + Vector3(0, -0.15, 0), dur)
			tw.tween_callback(func():
				FX.dust(bot.global_position, 6, 0.8)
				Snd.at("hr_topple", bot.global_position + Vector3(0, 0.4, 0), -2.0, 0.1, 0.05)).set_delay(dur - 0.02)
		"spin":
			dur = 0.46
			var dist := _clear(bot, push, 1.4)
			tw.tween_property(m, "rotation:y", r0.y + randf_range(9.0, 12.0) * (1.0 if randf() < 0.5 else -1.0), dur).set_ease(Tween.EASE_OUT)
			if E495.fall(bot, tw, dur):
				tw.tween_property(bot, "global_position:x", gp.x + push.x * dist, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(bot, "global_position:z", gp.z + push.z * dist, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				tw.tween_property(bot, "global_position", gp + push * dist, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(m, "position:y", p0.y + 0.3, dur * 0.45).set_ease(Tween.EASE_OUT)
			tw.tween_property(m, "position:y", p0.y, dur * 0.5).set_ease(Tween.EASE_IN).set_delay(dur * 0.45)
			if not _phone:
				for i in 3: tw.tween_callback(func(): FX.sparks(bot.center(), Color(1, 0.75, 0.3), 5, 4.0)).set_delay(0.08 + i * 0.12)
			_snd("hr_spinout", "chars_hornet_dive" if bot.flier else "roller_roll", c, -3.0, -8.0, 0.15, 0.05)
		"launch":
			dur = 0.42
			var dist := _clear(bot, push, 3.2)
			tw.tween_property(bot, "global_position:x", gp.x + push.x * dist, dur)
			tw.tween_property(bot, "global_position:z", gp.z + push.z * dist, dur)
			tw.tween_property(bot, "global_position:y", gp.y + 1.1, dur * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(bot, "global_position:y", gp.y + 0.1, dur * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(dur * 0.5)
			tw.tween_property(m, "rotation", r0 + axis * 6.5, dur)
			FX.sparks(c, Color(1, 0.95, 0.7), 12, 7.0)
			Snd.at("hr_launch", c, -2.0, 0.12, 0.05)
		"sputter":
			dur = 0.44
			var drop := _drop_to(bot)
			FX.smoke_trail(c, 0.7)
			_snd("hr_hornet_drop", "os_hiss", c, -3.0, -10.0, 0.12, 0.05)
			tw.tween_property(bot, "global_position:y", gp.y - drop, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(m, "rotation", r0 + axis * 0.9 + Vector3(0, 2.5, 0), dur)
			if not _phone: tw.tween_callback(func(): FX.smoke_trail(bot.center(), 0.7)).set_delay(dur * 0.5)
			tw.tween_callback(func(): FX.dust(bot.global_position, 6, 0.8)).set_delay(dur - 0.02)
	tw.chain().tween_callback(preload("res://scripts/level/o802/o802.gd").end.bind(bot))     # o802: takes its turn when several go at once

## How far the bot can slide along `dir` before a wall or the end of the floor (up to `want`).
static func _clear(bot: Node, dir: Vector3, want: float) -> float:
	var space: PhysicsDirectSpaceState3D = bot.get_world_3d().direct_space_state
	var from: Vector3 = bot.center()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (want + 0.5)); q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	var d := want
	if hit: d = maxf(0.0, from.distance_to(hit.position) - 0.6)
	if not bot.flier:
		# stop at the edge of the floor (it breaks up on the lip rather than floating out over a drop)
		var k := d
		while k > 0.2 and not _floor_at(bot, bot.global_position + dir * k): k -= 0.5
		d = maxf(0.0, k)
	return d

static func _floor_at(bot: Node, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at + Vector3(0, -2.5, 0)); q.collision_mask = 1
	return not bot.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

static func _drop_to(bot: Node) -> float:
	var p: Vector3 = bot.global_position
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -5, 0)); q.collision_mask = 1
	var hit: Dictionary = bot.get_world_3d().direct_space_state.intersect_ray(q)
	return clampf(p.y - (hit.position as Vector3).y - 0.3, 0.0, 4.0) if hit else 1.5

## ---- Sound

## n (a new hr_* set) at db_new, or the older placeholder at db_old when the new set is switched off
static func _snd(n: String, fallback: String, at: Vector3, db_new: float, db_old: float, pv: float, gap: float) -> void:
	if Snd.has_sound(n): Snd.at(n, at, db_new, pv, gap)
	else: Snd.at(fallback, at, db_old, pv, gap)

## the battered sputter: quiet, near the camera only, and never more than one every 2 s across all bots
static func _sputter(at: Vector3) -> void:
	var cam := Snd.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(at) > 26.0: return
	Snd.at("hr_sputter", at, -11.0, 0.15, 2.0)
