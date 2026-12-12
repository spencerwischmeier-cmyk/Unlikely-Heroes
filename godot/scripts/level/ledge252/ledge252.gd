extends RefCounted
## ledge252: the ledge assist (player.gd _ledge_assist) measured on level 1's real climbs. `--no-ledge252` turns the
## fixes off. why() mirrors the assist's checks and names the first one that stops it (for the probe).
const ZONE_LAYER := 1 << 10   # rails31 / late197 / falls192 guards (only Vesk collides with them)
const H81 := preload("res://scripts/hook81.gd")
const LEDGE_MAX := 0.85   # player.gd LEDGE_MAX
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ledge252")

static func _ray(pl: CharacterBody3D, a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask; q.exclude = [pl.get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

static func _nm(h: Dictionary) -> String:
	var c = h.get("collider")
	return String(c.name) if c is Node else "?"

## "" when the assist would fire this frame, else the first check that stops it
static func why(pl: CharacterBody3D, wish: Vector3) -> String:
	if pl.ledge_used: return "used"
	if pl.jumps < 2 and not H81.live(pl): return "jump_left"
	if pl.riding or pl.swing_hook: return "riding"
	if pl.velocity.y > 0.5: return "rising"
	if not pl.is_on_wall(): return "off_wall"
	var n: Vector3 = pl.get_wall_normal(); n.y = 0.0
	if n.length() < 0.5: return "wall_slope"
	if wish.length() < 2.0: return "no_stick"
	var into := -n.normalized()
	if wish.normalized().dot(into) < 0.55: return "angle"
	var gp := pl.global_position
	if not _ray(pl, gp + Vector3(0, 0.1, 0), gp - Vector3(0, 1.4, 0)).is_empty(): return "floor_below"
	var top := gp + into * 0.62 + Vector3(0, LEDGE_MAX + 0.15, 0)
	var hit := _ray(pl, top, top - Vector3(0, LEDGE_MAX + 0.1, 0))
	if hit.is_empty(): return "no_lip"
	if hit.normal.y < 0.75: return "lip_slope"
	var h: float = hit.position.y - gp.y
	if h < 0.2: return "low"
	if h > LEDGE_MAX: return "high"
	var b2 := _ray(pl, hit.position + Vector3(0, 0.05, 0), hit.position + Vector3(0, 1.8, 0))
	if not b2.is_empty(): return "lip_blocked:" + _nm(b2)
	var b3 := _ray(pl, gp + Vector3(0, 1.6, 0), gp + Vector3(0, 1.75 + h, 0))
	if not b3.is_empty(): return "head_blocked:" + _nm(b3)
	if ON and lip(pl, into, hit.position) < 0.0: return "face_goes_on"
	return ""

## height over the lip of the solid the face ray hit (its top found from above), or -1 when it is not a low kerb
static func _kerb(pl: CharacterBody3D, at: Vector3, top: Vector3) -> float:
	if OS.get_cmdline_user_args().has("--no-test292"): return -1.0
	var p := at + (top - pl.global_position).normalized() * Vector3(1, 0, 1) * 0.05
	var d := _ray(pl, Vector3(p.x, top.y + 2.0, p.z), Vector3(p.x, top.y, p.z))
	if d.is_empty(): return -1.0
	var g: float = d.position.y - top.y
	return g if g > 0.0 and g <= 0.5 else -1.0

## The lip the assist found (`top`, 0.62 m in from the face), checked from Vesk's side before he is popped:
## - the face must end there: a level ray from Vesk toward the lip just over it (+0.25 m) and at chest height over it
##   (+0.9 m) must be clear. A thin panel / fence / tall crate side let the lip ray drop past it onto the floor behind,
##   so the pop sent him up the panel's face and back down (and spent his wall kick): -1, no pop.
## - an invisible guard (rails31 / late197 / falls192, only Vesk collides) standing on the lip: a low curb (up to 1.2 m,
##   it stops a run-off, not a climb) gets the pop raised to clear it; a full guard (3 m+) gets no pop.
## Returns the extra pop height (0 for a plain lip), or -1 for no pop.
static func lip(pl: CharacterBody3D, into: Vector3, top: Vector3) -> float:
	if not ON: return 0.0
	var gp := pl.global_position - into * 0.05
	var kerb := 0.0
	for dy in [0.25, 0.9]:
		var a := Vector3(gp.x, top.y + dy, gp.z); var b := Vector3(top.x, top.y + dy, top.z)
		var f := _ray(pl, a, b)
		if not f.is_empty():
			# test292 (`--no-test292` = off): a LOW kerb on the lip (<= 0.5 m over it, e.g. the pier-edge kerbs) is not a face that goes on:
			# the 0.9 m ray above is clear, so pop over it like a low guard curb (pier landings after a swing were refused the pop)
			var kt := _kerb(pl, f.position, top)
			if dy > 0.3 or kt < 0.0: return -1.0
			kerb = maxf(kerb, kt + 0.15)
	var extra := kerb
	for dy in [0.25, 0.9]:
		var a := Vector3(gp.x, top.y + dy, gp.z); var b := Vector3(top.x, top.y + dy, top.z)
		var g := _ray(pl, a, b, ZONE_LAYER)
		if g.is_empty(): continue
		var p: Vector3 = g.position + into * 0.08
		var d := _ray(pl, Vector3(p.x, top.y + 7.0, p.z), Vector3(p.x, top.y, p.z), ZONE_LAYER)
		var gt: float = (d.position.y if not d.is_empty() else top.y + 7.0) - top.y
		if gt > 1.2: return -1.0
		extra = maxf(extra, gt + 0.15)
	return extra
