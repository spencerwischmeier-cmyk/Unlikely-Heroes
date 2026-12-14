extends RefCounted
## pos390: enemies pick sensible spots to fight from. Measured with pos390_log.gd (`--pos390-log[=file]`, every level 1
## fight, paired with and without the flag). Nothing stood inside walls or foliage, under decks or on unreachable ledges,
## and no shot went through scenery (fly339/ai212 already cover that). What it found, and the fixes (existing movement
## code, two short hooks in enemy_hornet.gd; `--no-pos390` = off):
##   (roller  rollers spend 14-37 % of their time at docks/terrace/mast with no line to Vesk: a rush pinned on a market
##            counter or crate right by him. Making a roller give its turn back / not rush while its line is shut was
##            tried and left out: in paired runs it hid them more (42 -> 61 % on the terrace) and cut the damage.)
##   (chief   the Crew Chief's roam spot (6.5 m from Vesk on its own bearing) can be behind the mast counterweight (5 % of
##            its time out of his line). Turning the spot to one with a clear line was tried and left out: in paired mast
##            runs the fight got easier (damage 54 -> 40, kills 8.3 -> 11.7), and level 1 must not get easier.)
##   hornet   hornets bunched (1-5 % of samples within 1.6 m of another) and paired up on one bearing round Vesk: each
##            keeps its circle angle at least SPREAD from the others' (it drifts apart along its own circle).
const SPREAD := deg_to_rad(55.0)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pos390")
static var stats := { "spread": 0 }

## hornet: how far to move its circle angle this step so it keeps SPREAD from the other hornets round Vesk
static func spread(h: Node3D, orbit_a: float, pp: Vector3, dt: float) -> float:
	if not ON: return 0.0
	var push := 0.0
	var me := Vector2(h.global_position.x - pp.x, h.global_position.z - pp.z)
	var my_a := me.angle()
	for o in h.get_tree().get_nodes_in_group("bots"):
		if o == h or o.get("dead") == true or o.get_script() != h.get_script(): continue
		var op := (o as Node3D).global_position
		if op.distance_to(pp) > 25.0: continue
		# where it actually is round Vesk (its own circle point can be turned by fly339 or a retreat)
		var da := angle_difference(Vector2(op.x - pp.x, op.z - pp.z).angle(), my_a)
		var close := op.distance_to(h.global_position) < 2.5
		if absf(da) < SPREAD or close:
			var s := signf(da) if absf(da) > 0.02 else (1.0 if h.get_instance_id() > o.get_instance_id() else -1.0)
			push -= s * maxf((SPREAD - absf(da)) / SPREAD, 0.6 if close else 0.0)     # away from it
	if push != 0.0: stats.spread += 1
	return clampf(push, -1.0, 1.0) * 1.5 * dt

## hornet: a push away from any other hornet closer than APART (added to its steering, as its push away from Vesk is):
## two hornets whose circle points meet (fly339 turning both to the same open spot, or the drift before they notice Vesk)
## no longer sit on top of each other
const APART := 3.0
static func apart(h: Node3D) -> Vector3:
	if not ON: return Vector3.ZERO
	var v := Vector3.ZERO
	for o in h.get_tree().get_nodes_in_group("bots"):
		if o == h or o.get("dead") == true or o.get_script() != h.get_script(): continue
		var d := h.global_position - (o as Node3D).global_position
		var l := d.length()
		if l < APART:
			v += (d / maxf(l, 0.05) if l > 0.05 else Vector3(cos(h.get_instance_id()), 0, sin(h.get_instance_id()))) * (APART - l) * 3.0
	return v
