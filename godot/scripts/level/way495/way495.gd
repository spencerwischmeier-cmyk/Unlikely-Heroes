extends RefCounted
## way495 (`--no-way495` restores the old behaviour): knowing where to go, checked again with the newest dressing.
## Found with way495_view.gd (how much of each goal beacon scenery hides, in the drawn level), marker369's PLACE probe
## and lost279's walkers. Existing cues only:
##  - LOST? CARD  "Dodger Ping shows the way" came up 15 s after the lost marker (lost279), but the Ping only laid its trail
##                after 45 s without getting closer: pressed when the card asked for it, it answered ALL QUIET with no dots, and
##                was then empty. Now a Ping lays the trail while the card stands and for CARD_KEEP s after it, and while the
##                lost marker is up.
##  - RING        a beacon whose way-in point hangs over the floor (the dish rail's start) stands on that floor.
##  - HIDDEN      from the terrace the gardens' first way-in (tier 3) is behind the shop-houses: 0 % of its beacon seen for half
##                the walk. A way-in up on tier 2, the ledge the double jump lands on, comes before it now (wayfinding.gd VIA).
##  - HOPPING     with several switches to throw (the turbines) the marker aimed at the nearest: walking about between two of
##                them it hopped to and fro (5 times in 7 s). It keeps the one it has until another is KEEP_D m nearer.
static var on: bool = not OS.get_cmdline_user_args().has("--no-way495")
const L279 := preload("res://scripts/level/lost279/lost279.gd")
const CARD_KEEP := 25.0
static var _card_at := -100.0

## lost279.gd ping_stall: the LOST? card was asked for
static func card() -> void:
	_card_at = L279.now()

## dodger_ping.gd _ping: the player is lost (the game said so), so this Ping lays the trail
static func wants_trail(pg: Node) -> bool:
	if not on: return false
	var tn: float = L279.now()
	if pg.get("nudged") == true or (tn >= _card_at and tn - _card_at < CARD_KEEP): return true
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	return wf != null and wf.get("hud_latch") == true and float(wf.get("stall_t")) > L279.AWAY_T

const KEEP_D := 5.0
static var _pick := Vector3.INF

## wayfinding.gd target(): the goal the marker, Ping and Dodger aim at, out of the switches still to throw (`best` = nearest)
static func pick(gs: Array, p: Vector3, best: Vector3) -> Vector3:
	if not on: return best
	var kept := false
	if gs.size() > 1:
		for g: Vector3 in gs: if g.distance_to(_pick) < 0.5: kept = true
	if not kept or _pick.distance_to(p) > best.distance_to(p) + KEEP_D: _pick = best
	return _pick

## wayfinding.gd: where a beacon is stood, set down on the floor when its point hangs up to 1 m over it
static func stand(p: Vector3) -> Vector3:
	if not on or Game.level == null: return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 1.0, 0), 1)
	if Game.player: q.exclude = [Game.player.get_rid()]
	var h := (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or p.y - float(h.position.y) < 0.15: return p
	return Vector3(p.x, h.position.y, p.z)
