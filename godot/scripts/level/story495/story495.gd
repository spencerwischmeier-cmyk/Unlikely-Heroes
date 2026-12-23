extends Node
## story495: the story moments between the cutscenes get room (`--no-story495` = off, `--story495-log`).
## Found with paced story runs (tools/story495_tl.py prints the timeline). fightbeat411 starts a fight's clear talk
## 0.7 s after the clear; stack219's hold and the story beats only look at talk that is playing or queued, so both
## slipped into that 0.7 s:
##   - the next zone began first (Cargo Docks -> turbines: "Turbine switches! Whack them" came before Vesk's "Three
##     turbines. Restart them and the lift runs again");
##   - the Foreman's notice, the first time anyone says "the Foreman", started on the plaza's clear and pushed
##     its clear talk behind it; then the drum chase's shout cut the notice in half ("Foreman of what?" while running
##     from the drum).
## Fixes, existing lines only:
##   DUE     story.gd tells clear_due() that clear talk is on its way: zones with arrival lines and beats wait for it.
##   BREATH  a zone's arrival lines wait ZONE_BREATH s after anyone's line (inside stack219's cap), and a beat
##           waits BEAT_BREATH s after anyone's line and FIGHT_BREATH s after the last bot near Vesk, so a beat is
##           its own moment.
##   DRUM    before the drum chase the notice is only read to a Vesk who has slowed down near it (it takes 10 s, the
##           gangway is 2 s away). One heading straight on gets it on the way back over the plaza (y_zflow34's
##           also_at). It is not read out on the gangway or the docks (the latch reached
##           37 m past the board). If the chase starts mid-notice the rest is dropped, and the beat stays due for the way back.
##   GATE    "They're shipping Skyharbor off-world" (the OUTBOUND crates, straight ahead as Vesk comes into the Crane Yard)
##           ran in the middle of the gate fight, which began the moment he landed. The gate fight now waits for it.
##   FLOOR   a beat of subtitles (the crew bots on their break) holds the voice channel to its next voiced line: the
##           terrace glide tip used to land between "Who's broadcasting?" and "The Foreman." The tip then goes out
##           after the beat, or not at all once Vesk has left the ledge.
##   CLOSE   the pair's arrival chat and landmark banter do not start a few steps before a zone whose own lines would
##           cut the reply off; they stay due.
## Hooks (one line each): story.gd _clear, stack219.gd hold (two), story_beats.gd _quiet and talk, truth302.gd _extra,
## lines61.gd _can_start, landmark_banter.gd _busy.

const ZONE_BREATH := 1.5
const BEAT_BREATH := 2.5
const FIGHT_BREATH := 3.0
const SLOW := 3.0                      # m/s, Vesk's speed over about a second
const NEAR_BOT := 30.0
const ZONE_CLOSE := 20.0               # m, about three seconds at a run
const DRUM := "sp_drum"
const HAUL := "haul"                   # its spots are close to the swing tip and the cableway skirmish: a long wait loses it
const HAUL_BREATH := 0.8
const NOTICE := "notice"
const PLAZA_X := 27.0                   # the plaza's east edge; the board is at x 20.6
const GATE := "yard_gate"
const OUTBOUND := "outbound"
const OUT_R := 16.0
const GATE_START := 6.0                # s of quiet for the beat to begin
const GATE_CAP := 25.0
const FLOOR_HOLD := 0.6                # s, topped up ten times a second while a beat has the floor
const FLOOR_CAP := 40.0
const GLIDE_TIP := "sky_terrace_clear_1"
const GAP_FROM := Vector2(-85.0, 3.0)  # terrace tier 3, the take-off side of the glide gap (the tip is asked for there)
const GAP_FAR := 15.0

static var ON: bool = not OS.get_cmdline_user_args().has("--no-story495")
static var _log_on := OS.get_cmdline_user_args().has("--story495-log")
static var _piece_test: bool = Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--setpiece-") or String(a).begins_with("--qa"))   # (they time the gate from the moment Vesk stands in it)
static var _due_left := 0.0            # game seconds until the clear talk is queued (story.gd counts it on a scene timer)
static var _talk_t := -99.0            # somebody was talking
static var _bot_t := -99.0             # a live bot was near Vesk
static var _speed := 0.0
static var _floor_from := -1.0         # a beat of subtitles has the floor since

static var _gate_t := -1.0             # Vesk came into the gate yard
static var _gate_seen := -99.0         # and was last seen in it
static var _gate_done := false

var _tick := 0.0
var _last := Vector3.INF

static func now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

static func _say(s: String) -> void:
	if _log_on: print("[story495] ", s)

# ---------------------------------------------------------------- hooks
## story.gd _clear: this zone's clear lines are queued in `delay` seconds
static func clear_due(delay: float) -> void:
	if ON: _due_left = delay + 0.2

## stack219.hold: true = zone z, which Vesk is in, waits a little longer (stack219 keeps its cap)
static func hold(z: Dictionary, talking: bool) -> bool:
	if not ON or (z.get("enter_lines", []) as Array).is_empty(): return false
	var t := now()
	if _due_left > 0.0: return true
	if talking: _talk_t = t
	return t - _talk_t < ZONE_BREATH

## the Crane Yard gate waits while Dodger reads the OUTBOUND crates. The yard is a closed room until the gate is cut, so
## nobody can walk past the fight meanwhile. GATE_START s of quiet for the beat to begin (GATE_CAP at most), then to its end
static func hold_gate(z: Dictionary) -> bool:
	if not ON or _piece_test or String(z.get("id", "")) != GATE or z.get("kind", "") != "setpiece" or _gate_done: return false
	var sb: Node = Game.main.get_node_or_null("StoryBeats") if Game.main else null
	if sb == null: return false
	var t := now()
	var at: Vector3 = Game.level.start_pos
	if (z.rect as Rect2).has_point(Vector2(at.x, at.z)): _gate_done = true; return false     # Continue inside the yard: back in the fight at once
	if Game.input_locked: _gate_seen = -99.0; return true     # (never under a cutscene)
	if t - _gate_seen > 1.0: _gate_t = t     # (he left and came back: the wait starts over)
	_gate_seen = t
	var due := false
	for b in sb.get("beats"): if b.id == OUTBOUND and not sb.seen(OUTBOUND) and not OS.get_cmdline_user_args().has("--no-beat-" + OUTBOUND): due = true
	if sb.get("busy") == true or (due and t - maxf(_gate_t, _talk_t) < GATE_START and t - _gate_t < GATE_CAP): return true
	_gate_done = true
	_say("gate fight begins %.1f s after Vesk came in%s" % [t - _gate_t, ", crates not read yet" if due else ""])
	return false

## level data (the area file calls it): the crates' line starts as Vesk comes off the rail, 10 m from the pile, and
## never while the gate fight is on
static func beats(L) -> void:
	if not ("story_beats" in L): return
	for b in L.story_beats:
		if b.get("id", "") == OUTBOUND: b.r = maxf(float(b.get("r", 9.0)), OUT_R); b.wait_setpiece = true

## lines61, landmark_banter: Vesk is a few steps from the next story zone, whose arrival lines would cut an exchange that starts now
## ("Signal Mast. Always a lot of-" "We're on the mast!")
static func zone_close() -> bool:
	if not ON or Game.story == null or Game.player == null or not is_instance_valid(Game.player) or not Game.story.has_method("current_id"): return false
	var st: Node = Game.story
	var i: int = st.index
	if bool(st.active) or i < 0 or i >= (st.zones as Array).size(): return false
	var z: Dictionary = st.zones[i]
	if (z.get("enter_lines", []) as Array).is_empty() or not z.has("rect"): return false
	var p: Vector3 = Game.player.global_position
	return (z.rect as Rect2).grow(ZONE_CLOSE).has_point(Vector2(p.x, p.z)) and absf(p.y - float(z.get("y", 0.0))) < 12.0

## story_beats._quiet: true = beat b waits
static func beat_waits(b: Dictionary) -> bool:
	if not ON: return false
	var t := now()
	if _due_left > 0.0: return true
	if String(b.get("id", "")) == HAUL: return t - _talk_t < HAUL_BREATH
	if t - _talk_t < BEAT_BREATH or t - _bot_t < FIGHT_BREATH: return true
	if String(b.get("id", "")) != NOTICE: return false
	return (_drum_ahead() and _speed > SLOW) or (Game.player as Node3D).global_position.x > PLAZA_X

## story_beats.talk: true = a set piece began under a beat that waits those out: drop the rest, it stays due
static func beat_broken(b: Dictionary) -> bool:
	if not ON or not b.get("wait_setpiece", false) or not _piece_running(): return false
	if Game.data and Game.data.get("collected") is Dictionary: Game.data.collected.erase("beat:" + String(b.id))
	_say("%s broken off by a set piece, still due" % b.id)
	return true

## story_beats.talk, a line without a voice (the crew bots' subtitles): the beat has the floor until its next voiced
## line (or its end). _process keeps the voice channel held meanwhile, one row's hold let a queued tip in between rows
static func hold_for(one: float) -> float:
	if not ON: return one
	if _floor_from < 0.0: _floor_from = now()
	return maxf(one, FLOOR_HOLD)

## the voice channel is busy with the beat's own hold, not with somebody else's
static func floor_held() -> bool:
	return ON and _floor_from >= 0.0

## the beat's voiced line: it goes before anything that queued meanwhile, and the floor is free after it
static func to_front(id: String) -> void:
	if not ON: return
	_floor_from = -1.0
	if Snd.voice_queue.has(id): Snd.voice_queue.erase(id); Snd.voice_queue.push_front(id)

## the beat is over, or was dropped half way
static func beat_over() -> void:
	if floor_held(): Snd.release_hold()
	_floor_from = -1.0

## truth302: the glide tip waited behind the crew's chatter and Vesk has left the take-off side
static func past(id: String) -> bool:
	return ON and id == GLIDE_TIP and Game.player != null and is_instance_valid(Game.player) and Vector2(Game.player.global_position.x, Game.player.global_position.z).distance_to(GAP_FROM) > GAP_FAR

static func _drum_ahead() -> bool:
	return Game.story != null and Game.story.has_method("current_id") and Game.story.current_id() == DRUM

static func _piece_running() -> bool:
	var sp: Node = Game.main.get_node_or_null("Setpieces") if Game.main else null
	return sp != null and sp.has_method("running") and sp.running()

# ---------------------------------------------------------------- live
func _ready() -> void:
	_due_left = 0.0; _talk_t = -99.0; _bot_t = -99.0; _speed = 0.0; _floor_from = -1.0; _gate_t = -1.0; _gate_seen = -99.0; _gate_done = false
	Game.zone_entered.connect(_on_zone)

## the chase starts: the notice's next line is not said into it
func _on_zone(id: String) -> void:
	if id != DRUM: return
	for q in Snd.voice_queue.duplicate(): if String(q).begins_with("s30_notice"): Snd.voice_queue.erase(q)

func _process(dt: float) -> void:
	_due_left = maxf(0.0, _due_left - dt)
	_tick -= dt
	if _tick > 0.0: return
	var step := 0.1 - _tick
	_tick = 0.1
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var t := now()
	if Snd.talking() or not Snd.voice_queue.is_empty(): _talk_t = t
	if _floor_from >= 0.0:
		if t - _floor_from > FLOOR_CAP: _floor_from = -1.0
		elif not Game.input_locked: Snd.hold_voice(FLOOR_HOLD)
	var p := pl.global_position
	if _last != Vector3.INF:
		var v := Vector2(p.x - _last.x, p.z - _last.z).length() / step
		_speed = lerpf(_speed, minf(v, 12.0), 0.15)
	_last = p
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(p) < NEAR_BOT: _bot_t = t; break
