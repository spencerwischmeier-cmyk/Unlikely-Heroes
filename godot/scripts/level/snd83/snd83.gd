extends RefCounted
## snd83 (2026-12-06): a sound pass over what the last day added (react73 awnings, life70 hauler bots / forklifts /
## welders / sky cars / blimp / gulls, life77 confetti, event78 props, look68 beacons). Each had reused SFX that did not
## fit (awning boing too loud and shrill, no motors on the bots, a whoosh for the kite, a fountain loop for the valve...),
## so 17 short mono s83_* files were generated (art/sfx_snd83.py, ElevenLabs, levelled -19..-26 LUFS like the s50_ set).
## Everything plays 3D on the World bus through Snd.at with a distance gate, a global per-sound gap and the pool's voice
## cap, so a crowd of bots cannot stack. `--no-snd83` puts every old sound back (and silences the newly voiced props).
## Helpers only; the hooks are one-liners in react73 (via ambient_emitters.play3), life48, life70_extras, life77,
## event78 and look68.

const Device := preload("res://scripts/device.gd")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-snd83")

## the s83 name first, then the old fallbacks (event78.snd takes the first that exists)
static func pre(n: String, rest: Array) -> Array:
	return ([n] + rest) if on() else rest

## play3's alias for names from before the pass: [name, db offset]. The old boing file sits at -14.5 LUFS, the new ones at -22.
static func alias(n: String, db: float) -> Array:
	if on() and n.begins_with("mk_awning_boing_") and Snd.has_sound("s83_awning_boing"): return ["s83_awning_boing", db + 7.0]
	return [n, db]

## a one-shot only when the hero is within `maxd` (cheap gate before the pool is touched); phones halve the reach
static func at(n: String, pos: Vector3, db: float, maxd: float, gap := 0.4, pitch_var := 0.06) -> bool:
	if not on() or not Snd.has_sound(n): return false
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return false
	if pl.global_position.distance_to(pos) > maxd * (0.6 if Device.phone() else 1.0): return false
	Snd.at(n, pos, db, pitch_var, gap)
	return true

## life48 hauler step: a servo burst every so often while it walks, the forklift's motor on a slower beat
static func bot(it: Dictionary, pos: Vector3, d: float, moving: bool, dt: float) -> void:
	if not moving or d > 24.0 or not on(): return
	it.s83 = it.get("s83", randf() * 0.6) - dt
	if it.s83 > 0.0: return
	if it.get("fork", false):
		it.s83 = randf_range(1.3, 1.7)
		at("s83_forklift_putt", pos + Vector3(0, 0.6, 0), -8.0, 24.0, 0.7)
	else:
		it.s83 = preload("res://scripts/level/sound495/sound495.gd").servo_wait(randf_range(0.75, 1.2))   # sound495: 45-75 ticks a minute per bot was too many
		at("s83_bot_servo", pos + Vector3(0, 0.5, 0), -8.0, 18.0, 0.35)

## life48 welder: a crackle with each spark burst
static func weld(pos: Vector3, d: float) -> void:
	if d < 20.0: at("s83_weld_sizzle", pos + Vector3(0, 0.8, 0), -7.0, 20.0, 0.6)

## life77 confetti / streamer popper
static func pop(pos: Vector3) -> void:
	at("s83_confetti_pop", pos, -8.0, 40.0, 0.9)
