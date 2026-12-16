extends RefCounted
## death407: enemy deaths are satisfying and never confusing (`--no-death407` puts back the old behaviour).
## Logger and driver: death407_log.gd / death407_drive.gd (dev only).
##   on_die()   the moment a bot dies (enemy.die), before its death variant plays: its threat signs go (a roller's fuse
##              ring and fuse-red glow) and its lights go out (the eyes flicker and die in 0.16 s). Before, the eyes stayed
##              lit and a fuse ring kept filling through the whole death (up to 1 s), so a dying bot still looked armed.
##   topple()   the topple death lurches over at once (0.8 rad in the first 30% of the same 0.36 s) and then falls the
##              rest of the way, instead of easing in (it looked like a hit flinch for ~0.25 s; flinch403 caps a hit lean
##              at 0.6 rad, so past that it reads as a death).
##   drop_k()   a hornet that drops like a stone noses over faster (12/s instead of 5/s): it read as a stagger for 0.15 s.
##   spread()   death sounds of several bots dying together (a multi-kill): Snd's per-name gap kept only the first of each
##              (six rollers on one tick made the sound of one). A second, third and fourth bot's death sound (one
##              more than 0.8 m from the last) now plays 45 ms apart, 2.5 dB quieter each and pitched apart; more than three
##              extras in 0.3 s are still dropped. Only within 0.6 s of a bot dying.
##   crane_eye() the Crane Bot's eye sputters out over its 3.4 s dying throes (it was lit more and more of the time).
##   tally_ok() the zone tally card's BOTS SCRAPPED counts only bots Vesk took down (not a roller's own fuse blast, the
##              Crew Chief's squad running off, or the story clearing leftovers).
## Cost: per death a few property writes and one small tween on the eye materials; per death sound one dictionary read.
const FAM := { "chars_bot_break": true, "explode_small": true, "hr_popapart": true, "hr_topple": true, "hr_spinout": true,
	"hr_launch": true, "hr_hornet_drop": true, "chars_hornet_dive": true }
const STEP := 0.045
const DROP_DB := 2.5
const CAP := 3
static var ON: bool = not OS.get_cmdline_user_args().has("--no-death407")
static var _last := {}        # sound name -> [time s, position]
static var _extra: Array = [] # times of the extra voices played
static var _died_t := -9.0

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func on_die(bot: Node) -> void:
	if not ON: return
	_died_t = _now()
	var w = bot.get("warn")
	# err460: a roller's fuse ring frees itself on a timer, so the bot can still hold a freed ring here: test validity before `is`
	if is_instance_valid(w):
		if w is Node3D: (w as Node3D).queue_free(); bot.set("warn", null)
	elif typeof(w) == TYPE_OBJECT: bot.set("warn", null)
	var fm = bot.get("flash_mats")
	if fm is Array:
		for m in fm:
			var sm := m as StandardMaterial3D
			if sm and sm.emission.r > 0.8 and sm.emission.g < 0.35 and sm.emission_energy_multiplier > 1.0:
				sm.emission = Color(0.95, 0.4, 0.14); sm.emission_energy_multiplier = 0.3
	var eyes = bot.get("eyes")
	if not (eyes is Array) or (eyes as Array).is_empty() or not bot.is_inside_tree(): return
	var tw: Tween = bot.create_tween().set_parallel()
	for e in eyes:
		var mat := e.mat as StandardMaterial3D
		if mat == null: continue
		var en := maxf(1.0, float(e.get("energy", 4.0)))
		mat.emission_energy_multiplier = en * 0.15
		tw.tween_property(mat, "emission_energy_multiplier", preload("res://scripts/level/a11y440/a11y440.gd").death_flick(en * 0.7, en * 0.15), 0.05).set_delay(0.04)   # a11y440: reduced flashing, no flick up
		tw.tween_property(mat, "emission_energy_multiplier", 0.15, 0.07).set_delay(0.09)

## The topple tween's rotation (hit_react.death): returns false to leave the old one.
static func topple(tw: Tween, m: Node3D, r0: Vector3, axis: Vector3, dur: float) -> bool:
	if not ON: return false
	tw.tween_property(m, "rotation", r0 + axis * 0.8, dur * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "rotation", r0 + axis * 1.45, dur * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(dur * 0.3)
	return true

## The Crane Bot's eye in its dying throes (cranebot._dying, k = seconds in, 3.4 s; t its clock). It stuttered at full
## strength and was lit MORE of the time as it died (on 35% of the time at the start, 75% at the end). Now the same
## stutter thins out and dims: on ~60% at the start, ~15% by 2.5 s and dark from 3 s, so the machine visibly dies.
static func crane_eye(k: float, t: float) -> float:
	if k >= 3.0: return 0.0
	return lerpf(8.0, 1.5, clampf(k / 3.0, 0.0, 1.0)) if sin(t * preload("res://scripts/level/a11y440/a11y440.gd").eye_w(22.0)) > -0.3 + k * 0.45 else 0.0   # a11y440: reduced flashing pulses slowly

static func drop_k() -> float:
	return 12.0 if ON else 5.0

## Snd.at(): true when this call was taken over (played a little later as an extra voice of a multi-kill).
static func spread(snd: Node, n: String, pos: Vector3, db: float, pitch_var: float, gap: float) -> bool:
	if not ON or not FAM.has(n): return false
	var now := _now()
	var l = _last.get(n)
	if l == null or now - float(l[0]) >= gap or now - _died_t > 0.6:
		_last[n] = [now, pos]; return false
	if (l[1] as Vector3).distance_to(pos) < 0.8: return false
	_extra = _extra.filter(func(x): return now - float(x) < 0.3)
	if _extra.size() >= CAP: return false
	_extra.append(now)
	var k := _extra.size()
	var c: String = snd.pick(n)
	var pitch := 1.0 + randf_range(-pitch_var, pitch_var) + (0.07 if k % 2 == 1 else -0.06) * (1.0 + 0.4 * float(k - 1))
	snd.get_tree().create_timer(STEP * k, true, false, true).timeout.connect(func(): snd._play3(c, pos, db - DROP_DB * k, pitch, n))
	return true

static func tally_ok(bot: Node) -> bool:
	return not ON or not bot.has_meta(&"self_destruct")
