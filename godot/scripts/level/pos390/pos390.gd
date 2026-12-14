extends RefCounted
## pos390: enemies pick sensible spots to fight from. Measured with pos390_log.gd (`--pos390-log[=file]`, every level 1
## fight, paired with and without the flag). Nothing stood inside walls or foliage, under decks or on unreachable ledges,
## and no shot went through scenery (fly339/ai212 already cover that). What it found, and the fixes (existing movement
## code; `--no-pos390` = off):
##   (roller  rollers spent 14-37 % of their time at docks/terrace/mast with no line to Vesk: a rush pinned on a market
##            counter right by him, mostly while the test bot stands inside a terrace stall. Tried and left out: giving the
##            turn back (hid them more, 42 -> 61 %, and cut the damage), and rolling round to a spot beside him with a
##            clear line (rings 1.7-6 m round him, one stop on the way; thin line, upper-half line and roller-size ball
##            versions): no way within 6 m from where they are pinned, terrace still 42-65 % hidden.)
##   (chief   the Crew Chief's roam spot (6.5 m from Vesk on its own bearing) can be behind the mast counterweight (5 % of
##            its time out of his line). Turning the spot to one with a clear line was tried and left out: in paired mast
##            runs the fight got easier (damage 54 -> 40, kills 8.3 -> 11.7), and level 1 must not get easier.)
##   hornet   hornets bunched (1-5 % of samples within 1.6 m of another) and paired up on one bearing round Vesk.
##            Keeping each 55 deg (then 35 deg) round him from the others made the terrace 22-25 % harder (more shots) and
##            didn't cut bunching there; left out. A push apart under APART (apart(), one line in enemy_hornet.gd) is kept,
##            opt-in, see APART_ON.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pos390")
## the hornet push-apart is opt-in (`--pos390-apart`): in 8 interleaved pairs per fight it cut hornet bunching 29-55 % but
## the fights got ~10 % easier on all three (mast 60 -> 53, plaza 52 -> 47, terrace 54 -> 50 damage), and level 1 must
## not get easier. Off by default until that is weighed.
static var APART_ON: bool = ON and OS.get_cmdline_user_args().has("--pos390-apart")

## hornet: a push away from any other hornet closer than APART (added to its steering, as its push away from Vesk is):
## two hornets whose circle points meet (fly339 turning both to the same open spot, or the drift before they notice Vesk)
## no longer sit on top of each other
const APART := 2.0     # (3 m in the first cut)
static func apart(h: Node3D) -> Vector3:
	if not APART_ON: return Vector3.ZERO
	var v := Vector3.ZERO
	for o in h.get_tree().get_nodes_in_group("bots"):
		if o == h or o.get("dead") == true or o.get_script() != h.get_script(): continue
		var d := h.global_position - (o as Node3D).global_position
		var l := d.length()
		if l < APART:
			v += (d / maxf(l, 0.05) if l > 0.05 else Vector3(cos(h.get_instance_id()), 0, sin(h.get_instance_id()))) * (APART - l) * 3.0
	return v

