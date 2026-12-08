extends RefCounted
## docks105 (beta pass 19): citizens keep clear of an ACTIVE fight (every zone with waves or a boss, not only the docks).
## Beta frames showed dock workers and shoppers crossing right in front of the camera mid-fight. While the story has a
## fight running, crowd.gd asks `blocked()` about a person's spot: it is blocked within ~12 m of Vesk, within ~7 m of a live
## bot and within ~2.8 m of the camera line (Vesk to lens). People standing in the area are sent to a spot outside it
## (running), people walking toward it stop at the edge and look, and nobody picks a goal inside it. When the fight is
## cleared the area is open again and they wander back on their own. Cost: one small refresh 4 times a second and a few
## distance checks per moving person; nothing is allocated per frame. Off with `--no-docks105` (or `--no-docks105-crowd`).

const FIGHT_R := 12.0
const BOT_R := 7.0
const CAM_W := 2.8
const ZONE_R := 24.0     # crowd123

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if (OS.get_cmdline_user_args().has("--no-docks105") or OS.get_cmdline_user_args().has("--no-docks105-crowd")) else 1
	return _on == 1

## a zone with waves (or a boss) whose fight is running right now
static func fighting() -> bool:
	var s = Game.story
	if s == null or not is_instance_valid(s) or not bool(s.get("active")): return false
	var i: int = s.get("index")
	var zs: Array = s.get("zones")
	if i < 0 or i >= zs.size(): return false
	var z: Dictionary = zs[i]
	var k: String = z.get("kind", "")
	return k == "boss" or (k in ["", "fight"] and not (z.get("waves", []) as Array).is_empty())

## crowd123: people may leave by any way (wider search) and a person with none leaves the scene
static func wide() -> bool: return not (OS.get_cmdline_user_args().has("--no-crowd123") or OS.get_cmdline_user_args().has("--no-crowd123-fight"))

## crowd123: a person who has been inside the fight area for a few seconds runs out instead of ducking at every bot that passes
static func pushed_out(c, p: Dictionary) -> bool:
	return p.has("d105_s") and c.t - p.d105_s > 3.0 and wide()

## crowd123: the running fight zone's floor rect (xz), or an empty rect
static func zone_rect() -> Rect2:
	var s = Game.story
	if s == null: return Rect2()
	var zs0: Array = s.get("zones")
	var i0: int = s.get("index")
	if i0 < 0 or i0 >= zs0.size(): return Rect2()
	var z: Dictionary = zs0[i0]
	if not fighting() and not OS.get_cmdline_user_args().has("--no-fix135"):          # fix135: a guard fight (e.g. the turbine piers): the guard rect Vesk stands in
		var pl: Node3D = Game.player
		if pl != null:
			for g in z.get("guards", []):
				var gr = g.get("rect")
				if gr is Rect2 and (gr as Rect2).grow(5.0).has_point(Vector2(pl.global_position.x, pl.global_position.z)): return (gr as Rect2).grow(3.0)
		return Rect2()
	var r = z.get("rect")
	return r if r is Rect2 else Rect2()

## fix135 (beta pass 25): a civilian still ran between Vesk and a Roller at a docks fight that is not a "waves" zone (the turbine
## piers' guards, a stray bot). So any live bot within 16 m of Vesk counts as a fight too, and so does a guard rect Vesk stands in.
static func _bots_near(c, pl: Node3D) -> bool:
	if OS.get_cmdline_user_args().has("--no-fix135"): return false
	var pp := pl.global_position
	for b in c.bots:
		var dx: float = (b as Vector3).x - pp.x; var dz: float = (b as Vector3).z - pp.z
		if dx * dx + dz * dz < 256.0 and absf((b as Vector3).y - pp.y) < 6.0: return true
	return false

## refreshed by the crowd every ~0.25 s: fills c.d105 = { on, pl, cam_a, cam_b }
static func refresh(c) -> void:
	var pl: Node3D = Game.player
	if not on() or pl == null or not (fighting() or _bots_near(c, pl)):
		c.d105 = {}
		return
	var cam: Camera3D = c.get_viewport().get_camera_3d() if c.is_inside_tree() else null
	var pp := pl.global_position
	var cp: Vector3 = cam.global_position if cam else pp
	c.d105 = {pl = pp, cam = cp}
	if not (OS.get_cmdline_user_args().has("--no-crowd123") or OS.get_cmdline_user_args().has("--no-crowd123-fight")):
		c.d105.zr = zone_rect()       # crowd123: the fight zone itself (within ZONE_R of Vesk) is kept clear too, not only his 12 m

static func blocked(c, pos: Vector3) -> bool:
	var d: Dictionary = c.d105
	if d.is_empty(): return false
	var pp: Vector3 = d.pl
	if absf(pos.y - pp.y) > 4.0: return false
	var dx := pos.x - pp.x; var dz := pos.z - pp.z
	if dx * dx + dz * dz < FIGHT_R * FIGHT_R: return true
	if d.has("zr") and dx * dx + dz * dz < ZONE_R * ZONE_R and (d.zr as Rect2).has_point(Vector2(pos.x, pos.z)): return true
	for b in c.bots:
		var bx: float = (b as Vector3).x - pos.x; var bz: float = (b as Vector3).z - pos.z
		if bx * bx + bz * bz < BOT_R * BOT_R: return true
	# the camera line (xz): distance from pos to the segment Vesk -> lens
	var cp: Vector3 = d.cam
	var ax := pp.x; var az := pp.z
	var sx := cp.x - ax; var sz := cp.z - az
	var l2 := sx * sx + sz * sz
	if l2 < 0.01: return false
	var u := clampf(((pos.x - ax) * sx + (pos.z - az) * sz) / l2, 0.0, 1.0)
	var qx := ax + sx * u - pos.x; var qz := az + sz * u - pos.z
	return qx * qx + qz * qz < CAM_W * CAM_W

## per person (called from crowd._step once the threat check ran): people inside the area head out of it
static func step(c, p: Dictionary) -> void:
	if c.d105.is_empty(): return
	if p.state == "walk" or p.state == "react" or p.state == "cower" or p.state == "queue":
		if p.get("d105_t", 0.0) > c.t: return
		if not blocked(c, p.pos):
			if p.has("d105_s"): p.erase("d105_s")
			return
		p.d105_t = c.t + 1.5
		if not p.has("d105_s"): p.d105_s = c.t
		# finish the duck, then go (crowd123: but not forever: a bot that keeps passing re-ducks them, so after ~3 s inside they go anyway)
		if p.state == "cower" and p.get("t", 0.0) > 0.0 and p.flee_from != Vector3.ZERO and not (wide() and c.t - p.d105_s > 3.0): return
		c.d105_leave(p)

## the walk goes toward a blocked spot: stop at the edge (called from crowd._follow with the next position)
static func hold(c, p: Dictionary, np: Vector3) -> bool:
	if c.d105.is_empty() or not blocked(c, np) or blocked(c, p.pos): return false
	return true
