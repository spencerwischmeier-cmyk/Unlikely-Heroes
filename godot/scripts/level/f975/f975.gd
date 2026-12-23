extends RefCounted
## f975 (`--no-f975` = off; phones: off): the beacon after a fall on the Signal Mast. The way up is a loop (gallery, catwalk, cable,
## relay pylon, lift, hooks, dish deck), and the goal's beacon only knew the part ahead: once Vesk had been at the cable, a fall to
## the gallery or the landing left it across the gap on the pylon, or 12 m overhead on the dish deck, with no floor towards it.
## Now it stands on the way back up, one step at a time: the landing's second step, the gallery's first ledge, the catwalk's end by
## the cable, the pylon's lift. The marker, Dodger's glance and the Ping aim at the beacon, so they follow. The same in the pylon's
## fight, if he rode the cable back out of it (fights have no beacon). No ledge, checkpoint or line changes.
## Hook: wayfinding.gd goals(). Nothing runs outside the mast's three story steps.
const Device := preload("res://scripts/device.gd")
static var on := not OS.get_cmdline_user_args().has("--no-f975")
const STEPS := Vector3(30.6, 6.1, -47.6)       # the landing's upper step, a jump below the gallery
const LEDGE := Vector3(26.5, 10.4, -48.0)      # the gallery's first ledge
const CABLE := Vector3(33.0, 12.8, -43.7)      # the catwalk's end (wayfinding's own way-in for the pylon)
const LIFT := Vector3(56.2, 13.0, -66.4)       # the pylon's lift (the same)
const PYLON_X := 41.0                          # between the mast and the relay pylon
static var _at := ""                           # where he last stood: "landing", "gallery", "ledge", "pylon" or "" (up where the old rule is right)

## the way back up for story step `id`, or INF: the beacon stays where it would be
static func back(id: String, active: bool, via_i: int) -> Vector3:
	if not on or not id in ["mast_climb", "mast_pylon", "mast"] or Device.lite(): return Vector3.INF
	var pl: Node3D = Game.player
	if pl == null: return Vector3.INF
	if pl.get("grounded") == true and pl.get("riding") != true: _at = _where(pl.global_position)      # (kept through a jump: every new place chimes)
	match _at:
		"landing": return STEPS
		"gallery", "ledge": if id == "mast" or id == "mast_pylon" and (active or via_i > 0): return LEDGE if _at == "gallery" else CABLE
		"pylon": if id == "mast" and (active or via_i > 0): return LIFT
	return Vector3.INF

## is the goal at `g` one of the two steps a jump away? Its beacon shows until he is at it (the others go out from 13 m on)
static func close(g: Vector3) -> bool: return on and (g == STEPS or g == LEDGE)

static func _where(p: Vector3) -> String:
	if p.x > PYLON_X: return "pylon" if p.y < 16.0 and p.z < -55.0 else ""
	if p.z > -30.0 or p.z < -62.0 or p.x < 10.0: return ""
	if p.y < 5.6: return "landing" if p.x > 29.0 else ""
	return "gallery" if p.y < 9.4 else "ledge" if p.y < 12.2 else ""
