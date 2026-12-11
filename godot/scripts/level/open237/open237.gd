extends RefCounted
## open237 (2026-12-11): rough edges in the first minutes after control starts (the junkyard), found by playing it as
## a new player (open237_probe.gd). Each fix is a line or two in the system it belongs to, guarded by `on()`:
##  - BOT FILE notes ("BOT FILE + SCRAP ROLLER (pause menu)", systems/menus.gd) no longer pop the moment a bot is met
##    in the middle of a story fight: they go through the Teach director as a low-priority note, so they wait for the
##    fight to calm down. In the junkyard's last wave the screen had the FINAL WAVE card, the hornet objective, the
##    hornet's BOT FILE note, the RED RING card, a RETURN TO SENDER card and the BLASTER card within ~3 s.
##  - the junkyard's BLASTER card (level/junkyard/junk_opening.gd) is dropped if its turn comes after the hornet is
##    already down (it waited behind the RED RING card and showed as the fight ended, teaching a shot nobody needs).
##  - when the hornet falls the objective no longer flips back to "Wrench the bots out..." for the 2 s until the
##    zone clears if no bot is left (it went straight on to "Whack the launch crank").
## Part 2 (open237_live.gd: the climb nudge, the objective hold, the pile step catch, look68 dressing as camera props)
## also sets `lift`: camera_rig adds it to the pivot height (one line there), see open237_live._lift.
## `--no-open237` puts all of it back as it was.
static var lift := 0.0
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-open237")
