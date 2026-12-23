extends Node
## music239: music handoffs (`--no-music239` = off). Measured with music239_log.gd (`--music239-log`, a player-paced
## story-auto run): every change of the adaptive music, its reason, fade and start point. Found (43 changes):
##  - FLIPS: area themes see-sawed at area edges (plaza <-> junkyard calm three times in 10 s; mast <-> yard on the
##    mast climb), and the FIGHT THEME SWAPPED MID-FIGHT when Vesk crossed an area edge (combat_a <-> combat_c four
##    times in 7 s on the mast climb: each area has its own combat track);
##  - the fight music DROPPED OUT BETWEEN WAVES (5 s with no bot within 30 m) and cut back in 10 s later (Container
##    Row, twice);
##  - after the Crew Chief the march cut back to the combat track in 0.6 s; a calm theme replaced its panic theme
##    with the ordinary 2.5 s area fade;
##  - 24 of the stingers (alert on a fight start, clear on a zone clear) landed on top of a cast line.
## (No restarts from the top on re-entry, no gaps, no overlaps: area and combat tracks already resume. The 0.8 s
## plaza theme on the plaza reveal (junk_opening.gd) is a deliberate cut on the unlock sting: left alone.)
## Fixes, existing tracks only:
##  - AREA_HOLD: a new area theme must stay wanted AREA_HOLD s before it plays (edges no longer see-saw);
##  - a fight keeps the combat track it started with until the fight ends;
##  - while the story zone's fight is still on (story active, fight zone), the combat music holds WAVE_HOLD s longer
##    before it lets go, so it carries over the gap between waves;
##  - fades: out of a boss / Crew Chief track 2.5 s, fight -> Crew Chief march 1.2 s (was 0.6), panic theme -> its calm theme 5 s, into a fight 0.9 s
##    (was 0.6: still quick, no longer a click-cut);
##  - a stinger that starts while a cast line plays is STING_UNDER dB quieter.
## Hooks (one line each): audio_director.gd _update_music (pick) and _update_combat (off_hold). The sting trim is
## done here, by watching Snd's sting player.

const AREA_HOLD := 4.0
const WAVE_HOLD := 6.0
const FIGHT_IN := 0.9
const BOSS_OUT := 2.5
const BOSS_IN := 1.2
const CALM_IN := 5.0
const STING_UNDER := 6.0

static var on := not OS.get_cmdline_user_args().has("--no-music239")
static var _want := ""
static var _want_t := 0.0
static var _want_last := 0.0   # last call that held for _want (a gap = the target went back: start over)

## t946 (`--no-t946`): the gap has to be one of play too. The director looks every 0.2 s of play, which under about 5 fps is over 0.6 s of
## real time: every look started the wait over, and the area music never changed
static var t946 := not OS.get_cmdline_user_args().has("--no-t946")
static var _play := 0.0
static var _want_play := 0.0

static func _gap() -> bool:
	return _now() - _want_last > 0.6 and (not t946 or _play - _want_play > 0.6)

static func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

## audio_director._update_music: [track, fade] to use instead of (t, fade); track == Snd.track = no change now
static func pick(d: Node, t: String, fade: float) -> Array:
	if not on: return [t, fade]
	var cur: String = Snd.track
	if preload("res://scripts/level/music496/music496.gd").hold(d, cur, t): return [cur, fade]   # music496: a short skirmish or a story beat keeps the theme
	var m497: String = preload("res://scripts/level/music497/music497.gd").swap(cur, t)   # music497: a City Run or side job
	# a fight keeps its combat track
	if cur.begins_with("combat_") and t.begins_with("combat_") and bool(d.get("combat")): return [cur, fade]
	# a new area theme has to stay wanted for a moment (both ends plain area themes)
	if cur.begins_with("area_") and t.begins_with("area_") and t.trim_suffix("_calm") != cur.trim_suffix("_calm"):
		if t != _want or _gap(): _want = t; _want_t = _now()
		_want_last = _now(); _want_play = _play
		if m497 == "hold": return [cur, fade]
		if m497 == "now" and _now() - _want_t >= 0.9: return [t, fade]
		if _now() - _want_t < AREA_HOLD or preload("res://scripts/level/music495/music495.gd").stay(): return [cur, fade]   # music495: not a theme that only just came in
	else: _want = ""
	if cur.begins_with("boss"): fade = maxf(fade, BOSS_OUT)
	elif t.begins_with("combat_") and not cur.begins_with("combat_"): fade = maxf(fade, FIGHT_IN)
	elif t.begins_with("boss") and cur.begins_with("combat_"): fade = maxf(fade, BOSS_IN)
	elif t.ends_with("_calm") and t.trim_suffix("_calm") == cur: fade = maxf(fade, CALM_IN)
	return [t, fade]

## audio_director._update_combat: extra seconds before the combat music lets go
static func off_hold(_d: Node) -> float:
	if not on: return 0.0
	var st = Game.story
	if st == null or not bool(st.get("active")) or not st.has_method("current_id"): return 0.0
	var idx := int(st.get("index"))
	var zs: Array = st.get("zones") if st.get("zones") != null else []
	if idx < 0 or idx >= zs.size(): return 0.0
	return WAVE_HOLD if String(zs[idx].get("kind", "")) == "" else 0.0

var _sting_pos := 0.0
var under := 0
func _process(dt: float) -> void:
	_play += dt
	if not on: return
	var sp: AudioStreamPlayer = Snd.sting_player
	if sp == null or not sp.playing: _sting_pos = 0.0; return
	var p := sp.get_playback_position()
	if (_sting_pos == 0.0 or p < _sting_pos - 0.05) and Snd.talking():
		sp.volume_db -= STING_UNDER; under += 1
	_sting_pos = maxf(p, 0.001)
