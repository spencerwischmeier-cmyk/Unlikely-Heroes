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
const Teach := preload("res://scripts/systems/teach.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")

## true while hud93 would hold (or stack) a card the director is about to show
static func hold(fight_ok: bool) -> bool:
	if off or Game.hud == null: return false
	var h = Game.hud.get("h93")
	if h == null or h.off: return false
	if not h._tips_now().is_empty(): return true
	if fight_ok: return false
	return h.in_combat() or h.end_beat()

# ---------------------------------------------------------------- double jump, glide and Rail Hop wording
## Double jump and glide had only the Roof Gardens objective ("Double jump and glide up..."). Two one-time cards
## through the move-hint path (player._hint -> teach director, ttl 8 s, fires again next time): DOUBLE JUMP when the
## player is at the top of a plain jump on the Market Terrace or the Roof Gardens approach (the first ledges that
## ask for it), GLIDE when they are falling after the boost with the button let go. Both worded per device by
## player._btn(). Called once per physics frame from player.gd; two cheap checks and out.
const _ZONES := ["terrace", "gardens"]
static func air(p: Node) -> void:
	if off or Teach.seen("double_jump") and Teach.seen("glide"): return
	var st = Game.story
	if st == null or st.index < 0 or st.index >= st.zones.size() or not (str(st.zones[st.index].id) in _ZONES): return
	if p.grounded or p.riding: return
	if p.jumps == 1 and p.velocity.y < 2.0:
		p._hint("double_jump", "DOUBLE JUMP", "Press %s again in the air for a jetpack boost up to high ledges." % p._btn("jump"))
	elif p.jumps == 2 and p.velocity.y < -3.0 and not Input.is_action_pressed("jump") and Teach.seen("double_jump"):
		p._hint("glide", "GLIDE", glide_line(p))

static func glide_line(p: Node) -> String:
	return preload("res://scripts/level/pad500/pad500.gd").glide(p._btn("jump"), "Hold %s after the boost to glide and sink slowly across gaps." % p._btn("jump"))     # pad500: JUMP on TOGGLE glides by itself (a11y495)

## Rail Hop wording: "Hold A or D sideways" read badly. Keyboard: steer with A or D; pad and touch: the stick.
static func rail_hop(p: Node, old: String) -> String:
	if off: return old
	var steer := (preload("res://scripts/level/pad498/pad498.gd").steer() if preload("res://scripts/level/pad498/pad498.gd").ON else "Steer left or right (A / D)") if HintDev.device() == "kb" else "Push the stick left or right"
	return "%s, then press %s on a rail to hop onto the next one." % [steer, p._btn("jump")]
