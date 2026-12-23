extends RefCounted
## f885 (`--no-f885` = off): Vesk knocked out as a cutscene begins (the last bot's shot still in the air as the zone clears). The
## knockout ran on under the scene and handed the controls back in the middle of it: its watch for a new scene only began 1 s later.
##  - knocked out just before: the scene owns the controls and the time from its first frame on, no PATCHED UP card over it
##  - knocked out during a scene: nobody sees or steers him there, so he is patched up on the spot, without the fade and the trip back
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f885")

static func in_scene() -> bool:
	if not ON or Game.main == null: return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	return cs != null and str(cs.get("playing")) != ""

## combat.hurt_player, the hull ran out: true = dealt with, nobody hears of a knockout
static func patched() -> bool:
	if not in_scene() or Game.combat == null: return false
	var c: Node = Game.combat
	c.hull = c.max_hull; c.dmg_carry = 0.0
	c.hull_changed.emit(c.hull, true)
	return true
