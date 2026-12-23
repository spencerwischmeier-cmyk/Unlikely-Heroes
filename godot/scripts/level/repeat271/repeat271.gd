extends RefCounted
## repeat271: things a player hears or sees too often, fixed with the pools that already exist (no new lines or sounds).
## Found with the logger (repeat271_log.gd, `--repeat271-log`) over a paced story-auto run, zone fights and 10 min of
## free roam after the Crane Bot. `--no-repeat271` puts everything back as it was.
##   CURIOUS  Dodger's "curious" body beat (a head tilt with a squint) went off on every idle glance, every 2-4 s
##            while Vesk stood still or roamed: 18 in a row in the story run, 90 in free roam. The glance itself
##            stays; the tilt now rests 7-12 s between goes (dodger_life.react asks beat_ok). His flinch went off on
##            every hit Vesk took (17 within 6 s of the last in a run of fights); it now rests 3-5 s, so the first hit of
##            a burst still gets one.
##   STEP     people who start the same canned clip in the same moment (a crowd cheering a liberated area, a
##            fight making everyone cower, waves as Vesk walks by) moved in step: 3+ in view on the same frame of
##            the same wave or cower. Each person now joins a canned clip at their own point in it (phase()),
##            hooked where the clips start: panic/crowd.gd _play, life/life.gd _clip, life77 _start, life48 _clip.
##   THANKS   a liberated citizen's thank-you / cheer was a plain random pick from 5-6 lines per voice, so the same
##            line came back within a minute (lib_frog_thanks_2 twice in 9 s). Both pickers (liberation.gd,
##            life77.gd) now draw through pick_line(): never a line heard in the last 90 s while another is fresh,
##            and the least recently heard otherwise. The Crew Chief's megaphone lines (audio_space.gd) the same.
##            A panicking citizen's scream (one per voice) rests 30 s (the same goat scream 3 times within 17 s).
##   POOLS    every cast line that comes from a pool (Dodger's and Vesk's barks and fight calls, Gizmart, Mabbet:
##            the dict sections of audio/voice/script.json) goes through voice_id() in Snd.voice: a line heard in the
##            last 60 s is swapped for a sibling of its pool not heard in that time, or, when the whole pool is that
##            fresh, left unsaid (unless it is an interrupting warning). Dodger's shot ratings are one line per score,
##            so those are never swapped, only rested (the 7/10 line twice in 21 s).

static var off: bool = OS.get_cmdline_user_args().has("--no-repeat271")

## game seconds (physics ticks), so the rests hold their length on a slow machine as on a fast one
static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)

# ---------------------------------------------------------------- CURIOUS
const BEAT_REST := {"curious": Vector2(7.0, 12.0), "flinch": Vector2(3.0, 5.0)}
static var _beat_next := {}
## false: skip this body beat (it went off too recently); the caller's glance / look still happens
static func beat_ok(n: String) -> bool:
	if off or not BEAT_REST.has(n): return true
	var now := _now()
	if now < float(_beat_next.get(n, -1.0)): return false
	var r: Vector2 = BEAT_REST[n]
	_beat_next[n] = now + randf_range(r.x, r.y)
	return true

# ---------------------------------------------------------------- STEP
const CANNED := ["wave", "hop", "shout", "cower", "cheer", "look"]
## call right after ap.play(clip): a canned clip starts at a point of its own for each person
static func phase(ap: AnimationPlayer, clip: String) -> void:
	if off or ap == null or not (clip in CANNED) or not ap.has_animation(clip): return
	var ln := ap.get_animation(clip).length
	if ln <= 0.3: return
	ap.seek(randf_range(0.0, minf(0.7, ln * 0.5)), false)

# ---------------------------------------------------------------- THANKS
const LINE_WINDOW := 90.0
static var _heard := {}
## one line of `ids` for a citizen to say: not one heard in the last LINE_WINDOW s if any other is fresh, else the
## least recently heard. `fallback` is the caller's own random pick (used as is when off).
static func pick_line(ids: Array, fallback: String) -> String:
	if off: return fallback
	if ids.size() <= 1: load("res://scripts/level/l858/l858.gd").said(fallback); return fallback     # l858: the last fresh line counts as heard too
	var now := _now()
	var fresh := ids.filter(func(i): return now - float(_heard.get(i, -999.0)) >= LINE_WINDOW)
	var id: String
	if not fresh.is_empty():
		id = fallback if fresh.has(fallback) else str(fresh.pick_random())
	else:
		id = ids[0]
		for i in ids: if float(_heard.get(i, -999.0)) < float(_heard.get(id, -999.0)): id = i
	_heard[id] = now
	return id

# ---------------------------------------------------------------- POOLS
const VOICE_WINDOW := 60.0
const NO_SWAP := ["dodger_rate"]
static var _pool := {}     # line id -> its pool ("dodger_hurt"), for the dict sections of script.json
static var _pools := {}    # pool -> [line ids]

static func _load_pools() -> void:
	if not _pools.is_empty(): return
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/script.json"))
	if not (d is Dictionary): _pools["-"] = []; return
	for k in d:
		if k.begins_with("_") or not (d[k] is Dictionary): continue
		for kk in d[k]:
			var arr = d[k][kk]
			if not (arr is Array): continue
			var pool := "%s_%s" % [k, kk]
			var ids: Array = []
			for j in arr.size():
				var id := "%s_%d" % [pool, j + 1]
				ids.append(id); _pool[id] = pool
			_pools[pool] = ids

## the line Snd.voice should play for `id`: id itself, a fresher sibling from its pool, or "" (leave it unsaid)
static func voice_id(id: String, interrupt: bool) -> String:
	if off: return id
	_load_pools()
	if not _pool.has(id): return id
	var now := _now()
	if now - float(_heard.get(id, -999.0)) >= VOICE_WINDOW:
		_heard[id] = now; return id
	var pool: String = _pool[id]
	if not (pool in NO_SWAP):
		var fresh: Array = (_pools[pool] as Array).filter(func(i): return i != id and now - float(_heard.get(i, -999.0)) >= VOICE_WINDOW and Snd.has_voice(i) and not load("res://scripts/level/l1082/l1082.gd").untrue(i))     # l1082
		if not fresh.is_empty():
			var pick: String = fresh.pick_random()
			_heard[pick] = now
			return pick
	if interrupt: _heard[id] = now; return id
	return ""

## true (and starts the rest) when `id` was not let through in the last `secs` s
static func rest_ok(id: String, secs: float) -> bool:
	if off: return true
	var now := _now()
	if now - float(_heard.get(id, -999.0)) < secs: return false
	_heard[id] = now
	return true
