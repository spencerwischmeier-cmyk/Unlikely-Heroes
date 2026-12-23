extends RefCounted
## f1041 (`--no-f1041` = off): the first 0.6 s of a knockout. Vesk is down but the controls are still free, so things that take the
## screen could start under the knockout's fade to black, stop it half-way and be seen through it:
##  - the shop: E next to a kiosk opened it, dimmed by the black that lies over it. Now it does not open for a Vesk who is down
##  - a weapon's level-up card: a shot still in the air could level a weapon, and the card held the knockout up for 2.6 s. Now only
##    its sound plays, as it already did during the black
## And a second knockout while the first one was still fading back in was never answered: hull 0, controls free, no way to be hurt
## again. The cover after a knockout all but rules it out in play (only a script got there); now knockout.gd answers it.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1041")

## Vesk has just run out of hull and is not patched up yet
static func down() -> bool:
	return ON and Game.combat != null and int(Game.combat.hull) <= 0
