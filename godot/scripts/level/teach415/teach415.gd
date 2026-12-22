extends Node
## teach415 (`--no-teach415` turns it off): each new move or enemy is shown before it's demanded. Only the order and
## timing of teaching moments the game already has; no new cards, lines, signs or enemy changes.
##   RED RING card (junk_opening's "RED RING = BOOM"): it was asked for the moment the first roller lit its fuse, and a
##     fuse is 0.8 s to the blast, so the card turned up as (or after) Vesk was hit. A player who wrenched every junkyard
##     roller before it fused never got the card at all, and met the first fuse in the Dock Plaza untaught. Now the
##     junkyard asks for it as the first roller rolls in on Vesk (within NEAR m, chasing), so it is up 1-2 s before a
##     ring can appear; in any later fight the same card is asked for the same way if it was never shown.
##   TURN THE YARD ON IT (crane_finale's magnet box / latch card): it went straight to hud.toast() during the Crane Bot
##     fight, and hud93 holds every non-essential tip card while a boss bar is up and drops it after 20 s, so it never
##     showed. It now goes through the teaching director as a fight card (fight_ok, prio 1), as the fight's other cards do.
##   SEE THAT GLINT? (teach27's Work Crew rivet card): asked for when the first glint lit, so it came 0.2-0.5 s before the
##     rivet hit. Now it may be asked for as soon as a crew member is on screen within 22 m (teach27's own spacing,
##     quiet and director rules still apply), so it is usually up before the first glint.
## `--teach415-log=<tsv>` is the logger (teach415_log.gd, tools/teach415_sum.py).

const Teach := preload("res://scripts/systems/teach.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")

static var ON: bool = not OS.get_cmdline_user_args().has("--no-teach415")
const NEAR := 8.0          # m: a chasing roller this close is about to reach Vesk (it fuses at 1.9 m, ~1-2 s later)
const FUSE_KEY := "junk_fuse"

## junk_opening: a roller that should bring the RED RING card up now (it is rolling in on Vesk)
static func roller_close(b: Node) -> bool:
	if not ON or not (b is Node3D) or Game.player == null: return false
	if b.get("plated") == true or str(b.get("state")) != "chase": return false
	if not b.has_method("kind") or b.kind() != "roller": return false
	var bp: Vector3 = (b as Node3D).global_position
	var pp: Vector3 = Game.player.global_position
	return bp.distance_to(pp) < NEAR and absf(bp.y - pp.y) < 2.0

## teach27: a Work Crew member in view and in range, before its first glint: the SEE THAT GLINT? card may come now
## (it was asked for as the first glint lit, 0.4-0.7 s before the rivet, so it landed with the hit)
static func crew_ahead(b: Node, d: float) -> bool:
	if not ON or d > 22.0 or b.get("dead") == true or not ("glint" in b): return false   # a riveter (its glint is made on its first wind-up)
	var cam := (b as Node3D).get_viewport().get_camera_3d() if b is Node3D else null
	return cam != null and cam.is_position_in_frustum((b as Node3D).global_position + Vector3(0, 1.0, 0))

## teach27 cards that warn of a hit coming (the rivet glint): they skip teach27's 45 s spacing between its own
## cards and its 6 s quiet after other teaching (the director's 2 s fight gap still applies). Beta pass 57: COOL
## THE COILS showed at 34.9 s in Container Row, so the glint card was held until 79.9 s and the row cleared at 65.5 s.
static func urgent(what: String) -> bool:
	return ON and what == "glint"

## the RED RING card, worded as junk_opening words it
static func fuse_card() -> float:
	var how := HintDev.pick({ kb = "Step out of the ring, or swing first (F): the wrench bats the Roller back at its friends.",
		pad = "Step out of the ring, or swing first ({melee}): the wrench bats the Roller back at its friends.",
		touch = "Step out of the ring, or HIT it first: the wrench bats the Roller back at its friends." })
	Game.hud.toast("RED RING = BOOM", how, Color(1.0, 0.45, 0.3), 4.5)
	return 4.5

## crane_finale: the yard card through the director (returns true when it took it)
static func yard_card(title: String, sub: String, col: Color, secs: float) -> bool:
	if not ON or not Teach.on(): return false
	Teach.request("t415_yard", func(): Game.hud.toast(title, sub, col, secs); return secs,
		{ prio = 1, fight_ok = true, talk_ok = true, ttl = 20.0, dur = secs, persist = false })
	return true

# ---------------------------------------------------------------- the later-fight fallback for the RED RING card
var _tick := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	if Teach.seen(FUSE_KEY) or Game.hud == null: return
	var st = Game.story
	if st == null or st.current_id() == "junkyard": return   # the junkyard asks for it itself
	# any roller rolling in (story waves, the gate set piece's crews, route skirmishes all spawn into "bots")
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("dead") != true and roller_close(b):
			Teach.request(FUSE_KEY, fuse_card, { prio = 0, fight_ok = true, talk_ok = true, ttl = 14.0, dur = 4.5 })
			return
