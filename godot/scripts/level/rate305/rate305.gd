extends RefCounted
## rate305 (`--no-rate305` = off): Dodger's ratings and the combo count are fair (H107). Found with rate305_log.gd
## (strong / average / weaker bots in every level 1 fight and the Crane Bot, and story-auto):
##  - every bot death came through Game.bot_killed as a kill, also the self-destructs (enemy.die(true)) Vesk had nothing to do with:
##    a Roller's fuse going off next to him (11 of 205 strong/average kills), the Crane Yard gate set piece clearing its welders
##    away when it resets after Vesk goes down (setpieces._gate_cleanup), a bot dropping out of the world, a story skip, the finale
##    clean-up. They kept the combo alive and made ratings: "DOUBLE KILL 7/10" out of one real kill, "LONG SHOT 22 m" for a fuse
##    far off, and 10/10 "MULTI KILL" / "QUAD KILL" with Dodger's top rating line for a gate reset.
##    enemy.die now marks a self-destruct (meta "self_destruct", 1 line) and Dodger leaves it out of the combo and the ratings.
##    Scripted sweeps that pay out like a beaten bot (die(false): the gate cut, the surge zap, --auto-drops) still count.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rate305")

## dodger.gd _on_kill: does this death count for the combo and the ratings?
static func counts(bot: Node) -> bool:
	if not ON or bot == null or not is_instance_valid(bot): return true
	return not bot.has_meta(&"self_destruct")
