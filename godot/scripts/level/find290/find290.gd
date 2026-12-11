extends RefCounted
## find290 (`--no-find290` = off): the collection beat of level 1's finds (washers, pages, secret caches, side-job gold, bot-file notes),
## found with find290_probe.gd (`--find290-log`, see /mnt/project-files/manager/find290/report.md). Existing sounds, FX, toasts and lines only.
##   REPEAT   a reward card whose sub line was already shown once (LUCKY WASHER "Lucky! Trade washers...", +1 CHROME NIB "Secret stash...")
##            is shown at once as its one-line card: it used to queue behind the tip card on screen and come 1-6 s late (two washers 1.5 s apart:
##            the second card arrived after the first's 3.6 s; a cache + washer: the washer's card came 5 s after the cache).
##   STING    sting_secret (the music sting every find adds, ducking the music) plays once per 2.5 s: a cache with a washer on it, or a gold job
##            washer with its nib, had it two or three times in a row on top of washer_pickup / secret_found / nib_pickup / coin_burst.
##   VOICE    Dodger's own washer / page bark and lines61's collect exchange followed each other (two lines for one washer): when the bark
##            has the channel the exchange is dropped. (No bark when a story line is on: the line is never cut, and the find still gets
##            its chirp, hop, sparkle, card and counter.)
##   RUMBLE   a pad buzzes a little on a find (washer / page 0.25 weak, 0.10 s; cache 0.35 / 0.2, 0.18 s); there was none.
##   STAGGER  see cache_delay.
##   LOUD     the washer / page chime is 3 dB up while a fight is on (it sat under the weapon fire).
##   BOTFILE  a "BOT FILE + ..." note makes a soft tick (it was silent).
const Pad := preload("res://scripts/pad.gd")
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-find290")

static var _sting_t := -99.0
static var _bark_t := -99.0

static func _now() -> float: return Time.get_ticks_msec() / 1000.0

## audio_director: may the music sting play now (the secret_found of a cache counts as one)
static func sting_ok(note := true) -> bool:
	if not on(): return true
	var n := _now()
	if n - _sting_t < 2.5: return false
	if note: _sting_t = n
	return true

## a washer lying under a secret cache is picked up with it: its chime and card come 0.7 s after the cache's burst, not on top of it
static var _cache_t := -99.0
static func note_cache() -> void: _cache_t = _now()
static func cache_delay() -> float:
	return 0.7 if on() and _now() - _cache_t < 0.5 else 0.0

static func fight() -> bool:
	var h = Game.hud.h93 if Game.hud and "h93" in Game.hud else null
	return h != null and h.in_combat()

## collectibles: extra dB for the chime, and the pad buzz
static func chime_db(db: float) -> float:
	return db + (3.0 if on() and fight() else 0.0)

static func buzz(kind: String) -> void:
	if not on(): return
	if kind == "cache": Pad.rumble(0.35, 0.2, 0.18)
	else: Pad.rumble(0.25, 0.0, 0.10)

## lines61: drop the collect exchange when Dodger's bark already has the voice channel
static func skip_collect_line() -> bool:
	return on() and Snd.voice_player != null and Snd.voice_player.playing

## hud93: a reward card with a sub line seen before shows at once, as its one-liner (true = handled)
static func repeat_reward(title: String, sub: String, color: Color, seconds: float, icon: String) -> bool:
	if not on() or sub == "" or Game.hud == null: return false
	var key := "f290:sub:%d" % sub.hash()
	if not Game.data.collected.get(key, false):
		Game.data.collected[key] = true
		return false
	Game.hud.toast_now(title, "", color, minf(seconds, 2.4), icon)
	return true

static func botfile_tick() -> void:
	if on() and Snd.has_sound("ui_select"): Snd.play("ui_select", -12.0, 0.0, 0.0)
