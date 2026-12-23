extends RefCounted
## l858 (2026-12-23): voices in free roam after the Crane Bot, heard on a 30 minute walk through every area (l858_log.gd).
## `--no-l858` = off. Existing recordings only; nothing changes before the boss is down.
##  - OVER   a job's hello ("GRUDD EXPRESS ...", "A starter's pad! ...") started on top of a citizen's thank-you. It waits for the last
##           word now, like it always has for the cast (teach.gd _voice_busy). So do Mabbet's nags, sightseeing talk and first-visit
##           lines (voice498's hush()), and Gizmart skips his hello.
##  - AGAIN  a citizen's thanks or cheer came back after 90-116 s, and the vending moles' "Shop's open again!" after 35 s, because
##           they did not ask the others. No such line twice within REST s; with nothing fresh to say they just wave.
##  - OVER WITH  "Get 'em!" and "Scrap 'em all!" with no bot left in the city: only while there is a fight.
## Hooks (one line each): liberation._greet's list, life77._cheer_voice's list, w653's list, vend227's line, teach._voice_busy,
## voice498.hush, gizmart's hello.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l858")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const V498P := "res://scripts/level/voice498/voice498.gd"
const R271 := preload("res://scripts/level/repeat271/repeat271.gd")
const REST := 150.0          # s
const FIGHT := ["panic_frog_cheer_1", "panic_frog_cheer_3"]

static func roam() -> bool:
	return ON and load(V498P)._roam() != null

## what a citizen may say now, out of `ids`
static func fresh(ids: Array) -> Array:
	if not roam(): return ids
	var fight := V176.fight_on()
	return ids.filter(func(id): return (fight or not id in FIGHT) and rested(id))

static func rested(id: String) -> bool:
	return not roam() or R271.off or R271._now() - float(R271._heard.get(id, -999.0)) >= REST

## a line that does not go through repeat271's pick was said
static func said(id: String) -> void:
	if roam(): R271._heard[id] = R271._now()

## a citizen near Vesk is still talking
static func citizen_talks() -> bool:
	return roam() and (V176.now() < float(load(V498P)._end) or load("res://scripts/level/l1082/l1082.gd").still_talks())     # l1082
