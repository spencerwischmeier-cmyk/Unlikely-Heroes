extends RefCounted
## a670 (2026-12-22; `--no-a670` = off): the mix after sound496-499, mix496 and warm500. No new sounds; it only lowers.
## Three full story runs on main (mix233 logger, mix496 log, duck284 taps): no clipping, nothing new too loud, 3% of speech with
## something near it. What came back in every run:
##  - calm lines the area's music crowds (the Crane Yard gate talk, the turbines call, the junkyard reveal: the music 2-5 dB under the
##    voice in the speech band). duck284 only listened during fights: now it also takes up to CALM_MAX dB off the music in calm.
##  - a few loud one-offs that no rule of mix233 or mix496 names: they dip under a cast line now.
static var ON := not OS.get_cmdline_user_args().has("--no-a670")
const CALM_MAX := 3.0      # extra Music dip under a calm line at most, dB (duck284: 6 in a fight)

## mix233's form: { trim dB, gap s, dip dB under a cast line }
const RULES := {
	"gardens_bot": { trim = 0.0, gap = 0.0, dip = 6.0 },            # the garden bots' chirp, as loud as Dodger
	"a35_rail_wobble_": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"mast_dish_powerup": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"quake_rumble": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"chars_crane_roar": { trim = 0.0, gap = 0.0, dip = 4.0 },
}
