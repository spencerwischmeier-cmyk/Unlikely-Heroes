extends RefCounted
## l1082 (2026-12-23, `--no-l1082` = off): voices in free roam on the new main. 30 minutes of walks (l858_log.gd) gave 138 lines, none
## repeated too soon, two overlaps, and lines that no longer fit; then every line that can still play after the boss was read through.
## Existing recordings only. Nothing changes before the boss is down.
##  - FIT    with the last bot gone Vesk still said "Keep your sensors open. Grudd's bots don't knock." and shouted "Watch it, tin can!" at a
##           hazard. Lines about bots need a bot near now, and another line of the same set is said instead: Dodger's "Got 'em marked" and
##           "yep. Trouble." on an empty ping, his "Find some cover!" and "when they shoot" after a fall, and Gizmart's "Go smash some bots".
##  - END    the others took a citizen to have finished when the length of the recording had passed. A voice pitched down lasts longer, and
##           Mabbet started on top of a tip. They look at the voice itself now.
##  - STALL  a vending mole's "Shop's open again!" was unknown to the other citizens when too far off for a subtitle (l978's rule).
## Hooks (one line each): truth302._extra, Snd.bark, repeat271.voice_id, lines61._pick (2), dodger_ping, l858.citizen_talks, vend227.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1082")
const V498P := "res://scripts/level/voice498/voice498.gd"
const L978P := "res://scripts/level/l978/l978.gd"
const NEAR := 45.0          # m: a bot this close and the line is about it
const NEVER := ["l61_idle_5_"]          # "Grudd's bots don't knock"
const BOTS := ["vesk_hurt_5", "dodger_hurt_3", "dodger_ping_1", "dodger_ping_3", "l61_worry_2_", "gizmart_poor_1"]

static func roam() -> bool: return ON and load(V498P)._roam() != null

static func _in(id: String, list: Array) -> bool:
	return list.any(func(p): return id.begins_with(p))

## `id` talks about bots, and the city has none left
static func untrue(id: String) -> bool:
	if not ON or not (_in(id, NEVER) or _in(id, BOTS)) or not roam(): return false
	return _in(id, NEVER) or int(preload("res://scripts/level/bark388/bark388.gd").bots_near(NEAR)[0]) == 0

## the lines of a set that fit; all of them if none does (Snd.voice drops it then)
static func fit(ids: Array) -> Array:
	var ok := ids.filter(func(i): return not untrue(i))
	return ok if not ok.is_empty() else ids

## the citizen whose line the others wait for can still be heard, whatever the clock says
static func still_talks() -> bool:
	var p = load(L978P)._voice
	return is_instance_valid(p) and p.playing and p.stream != null and roam() and p.stream.resource_path == Snd.vpath(load(V498P)._who)
