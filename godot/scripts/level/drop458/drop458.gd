extends RefCounted
## drop458 (H258): the last two plaza drop cells of beta pass 63. `--no-drop458` = off.
## Drop rates, values, the pull and the drop code in combat.gd are unchanged.
##   HIGH (-2.5, 7.1, 46.6): a cell bouncing on the narrow balcony deck over the plaza's north side drifted into the deck's back
##   railing. collect324's wall hop (meant for a cell or sprocket being PULLED to Vesk through a wall) also fired for a cell
##   nobody was pulling: once a drop is 0.5 s old and moving over 3 m/s, a wall in its step launched it 9 m/s straight up, and
##   with no pull to steer it over, it fell behind the railing to the ground 5 m below (or was caught mid-flight by the sweep's
##   6 s cut, the beta row). Now a drop that is not being pulled bounces off a wall the way a fresh spray already does
##   (collect324's spray rule, 0.4 of the speed back), and the hop is kept for pulls only.
const ON_FLAG := "--no-drop458"
static var ON := not OS.get_cmdline_user_args().has(ON_FLAG)

## combat.gd's own test for a pickup flying in to Vesk this tick (same numbers)
static func pulled(cb, p: Dictionary, pp: Vector3) -> bool:
	if float(p.t) <= float(p.get("pull", 0.5)): return false
	var n: Node3D = p.node
	var d := n.global_position.distance_to(pp)
	var mag: float = float(cb.get("magnet")) if cb.get("magnet") != null else 1.0
	return d < (10.0 if p.kind == "nut" else 3.5) * mag or (p.kind == "nut" and float(p.t) > 2.2)
