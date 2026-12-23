extends Node
## chief495: the Crew Chief at the Relay Pylon plays and reads like a mid-boss with two halves (`--no-chief495`).
## chief496 (`--no-chief496` = PC only, as before): phones get it too. There the lane was drawn across the charge instead of
## along it (the Basis.scaled world-axis bug scaled453 fixed on PC only), a charge that caught Vesk still dazed the Chief,
## and a rev off screen had no "!" arrow. Same fight on both; phones get half the steam.
## A child of the Chief (enemy_chief.gd makes it, a handful of one-line hooks there). His health, damage, speeds, wind-up
## times and wave are unchanged. Measured first with chief423's logger (8 bot runs, manager/chief495/report.md): the second
## half used the same moves as the first, most charges ended in a railing and a free double-damage daze, and the order (his
## most used move) did nothing once the rollers were gone, because level 1's stand-in for the squad's welder is a hornet.
##   ENTRANCE   he lands with a thud, megaphone up, and roars at the deck (his first attack comes when it always did)
##   LANE       the charge lane shows what the charge really does: as wide as it hurts, as long as it runs, chevrons
##              rolling the way he'll go, and a bar where it ends (amber: a railing or wall, he'll knock himself silly)
##   HIT        a charge that catches Vesk stops there with a laugh. (He bounced off Vesk as if off a wall: DAZED!, double
##              damage, for landing his hit)
##   OVERTIME   from half health (EVERYBODY IN!): steam off the hat, and his two attacks come in pairs. The first charge
##              brakes just past Vesk instead of ploughing into the railing, then "AGAIN!": a second, full charge with
##              a slightly longer wind-up. The rivet fan is fired twice, each with its own full wind-up
##              (it is also what follows a first charge that leaves a post between him and Vesk)
##   ORDERS     a rally also gets the squad's hornets to line up a shot (their own full aim line); he doesn't stop to
##              shout when nobody is left to hear it
##              He doesn't rev up with a post right in his face either
##   JUNCTION   its floor ring lights up while the Chief stands in reach, as the counterweight's already does
##   MANNER     head down like a bull while he revs, swaying while dazed, a laugh when he lands a hit

const Device := preload("res://scripts/device.gd")
const Look := preload("res://scripts/level/hazards/look.gd")
const CHARGE_V := 11.6         # enemy_chief: SPEED * 2.9
const BODY := 0.9              # how far his front reaches past his centre
const LANE_W := 2.3            # hurts within 1.5 m of his line, less Vesk's own half-width
const PAST := 1.4              # an overtime first charge brakes this far past Vesk
const MIN_RUN := 2.0           # ...but always runs at least this far
const AGAIN_T := 0.35          # the second charge winds up this much longer: he may be behind Vesk's camera (the HUD's "!" points)
const TURN_WAIT := 0.8         # how long he waits for his turn to shoot before he gives the second fan up
const ENTRANCE := 0.9
const RING_ON := "glow:#a8f6ff:5"
const RING_IDLE := "glow:#2aa6c8:1.4"

static var ON := not OS.get_cmdline_user_args().has("--no-chief495")
static var PHONE_ON := not OS.get_cmdline_user_args().has("--no-chief496")
static var LOG := OS.get_cmdline_user_args().has("--chief495-log")

var chief: Node3D
var second := false            # the pair's second attack is under way (or just done)
var brake := false             # this charge stops short
var drawn_at := Vector3.ZERO   # f760: where he stood when the lane was drawn
var run_len := 12.8            # how far this charge goes
var wall := false              # it ends in something solid
var bar: MeshInstance3D
var chevs: Array = []
var fx_mat: StandardMaterial3D
var bar_mat: StandardMaterial3D
var laugh_t := 0.0
var horn_t := 0.0
var steam_t := 0.0
var look_t := 0.0
var fan_t := 0.0               # seconds since a fan could still land
var lit: Array = []
var told_overtime := false
var stats := {"pairs_charge": 0, "pairs_fan": 0, "hornet_orders": 0, "bowled": 0}

static func attach(c: Node3D) -> Node:
	if not ON or (Device.phone() and not PHONE_ON): return null
	var n: Node = (load("res://scripts/level/chief495/chief495.gd") as Script).new()
	n.name = "Chief495"; n.set("chief", c)
	c.add_child(n)
	return n

func _ready() -> void:
	fx_mat = _mat(Color(1.0, 0.45, 0.25, 0.0)); bar_mat = _mat(Color(1, 0.2, 0.12, 0.0))
	var cm := _chevron()
	for i in 3: chevs.append(_piece(cm, fx_mat))
	var bm := BoxMesh.new(); bm.size = Vector3(LANE_W, 0.03, 0.28)
	bar = _piece(bm, bar_mat)
	(chief.lane.mesh as BoxMesh).size.x = LANE_W
	Game.combat_event.connect(_on_event)
	Game.player_hit_from.connect(_on_hurt)

func _exit_tree() -> void:
	_light([])
	if LOG: print("[chief495] ", JSON.stringify(stats))

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_color = c
	return m

func _piece(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.top_level = true; mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## a flat arrowhead pointing down -Z (looking_at's forward)
static func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := LANE_W * 0.36
	for s in [-1.0, 1.0]:
		var a := Vector3(0, 0, -0.45); var b := Vector3(w * s, 0, 0.2); var c := Vector3(w * s, 0, 0.5); var d := Vector3(0, 0, -0.15)
		for v in [a, b, c, a, c, d]: st.set_normal(Vector3.UP); st.add_vertex(v)
	return st.commit()

func overtime() -> bool:
	return chief.reinforced and not chief.dead

# ------------------------------------------------------------------ hooks (enemy_chief.gd)
## he touches down (once): the entrance. The time he stands there comes off his first stroll
func land() -> void:
	chief.brain_t = ENTRANCE; horn_t = ENTRANCE; chief.pop = 1.0
	var g: Vector3 = chief.global_position + Vector3(0, 0.1, 0)
	FX.ring(g, Color(1, 0.75, 0.3), 1.4); FX.dust(g, 12, 1.5); FX.shake(0.6)
	Snd.at("chars_grudd_stomp", g, -5, 0.05, 0.1); Snd.at("crew_whistle", chief.center(), 0, 0.05, 0.1)

func first_roam() -> float:
	return maxf(0.2, 1.2 - ENTRANCE)

## is there anyone to give an order to (or anyone left to whistle in)?
func order_ok() -> bool:
	return chief.rally_calls < 3 or chief.squad.any(func(b): return is_instance_valid(b) and not b.dead)

## a post or a railing right in front of him on the way to Vesk: he wouldn't get going, so he picks something else
func no_room() -> bool:
	var to: Vector3 = chief.player.global_position - chief.global_position; to.y = 0
	return to.length() > 0.1 and _free(to.normalized(), MIN_RUN) < MIN_RUN - 0.05

## the rev has begun (charge_dir is set): work out how this charge ends, and draw it
func lane_set() -> void:
	brake = overtime() and not second
	var dir: Vector3 = chief.charge_dir
	run_len = CHARGE_V * chief.CHARGE_T
	var free := _free(dir, run_len)
	wall = free < run_len - 0.05
	run_len = minf(run_len, free)
	if brake:
		var to: Vector3 = chief.player.global_position - chief.global_position; to.y = 0
		var stop := maxf(MIN_RUN, to.length() + PAST)
		if wall: stop = minf(stop, free - 0.35)      # on the brakes just short of the railing
		if stop < 1.0: brake = false                 # no room to run at all: an ordinary charge
		else:
			run_len = minf(run_len, stop); wall = false
	_draw_lane()
	if LOG: print("[chief495] lane %.1f m wall %s brake %s second %s" % [run_len, wall, brake, second])

## the lane and its end bar, from where he stands
func _draw_lane() -> void:
	var dir: Vector3 = chief.charge_dir
	var n := run_len + BODY
	var at: Vector3 = chief.global_position
	chief.lane.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).scaled_local(Vector3(1, 1, n)), Vector3(at.x, at.y + 0.05, at.z) + dir * n * 0.5)
	bar.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(at.x, at.y + 0.075, at.z) + dir * (n - 0.14))
	bar_mat.albedo_color = Color(1.0, 0.72, 0.15, 0.85) if wall else Color(1.0, 0.25, 0.15, 0.6)
	bar.visible = true
	drawn_at = at

## f760: he has been shoved (Vesk runs into him) since the lane was drawn: it starts from where he is now, the same way, and
## ends where he'll really end up from here
func lane_follow() -> void:
	var at: Vector3 = chief.global_position
	if Vector2(at.x - drawn_at.x, at.z - drawn_at.z).length() < 0.1: return
	var far := run_len if brake else CHARGE_V * float(chief.CHARGE_T)
	var free := _free(chief.charge_dir, far + 0.35)
	if brake: run_len = clampf(free - 0.35, 0.3, far)
	else: run_len = minf(far, free); wall = free < far - 0.05
	_draw_lane()

## how far his body can go that way before something solid, or the edge of the fight, stops him
func _free(dir: Vector3, far: float) -> float:
	var sh := SphereShape3D.new(); sh.radius = 0.55 * chief.SCALE - 0.06
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.exclude = [chief.get_rid(), chief.player.get_rid()]
	q.transform = Transform3D(Basis(), chief.global_position + Vector3(0, 0.55 * chief.SCALE + 0.08, 0))
	q.motion = dir * far
	return far * chief.get_world_3d().direct_space_state.cast_motion(q)[0]

## the only thing he ran into is Vesk: he has landed his hit and stops there (it used to count as hitting a wall, so a
## charge that caught Vesk knocked the Chief silly)
func bowled_over() -> bool:
	if not chief.charge_hit or not chief.is_on_wall(): return false
	var vesk := false
	for i in chief.get_slide_collision_count():
		var c: KinematicCollision3D = chief.get_slide_collision(i)
		if c.get_collider() == chief.player: vesk = true
		elif absf(c.get_normal().y) < 0.5: return false
	if vesk: stats.bowled += 1
	return vesk

func charge_time() -> float:
	return run_len / CHARGE_V if brake else chief.CHARGE_T

## a charge has run out without hitting anything solid: true = he's going again
func charge_again() -> bool:
	if not brake or chief.charge_hit: second = false; return false
	if no_room():      # a post between him and Vesk now: rivets instead (fan_again takes it from here)
		second = false; chief.velocity = Vector3.ZERO
		chief.brain = "fan"; chief.brain_t = 0.0
		return true
	second = true; stats.pairs_charge += 1
	var g: Vector3 = chief.global_position
	chief.velocity = Vector3.ZERO
	FX.dust(g + chief.charge_dir * 0.8, 9, 1.2, chief.charge_dir + Vector3.UP * 0.5, 40.0)
	chief._start_rev()
	chief.brain_t += AGAIN_T
	_say("AGAIN!")
	return true

## a fan has been fired: true = the second one is winding up, or he is waiting his turn to (shots are never on the same beat)
func fan_again() -> bool:
	if not overtime() or second or chief.brain_t < -TURN_WAIT: second = false; return false
	if not chief.combat.claim_aim(chief, chief.FAN_WIND + chief.WIND + 0.2): return true
	second = true; stats.pairs_fan += 1
	chief.brain = "fan_wind"; chief.brain_t = chief.FAN_WIND
	if not chief.no_tells: Snd.at("hook_lock", chief.center(), -6, 0.05, 0.05)
	_say("AGAIN!")
	return true

func _say(w: String) -> void:
	if chief.combat: chief.combat.float_text(chief.center() + Vector3(0, 1.6, 0), w, Color(1, 0.8, 0.25), 58)

# ------------------------------------------------------------------ events
func _on_event(kind: String, _at: Vector3) -> void:
	if chief.dead: return
	match kind:
		"chief_rally":
			# the hornets take the order too: a shot lined up now, with the whole aim line first (they still wait their turn)
			for b in chief.squad:
				if not is_instance_valid(b) or b.dead or b.kind() != "hornet" or b.aiming or b.retreat_t > 0.0: continue
				if float(b.fire_t) > b.AIM_T + 0.15:
					b.fire_t = b.AIM_T + 0.15; b.pop = 0.6; stats.hornet_orders += 1
					FX.sparks(b.center(), Color(1, 0.7, 0.2), 8, 3.0)

func _on_hurt(from: Vector3) -> void:
	if chief.dead: return
	if (chief.brain == "charge" and from.distance_to(chief.global_position) < 2.6) or (fan_t > 0.0 and chief.brain in ["fan", "roam"]):
		fan_t = 0.0; laugh_t = 1.0
		Snd.at("a35_crew_beep_b", chief.center(), 1, 0.05, 0.5)

# ------------------------------------------------------------------ per tick (after the Chief's own)
func _physics_process(dt: float) -> void:
	if chief.dead or chief.paused(): return
	var br: String = chief.brain
	if br in ["dazed", "order", "shield"] or (br == "roam" and chief.brain_t > 0.0): second = false
	if br == "fan" and chief.shoot_t >= 0.0: fan_t = 1.6
	fan_t -= dt; laugh_t -= dt; horn_t -= dt
	_lane(br)
	_manner(br, dt)
	if overtime():
		if not told_overtime:
			told_overtime = true
			FX.ring(chief.global_position + Vector3(0, 0.1, 0), Color(1, 0.45, 0.2), 1.5)
			Snd.at("chars_grudd_steam", chief.center(), -11, 0.05, 0.5)
		steam_t -= dt
		if steam_t <= 0.0:
			steam_t = 1.1 if Device.phone() else 0.55
			FX.puff(chief.center() + Vector3(0, 1.0, 0), Color(0.95, 0.93, 0.9))
	look_t -= dt
	if look_t <= 0.0: look_t = 0.15; _junctions()

func _lane(br: String) -> void:
	var on: bool = br == "rev"
	if bar.visible != on: bar.visible = on
	for c in chevs: if c.visible != on: c.visible = on
	if not on: return
	var k := 1.0 - clampf(chief.brain_t / chief.REV_T, 0.0, 1.0)
	fx_mat.albedo_color.a = 0.35 + 0.5 * k
	var dir: Vector3 = chief.charge_dir
	var g: Vector3 = chief.global_position; g.y = chief.lane.global_position.y + 0.02
	var b := Basis.looking_at(dir, Vector3.UP)
	for i in chevs.size():
		var u := fposmod(k * 1.5 + float(i) / chevs.size(), 1.0)
		chevs[i].global_transform = Transform3D(b, g + dir * (BODY + u * maxf(0.0, run_len - 0.6)))

## how he carries himself: the head only (the base roller resets none of the roll, and eases the nod itself)
func _manner(br: String, dt: float) -> void:
	var cap: Node3D = chief.cap
	if cap == null: return
	var t: float = chief.t
	var roll := 0.0; var nod := INF
	match br:
		"rev": nod = 0.34
		"dazed": roll = sin(t * 7.0) * 0.28
		"order": nod = -0.16
	if laugh_t > 0.0 and br != "rev": nod = -0.14 + 0.2 * absf(sin(t * 13.0))
	if horn_t > 0.0: nod = -0.2
	cap.rotation.z = lerpf(cap.rotation.z, roll, 1.0 - exp(-9.0 * dt))
	if nod != INF: cap.rotation.x = lerpf(cap.rotation.x, nod, 1.0 - exp(-18.0 * dt))
	if horn_t > 0.0 and chief.horn: chief.horn.rotation.x = lerpf(chief.horn.rotation.x, -0.9, 1.0 - exp(-22.0 * dt))

## the cable junctions he is standing in reach of, and Vesk isn't
func _junctions() -> void:
	var now: Array = []
	var pp: Vector3 = chief.player.global_position
	for h in get_tree().get_nodes_in_group("hazard"):
		if not h.has_method("shock") or not h.has_method("reach") or not (h.get("ring") is MeshInstance3D) or h.get("state") != "ready": continue
		var hp: Vector3 = (h as Node3D).global_position
		var cp: Vector3 = chief.global_position
		if absf(cp.y - hp.y) < 2.0 and Vector2(cp.x - hp.x, cp.z - hp.z).length() < h.reach() and Vector2(pp.x - hp.x, pp.z - hp.z).length() > h.reach(): now.append(h)
	_light(now)

func _light(now: Array) -> void:
	for h in lit:
		if is_instance_valid(h) and not now.has(h) and h.state == "ready": h.ring.material_override = Look.mat(RING_IDLE)
	for h in now: h.ring.material_override = Look.mat(RING_ON)
	lit = now
