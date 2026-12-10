extends RefCounted
## hints215 (`--no-hints215` restores the old timing): first-time hints show when the player can read them.
## The teaching director (teach.gd) used to count a card as "on screen" the moment it handed it to the HUD, but
## hud93's tip queue holds a tip card while any bot is up, for 4 s after a hit, during the area-clear stamp and
## the report, and while another tip is on screen. The card then turned up 4-11 s late (the Vent Lance trick card
## in the middle of the next cutscene-free talk, the Thump Lobber trick in the first turbine lines), and the
## director's spacing was counted from the wrong moment, so the next hint stacked right behind it.
## Now teach.gd asks `hold(fight_ok)` before it shows a card: the director waits until hud93 would put the card
## on screen at once. Move hints still expire (ttl) and fire again the next time the move happens; trick and tip
## cards wait for the calm. Cards about the fight itself (fight_ok) are not held by the fight, only by a tip
## already up, as hud93 does for essential tips.

static var off: bool = OS.get_cmdline_user_args().has("--no-hints215")

## true while hud93 would hold (or stack) a card the director is about to show
static func hold(fight_ok: bool) -> bool:
	if off or Game.hud == null: return false
	var h = Game.hud.get("h93")
	if h == null or h.off: return false
	if not h._tips_now().is_empty(): return true
	if fight_ok: return false
	return h.in_combat() or h.end_beat()
