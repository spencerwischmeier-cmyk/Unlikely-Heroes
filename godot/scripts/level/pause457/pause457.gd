extends RefCounted
## pause457: pausing anywhere resumes exactly. `--no-pause457` turns it off. Probe: pause457_probe.gd
## (`--pause457-probe`, report: manager/pause457).
## The probe paused in 22 states (idle, jump, dash, glide, rail, swing, lift, Dodger line, PA advert, the PA's ding,
## a line asked for under the menu, hit-stop, slow-mo, shake, rumble, sprockets flying in, a tip card, the knockout's
## fade, a story wave, a cutscene, the boss's drop, the boss fight) through the real menu (pause, progress page,
## settings page, resume) and diffed a snapshot of Vesk, combat, camera, FX, Snd, HUD, story, knockout, the PA, every
## audio player, the buses and the held input. What drifted:
##  - Time scale: open_pause sets Engine.time_scale to 1 (so the menu animates at full speed) and nothing set it back.
##    A hit-stop or a slow-mo came back for one frame at full speed (main.gd sets it again next frame); the knockout's
##    slow-mo (0.3, set once by knockout.gd) was gone for good, so its fall played on at full speed after a resume.
##    Now the time scale is put back as it was when the menu closes.
##  - One-shot sounds: Snd runs while paused (the menu's own clicks come from the same pools), so every game sound
##    already playing (an explosion's tail, the lift's clank, a pickup chime, birds, a honk) played on to its end under
##    the menu and was gone on resume. Now the sounds playing as the menu opens are held (stream_paused) and go on from
##    the same spot when it closes; the pools don't hand a held one to the menu's clicks meanwhile. A world sound asked
##    for under the menu (a timer, an always-running system) waits and starts as it closes (started3).
##  - Voice: focus213 holds the line under the menu, but a held player reads as not playing, so a line asked for
##    meanwhile cut in (subs322's read-gap silence replaced the held line, its subtitle swapped under the menu). Now
##    Snd.voice / _voice_now under the menu defer it: it is queued behind the held line (or starts on the resume), and
##    hold_voice does not cut a held line.
##  - The docks PA (panic.gd) counted its 1.6 s chime-to-line gap on a process-always timer, so it ran under the menu:
##    now game time. (plaza_life.gd's advert gap has the same timer; left for adsubs446, which rewrites that line.)
##  - audio308 un-parked a far looping emitter (a kiosk's hum) under the menu: now it waits for the resume.
## Fine already: position, velocity and move state (rail, swing, lift, glide, dash, jump), game timers, pickups in
## flight, the tip card's time, subtitles (text and time left), the music duck and low-pass, rumble (stopped while
## paused, not restarted), held keys kept and no press fired on the resume (flake277), the voice line itself. A
## cutscene refuses the pause by design (input locked).
## Shared edits: menus.open_pause / close_pause / _quit_to_title call opened / closed / dropped; Snd._free_player skips
## a held player, _play3 calls started3, voice / _voice_now call defer, hold_voice leaves a held line; panic.gd's PA
## timer; audio308's un-park.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-pause457")
## f912 (2026-12-23, `--no-f912` = before): paused with the weapon wheel open, the wheel's slow motion (0.2) was kept as the game's own
## pace. The wheel shuts under the menu, so nothing ended it: the game ran at a fifth of its speed from the resume on.
static var F912 := not OS.get_cmdline_user_args().has("--no-f912")
static var _ts := -1.0
static var _held: Array = []
static var _menu := false
static var _deferred: Array = []
static var _later: Array = []
## f820 (`--no-f820`): only a sound that comes due in the menu's first DUE seconds still belongs to the moment the game stopped at.
## Bells, gulls, horns and leaves go on being asked for (audio_director's one-shots run while paused), about eight a minute, and
## all of them started in the same frame on the resume.
const DUE := 3.0
static var F820: bool = not OS.get_cmdline_user_args().has("--no-f820")
static var _since := 0      # ms, when the menu opened

## t787: is the pause menu up? audio_director (it runs on under the menu) hangs no new looping sounds on things meanwhile
static var _t787 := not OS.get_cmdline_user_args().has("--no-t787")
static func under_menu() -> bool: return ON and _menu and _t787
static func game_time() -> bool: return ON and _t787

## menus.open_pause, before it changes anything
static func opened() -> void:
	if not ON: return
	_ts = 1.0 if F912 and Game.combat != null and Game.combat.wheel_open else Engine.time_scale
	_menu = true; _since = Time.get_ticks_msec()
	_held.clear()
	for arr in [Snd.pool, Snd.pool3]:
		for p in arr:
			if is_instance_valid(p) and p.playing and not p.stream_paused:
				p.stream_paused = true; _held.append(p)

## menus.close_pause: the time scale and the held sounds as they were
static func closed() -> void:
	if not ON: return
	if _ts >= 0.0: Engine.time_scale = _ts
	_ts = -1.0
	_menu = false
	for p in _held:
		if is_instance_valid(p) and p.stream_paused: p.stream_paused = false
	_held.clear()
	for p in _later:
		if is_instance_valid(p) and not p.playing: p.play()
	_later.clear()
	if not _deferred.is_empty():
		var ids := _deferred.duplicate(); _deferred.clear()
		var vp: AudioStreamPlayer = Snd.voice_player
		var line_held: bool = vp != null and vp.stream_paused and vp.stream != null
		# the line (or a hold's silence: someone else has the floor) that was on when the menu opened goes on first;
		# the deferred ones follow it, in order
		for i in range(ids.size() - 1, -1 if line_held else 0, -1): Snd.voice_queue.push_front(ids[i])
		if not line_held: Snd._voice_now(ids[0])

## menus._quit_to_title: the held sounds go (the scene is rebuilt)
static func dropped() -> void:
	for p in _held: if is_instance_valid(p): p.stop()
	_held.clear(); _later.clear(); _ts = -1.0; _menu = false; _deferred.clear()

## Snd._voice_now: a line due while the menu is up (a queued line after a hold that ran out on the clock, a timer's
## line) waits and starts when the menu closes, instead of starting under it (its subtitle replaced the one on screen)
static func defer(id: String) -> bool:
	if not ON or not _menu: return false
	_deferred.append(id)
	return true

## Snd._play3: a world sound started while the menu is up (a timer, a system that runs while paused) starts held
## and plays when the menu closes, like the ones that were already playing
static func started3(p: AudioStreamPlayer3D) -> void:
	if not ON or not _menu or not p.playing: return
	# (stream_paused set on the frame of play() is cleared again when the engine sets the playback up a frame later,
	# audio308's note: so it is stopped and started from its top as the menu closes)
	p.stop()
	if F820 and Time.get_ticks_msec() - _since > int(DUE * 1000.0): return
	_later.append(p)

## Snd._free_player: a sound held under the menu is not free
static func held(p: Object) -> bool:
	return (not _held.is_empty() and _held.has(p)) or (not _later.is_empty() and _later.has(p))
