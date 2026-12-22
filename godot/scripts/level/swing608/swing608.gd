extends RefCounted
## swing608 (`--no-swing608` = off): an air dash into a hook chain no longer throws Vesk clean over the landing on the
## automatic release (Roof Gardens hook 5 -> the cableway station, and the grove's last hook -> the Hive Grove).
## Why the dash "survives" the swing (swing380 probe, `--swing501-more` airdash, traced): it is not his speed that carries.
## player.gd's normal swing start sizes the arc only by WHERE he presses (A = the angle of his offset from the hook), and the
## arc's speed is A * L * pi / T * sin(pi k), whatever speed he came in with. The air dash brings him in range of the last
## hook early, 5.7-9.6 m short of under it and only 4-6 m below (a normal way in presses 2.5-3.6 m short): A 57-63 deg
## instead of 21-32. That arc lets go at k 0.8 at the 16 m/s cap and steep (th ~47 deg), 13 m/s up after the release pop,
## so he came down 20-27 m past the near edge (gardens: x -9, the station is x -31..-23; grove: 9 m past its far edge),
## though he entered hook 5 at only 6.5-8.4 m/s.
## swing495's over rule (a later release on the same arc, slower and higher) already handles this shape on the grove when a
## phase up to k 0.95 lands, but on 2 of 3 grove air dashes none does, and the gardens hook 5 is not in swing463's route
## table at all (its route case ends on the far side of the cable grind), so nothing judged its release.
## Fix, two parts, both inside swing495's release pick (player.gd's release check reads it):
##  1. land(): the gardens hook nearest the cableway station counts as a last hook that lands on the station (its island
##     rect and height). Only swing495's release pick reads it: swing463's arc raise and hook81's keep are unchanged. So
##     swing495's later release now also works there: a normal way in that came down on the station's far end (x -23.5)
##     lets go a little later and comes down nearer its middle (10 standard-probe landings move 0.5-4 m, all still on it).
##  2. early(): when the natural release (k 0.8) overshoots and no later phase lands, the automatic release comes EARLIER on
##     the same arc, at the phase from k 0.8 down to K_EARLY, nearest the middle of the area, whose flight (the same
##     level-checked flight as swing495's) comes down on the landing area at least FAR_MARGIN inside its far edge and SIDE
##     inside every edge. The swing gains nothing: the arc, its speed and
##     its timing are unchanged until the release, and a press of jump still lets go at once (and still has to be timed:
##     outside the window the jump release overshoots or falls short as before). A release that already lands, or one with
##     no landing phase either way, is untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing608")
const K_EARLY := 0.45
const SIDE := 1.0           # m: the earlier release must come down this far inside every edge of the area (it flies flatter and faster)
const STATION_R := 15.0      # m from the station's middle (flat) a hook may hang to be its last hook
static var _built_for := 0
static var _land := {}       # hook instance id -> {rect, y, name} (ids, never Node keys)

## swing495's table entry for hook `h` when swing463's table has none
static func land(level: Node, h: Node3D) -> Variant:
	if not ON or level == null or h == null: return null
	if level.get_instance_id() != _built_for:
		_built_for = level.get_instance_id(); _land = {}
		var isl = level.get("islands"); var hts = level.get("heights")
		if isl is Dictionary and isl.has("mast_cable_station"):
			var r: Rect2 = isl["mast_cable_station"]
			var y := float((hts as Dictionary).get("mast_cable_station", 6.6)) if hts is Dictionary else 6.6
			var best: Node3D = null; var bd := STATION_R
			for k in level.hooks:
				if not is_instance_valid(k): continue
				var hp: Vector3 = (k as Node3D).global_position
				var d := Vector2(hp.x, hp.z).distance_to(r.get_center())
				if d < bd: bd = d; best = k
			if best != null: _land[best.get_instance_id()] = {rect = r, y = y, name = "gardens_station"}
	return _land.get(h.get_instance_id())

## of the phases from base down to K_EARLY that land (reach along the swing within [near, far - margin] and the
## level-checked flight on the area), the one whose reach is nearest the middle of the area; base when none does
static func early(base: float, reach: Callable, lands: Callable, near: float, far: float, margin: float) -> float:
	if not ON: return base
	var mid := (near + far) * 0.5
	var best := base; var bd := INF
	var kk := base - 0.01
	while kk >= K_EARLY - 0.0001:
		var rk: float = reach.call(kk)
		if rk <= far - margin and rk >= near and absf(rk - mid) < bd and lands.call(kk): best = kk; bd = absf(rk - mid)
		kk -= 0.01
	return best
