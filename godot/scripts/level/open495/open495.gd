extends RefCounted
## open495 (2026-12-21): the first five minutes again, on the build after the 12-15..12-21 layers, played with
## open237_probe.gd (`--o237-on` = through the Dock Plaza). What it fixes, each where a new player loses the thread:
##  - FIND    Dodger called "Ooh! Something shiny nearby!" 3 s into the game, while he lies broken on the pile the player was
##            just told to find him on (find442's first-sighting call). It waits until he flies; the find still glints.
##  - KICK    the very first card of the game was WALL KICK, an advanced move, over the first climb. It waits until the
##            Dock Plaza is won, so it stays off the reveal leap too (the hint fires again at the next wall).
##  - CUE     the junkyard's first roller was meant to land as Dodger says "bots incoming" (first_wave_cue), but stack219
##            holds a fight until all talk is over, so it came 3 s later. The hold lets go when the zone's own cue line starts.
##  - PLAZA   "Bots! On OUR dock!" and "Clear the bots off the Dock Plaza" came 7 s before any bot. They drop in on that line.
## open495_live.gd has the talk around the launch and the reveal. `--no-open495` puts all of it back.
static var _off := OS.get_cmdline_user_args().has("--no-open495")
const HINTS := ["wall_kick"]

static func on() -> bool: return not _off

## Dodger still lies on the scrap pile (or has not been launched yet)
static func grounded() -> bool:
	return on() and Game.story != null \
		and Game.story.current_id() in ["junk_crash", "junkyard", "dodger_launch"]

## player._hint: this move's card is too early
static func hint_early(key: String) -> bool:
	return key in HINTS and (grounded() or (on() and Game.story != null and Game.story.current_id() == "plaza"))

## stack219.hold: the line playing is the one zone z's first wave comes in on
static func on_cue(z: Dictionary, cur: String) -> bool:
	return on() and z.get("id", "") == "junkyard" and cur != "" and cur == z.get("first_wave_cue", "")

## late build step: the plaza's first wave drops in on "Bots! On OUR dock!" (3.2 s), not after Vesk's reply to it
static func zones(list: Array) -> void:
	for z in list:
		if z.id == "plaza" and z.get("first_wave_cue", "") == "dock_intro_2":
			z.first_wave_cue = "dock_intro_1"; z.first_wave_delay = 2.2
