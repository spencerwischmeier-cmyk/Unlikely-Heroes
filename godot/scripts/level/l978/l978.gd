extends RefCounted
## l978 (2026-12-23, `--no-l978` = off): what l858's walks through free roam still had, and what 27 more minutes on the terrace and at the
## docks found (l858_log.gd, `--l858-areas=`). Existing recordings only, nothing changes before the boss is down.
##  - TIP    the citizen who jogs up to Vesk with a tip says a plain thank-you when the thing is already found. That one asked nobody and told
##           nobody, so the same words came again 5-70 s later from someone else. It now takes the thank-you not heard lately, and counts as heard.
##  - QUIET  a citizen's voice too far off for a subtitle was unknown to the others, so a second one started on top of it.
##  - OOH    the passers-by have two exclamations each and picked by chance; now they take turns.
##  - PA     Dodger's first-move remarks ("You're gliding! ...") and talk that can wait don't start over the free roam loudspeaker. A remark that
##           runs out of time is not spent: it comes the next time Vesk does the move.
## Hooks (one line each): liberation._say, life77._cheer_voice, roam496.tip_line, crowd_audio._react (2), voice498.citizen_ok, hush and l61_waits.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l978")
const L858 := preload("res://scripts/level/l858/l858.gd")
const V498P := "res://scripts/level/voice498/voice498.gd"
const HEARD := 0.7          # of a voice's reach: further off it is only a murmur (l858_log's rule)
static var _said := {}      # exclamation -> when
static var _voice: AudioStreamPlayer3D = null       # the last citizen who spoke

static func roam() -> bool: return ON and L858.roam()

## a citizen starts to speak through `p`
static func spoke(p: AudioStreamPlayer3D, id: String) -> void:
	if not ON: return
	_voice = p
	if id.contains("_thanks_") or id.contains("_cheer_"): L858.said(id)

static func _audible(p: AudioStreamPlayer3D, r: float) -> bool:
	return is_instance_valid(p) and p.playing and Game.player != null and p.global_position.distance_to(Game.player.global_position) < r

static func someone_talks() -> bool:
	return is_instance_valid(_voice) and roam() and _audible(_voice, _voice.max_distance * HEARD)

## the tipper's plain thank-you
static func thanks(who: String) -> String:
	var ids := ["lib_%s_thanks_1" % who, "lib_%s_thanks_2" % who]
	if not roam(): return ids[0]
	for i in [2, 1, 3]: ids.append("panic_%s_cheer_%d" % [who, i])      # both said just now: a cheer
	ids = L858.fresh(ids.filter(func(i): return ResourceLoader.exists(Snd.vpath(i))))
	return ids[0] if not ids.is_empty() else "lib_%s_thanks_1" % who

## crowd_audio: a passer-by's "Ooooh!", the one of `ids` heard longest ago
static func other(ids: Array, chance: String) -> String:
	if not roam(): return chance
	var best := chance
	for id in ids: if float(_said.get(id, -999.0)) < float(_said.get(best, -999.0)): best = id
	_said[best] = L858.V176.now()
	return best

## lines61: a first-move remark waits for the loudspeaker (what can wait for longer asks voice498.hush())
static func pa_first(p: Dictionary) -> bool:
	return String(p.key).begins_with("move_") and pa_talks()

static func pa_talks() -> bool:
	if not roam(): return false
	var pn: Node = Game.level.get_node_or_null("Panic") if Game.level else null
	var pa = pn.get("pa_player") if pn else null
	return pa is AudioStreamPlayer3D and _audible(pa, load(V498P).PA_FAR)
