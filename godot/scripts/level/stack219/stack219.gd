extends Node
## stack219: story lines land on their trigger instead of 8-22 s behind it (`--no-stack219` = off, `--stack219-log`).
## Found with a player-paced run (--no-title --story-auto --no-cutscenes --flow-pace --flow-log --lines210-log),
## timing every story line against its own trigger (the zone start, or the end of the line before it in the same
## exchange). Most "late" lines were a NEW ZONE STARTING WHILE THE LAST ONE WAS STILL TALKING: the next zone's
## arrival lines queued behind the clear talk / the story beat (junkyard: "They're taking apart your fence!" 15.8 s
## after the bots were at it, behind the junk crash exchange; Cargo Docks behind the notice beat, 9.7 s; turbines,
## 4.3 s; the dish's "turn the cranks" 6.5 s into the crank fight), and a CHATTER BARK that started a moment before a
## story line took its slot (the mast climb, 3.3 s; the yard gate's clear, behind "combo!").
## Fixes:
##  - HOLD: a fight / activate (crank, switch) zone the player walks into waits (at most HOLD_CAP s) while a story or
##    mission line is playing or queued, or a story beat is talking, so its fight and its arrival lines start
##    together once the talk is done. Reach, set-piece (rides) and boss zones never wait.
##  - YIELD: a story or mission line that is queued while a chatter bark (voice176 AMBIENT) is only BARK_YIELD s
##    into its line cuts that bark (it had barely started) and plays now.
##  - FRONT: the mast's gust warning ("Whoa, wind! Get behind a baffle!") is about the wind blowing NOW: it goes to
##    the front of the queue, right after the reply to the line playing now (it waited behind the climb / pylon talk, 8-13 s, after the gust had passed).
##  - SHARD: the broadcast's last line ("One shard of a code. Nana Quill can read it. After the crane.") leaves the
##    five-line exchange (it ran 21 s after the dish, into the gate ride) and is said in the first quiet moment on
##    the Crane Yard gate ride (at the latest ahead of the gate's clear talk). In the shard cutscene (cutscenes on)
##    every line is an interrupt line, so nothing changes there.
## Lines in one exchange still follow each other about a second apart; nothing is dropped or cut short except a
## bark that had barely begun. Hooks (one line each): story.gd _physics_process (hold), snd.gd voice() (yield +
## queued).

const HOLD_CAP := 12.0
const BARK_YIELD := 1.2
const FRONT := ["sky_mast_gust_1", "sky_mast_gust_2"]
const SHARD := "sky_shard_5"
const SHARD_ZONES := ["yard_gate"]
const QUIET := 1.5

static var on := not OS.get_cmdline_user_args().has("--no-stack219")
static var log_on := OS.get_cmdline_user_args().has("--stack219-log") or OS.get_cmdline_user_args().has("--lines210-log")
static var _cur := ""            # the cast line playing now
static var _cur_t := -99.0
static var _hold_z := ""
static var _hold_t := 0.0
static var _hold_said := false
static var _shard_due := false
static var _releasing := false
static var _V176 = null

static func now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

static func _prio(id: String) -> int:
	if _V176 == null: _V176 = load("res://scripts/level/voice176/voice176.gd")
	return _V176.prio_of(id, false)

static func _beat_busy() -> bool:
	var sb: Node = Game.main.get_node_or_null("StoryBeats") if Game.main else null
	return sb != null and sb.get("busy") == true

## story / mission talk going on or due
static func talk_due() -> bool:
	if Snd.talking() and _cur != "" and _prio(_cur) <= 1: return true
	if _beat_busy(): return true
	for id in Snd.voice_queue: if _prio(String(id)) <= 1: return true
	return false

## story.gd: true = don't begin zone z yet (the player is inside it)
static func hold(z: Dictionary) -> bool:
	if not on: return false
	if preload("res://scripts/level/story495/story495.gd").hold_gate(z): return true   # story495: the OUTBOUND crates before the gate fight
	var kind: String = z.get("kind", "")
	if kind != "" and kind != "activate": return false   # (fights and crank / switch fights only: set pieces are rides)
	if Game.input_locked: return false
	if preload("res://scripts/level/open495/open495.gd").on_cue(z, _cur) and Snd.talking(): return false   # open495: the first roller lands on its cue line
	var id := String(z.get("id", ""))
	if _hold_z != id: _hold_z = id; _hold_t = now(); _hold_said = false
	var waited := now() - _hold_t
	var talk := talk_due()
	if waited < HOLD_CAP and (talk or preload("res://scripts/level/story495/story495.gd").hold(z, talk)): return true   # story495: clear talk on its way, and a breath after it
	if log_on and waited > 0.1 and not _hold_said: _hold_said = true; print("[s219] HOLD %s began after %.1f s%s" % [id, waited, " (cap)" if waited >= HOLD_CAP else ""])
	return false

## snd.gd voice(): true = play `id` now, cutting a chatter bark that had only just started
static func cut_bark(id: String) -> bool:
	if not on or _cur == "" or not Snd.talking(): return false
	if now() - _cur_t > BARK_YIELD or _prio(_cur) < 3 or _prio(id) > 1: return false
	if log_on: print("[s219] YIELD %s cut at %.1f s for %s" % [_cur, now() - _cur_t, id])
	return true

## snd.gd voice(): `id` was just queued
static func queued(id: String) -> void:
	if not on: return
	if FRONT.has(id):
		Snd.voice_queue.erase(id)
		# (after the playing line's own reply, if it is queued: "We're on the mast! ..." keeps Vesk's "Always up.")
		var k := 0
		var stem := _stem(_cur) if Snd.talking() else ""
		while k < Snd.voice_queue.size() and (FRONT.has(Snd.voice_queue[k]) or (stem != "" and _stem(Snd.voice_queue[k]) == stem)): k += 1
		Snd.voice_queue.insert(k, id)
		if log_on: print("[s219] FRONT %s" % id)
	elif id == SHARD and not _releasing:
		Snd.voice_queue.erase(id); _shard_due = true
		if log_on: print("[s219] SHARD %s moved to the gate ride's first quiet moment" % id)

static func _stem(id: String) -> String:
	var i := id.rfind("_")
	return id.substr(0, i) if i > 0 and id.substr(i + 1).is_valid_int() else id

func _ready() -> void:
	_cur = ""; _shard_due = false; _hold_z = ""
	Snd.line_started.connect(func(id, _sp, _t):
		if preload("res://scripts/level/story496/story496.gd").on_cast(id): _cur = String(id); _cur_t = now())   # story496: not a passer-by's shout or the PA
	Game.zone_cleared.connect(_on_clear)

var _quiet_t := 0.0
func _process(dt: float) -> void:
	if not _shard_due: return
	var st = Game.story
	if st == null or not st.has_method("current_id"): return
	var zid: String = st.current_id()
	var busy: bool = Game.input_locked or (Snd.voice_player != null and Snd.voice_player.playing) or not Snd.voice_queue.is_empty() or _beat_busy()
	_quiet_t = 0.0 if busy else _quiet_t + dt
	if SHARD_ZONES.has(zid) and bool(st.get("active")) and _quiet_t >= QUIET: _say_shard(false)
	elif not SHARD_ZONES.has(zid) and not ["mast"].has(zid): _say_shard(true)   # (went past: say it now)

func _on_clear(zid: String) -> void:
	if _shard_due and SHARD_ZONES.has(zid): _say_shard(true)

func _say_shard(front: bool) -> void:
	_shard_due = false
	if Game.input_locked: return
	_releasing = true
	Game.say(SHARD)
	_releasing = false
	if front and Snd.voice_queue.has(SHARD):
		Snd.voice_queue.erase(SHARD); Snd.voice_queue.push_front(SHARD)
	if log_on: print("[s219] SHARD said%s" % (" (ahead of the clear talk)" if front else " (quiet moment)"))
