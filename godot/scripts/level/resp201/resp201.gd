extends Node
## resp201: knockout and respawn flow (level 1). `--no-resp201` turns it off; `--resp201-test` (resp201_test.gd) checks
## a knockout and a fall in a story zone.
##
## Found with the test (each story zone, a real knockout and a fall mid-fight):
##  - After a knockout, control (and the bots, which hold still while input is locked) came back while the screen
##    was still 65-85% black: Vesk could be hit before the player could see. Now input unlocks once the fade-in is
##    over half way (knockout.gd asks late_unlock()), and Vesk gets GRACE s of cover from the moment he can move.
##  - A bot could be standing on the checkpoint Vesk comes back to (1.3 m at the Roof Gardens, 0.6 m at the Relay
##    Pylon). Bots within ROOM m of the respawn spot now hop back from it (their own startle flinch, a short stun).
##  - Checkpoints without a set facing kept the camera where it was when Vesk went down or fell, so he often came
##    back facing away from the fight (150-160 deg at the Cargo Docks and Container Row after a fall). While a story
##    fight is on, a respawn facing more than TURN deg away from it now turns Vesk and the camera toward the fight
##    (not in set pieces, which restart from their own start and facing).
## Falls keep their instant put-back (no fade): they get the facing, room and cover parts.

const GRACE := 1.5
const ROOM := 6.0
const TURN := 60.0

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-resp201") else 1
	return _on == 1

## knockout.gd: unlock input part-way into the fade-in instead of before it.
static func late_unlock() -> bool:
	return on()

## knockout.gd: unlock input `secs` into the fade-in, unless a cutscene started meanwhile (cutscenes.gd locks input
## itself and unlocks when it ends, so the knockout must not hand control back under it).
static func unlock_after(n: Node, secs: float) -> void:
	var taken := [false]
	var f := func(_id): taken[0] = true
	Game.cutscene_started.connect(f)
	await n.get_tree().create_timer(secs, false, false, true).timeout
	if Game.cutscene_started.is_connected(f): Game.cutscene_started.disconnect(f)
	if taken[0]: return
	Game.input_locked = false

var grace_due := false

func _ready() -> void:
	if not on(): set_physics_process(false); return
	Game.player_respawned.connect(_on_respawn)

func _on_respawn(_p: Vector3) -> void:
	grace_due = true
	call_deferred("_settle")

func _physics_process(_dt: float) -> void:
	if grace_due and not Game.input_locked and Game.combat:
		grace_due = false
		Game.combat.invuln = maxf(Game.combat.invuln, GRACE)

func _settle() -> void:
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	var at := pl.global_position
	_make_room(at)
	_face_fight(pl, at)

func _make_room(at: Vector3) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or not b.has_method("_startle"): continue
		var d: Vector3 = (b as Node3D).global_position - at
		if absf(d.y) > 3.0: continue
		d.y = 0
		if d.length() > ROOM: continue
		if b.has_method("can_startle") and not b.can_startle(): continue
		var away := d.normalized() if d.length() > 0.05 else Vector3.FORWARD
		b._startle(away, 1.0)

## the facing toward the running story fight from `at` (NAN: no fight, or none to turn to)
static func fight_yaw(at: Vector3) -> float:
	var st = Game.story
	if st == null or not st.active or st.index < 0 or st.index >= st.zones.size(): return NAN
	var z: Dictionary = st.zones[st.index]
	if z.get("kind", "") == "setpiece": return NAN     # (set pieces put Vesk back at their own start, facing their own way)
	var goal := Vector3.INF
	var boss: Node = Game.get_tree().get_first_node_in_group("boss")
	if z.get("kind", "") == "boss" and boss is Node3D and not boss.get("dead"): goal = (boss as Node3D).global_position
	elif z.has("rect"): var c: Vector2 = (z.rect as Rect2).get_center(); goal = Vector3(c.x, at.y, c.y)
	if goal == Vector3.INF: return NAN
	var to := goal - at; to.y = 0
	if to.length() < 2.5: return NAN
	return atan2(to.x, to.z)

func _face_fight(pl: CharacterBody3D, at: Vector3) -> void:
	var yaw := fight_yaw(at)
	if is_nan(yaw): return
	var cam = Game.cam if "cam" in Game else null
	var cur: float = float(cam.yaw) if cam and "yaw" in cam else pl.face_yaw
	if absf(rad_to_deg(angle_difference(cur, yaw))) <= TURN: return
	pl.face_yaw = yaw
	if cam and "yaw" in cam:
		cam.yaw = yaw
		if cam.has_method("snap"): cam.snap(pl)
