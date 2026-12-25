extends "res://scripts/enemy_crew_roller.gd"
## Crew Chief: Grudd Works' site foreman, a big Work-Crew Roller with a beacon on its hard hat, a
## megaphone and a "CHIEF" stencil. A mini-boss (boss bar) that drops in with its own squad (two
## Scrap Rollers and a Spot Welder) and runs them:
##   Rivet fan   the hat beacon flashes red and the riveter cocks back (~1 s), then three rivets in a fan
##   Bulldoze    it revs in place, spitting dust, while a red lane shows on the floor (~0.9 s), then charges
##               down the lane. Step aside. If it slams into a railing or wall it's dazed for a moment
##               (stars, takes double damage)
##   Orders      it lifts the megaphone and shouts (~0.7 s): RALLY! (its rollers speed up and glow, and a
##               fresh one is whistled in if the squad is short) or WELD IT! (its welder welds right now)
##   Half health "EVERYBODY IN!": two more rollers drop in (once)
##   Defeat      the hat flies off, the squad panics and scatters (they pop; runaways drop nothing)
## Kit (chars/chief_kit.gd, 2026-11-29; `--no-chief-kit` and finer flags there): HOLD THE LINE (a hoarding panel
## that bolts clang off: flank it, Vent Lance it, smash it, ping it), MEDIC! (a Patch Drone low on health), and
## reactions to the Relay Pylon's cable junction / counterweight / cover (level/hazards/pylon_kinds.gd).
## Spawned by main.spawn_bot("chief", ...); `--no-crew-chief` spawns an ordinary Work Crew instead.

const NAME := "CREW CHIEF"
const CHIEF_HP := 40.0
const SCALE := 1.75
const FAN_WIND := 0.4      # beacon flashing before the riveter starts cocking (then WIND 0.6)
const REV_T := 0.9
const CHARGE_T := 1.1
const ORDER_T := 0.7
const Kit := preload("res://scripts/chars/chief_kit.gd")
const F760 := preload("res://scripts/level/f760/f760.gd")     # f760: no unfair hits

var brain := "intro"       # intro, roam, fan_wind, fan, rev, charge, dazed, order, dying
var brain_t := 1.2
var squad: Array = []
var orders := 0
var rally_calls := 0
var reinforced := false
var fan := false
var charge_dir := Vector3.FORWARD
var charge_hit := false
var lane: MeshInstance3D
var lane_mat: StandardMaterial3D
var beacon_mat: StandardMaterial3D
var beacon: Node3D
var horn: Node3D
var order_kind := ""
var last_pick := ""
var dust_t := 0.0
var announced := false
var squad_spawned := false
var kit: Node = null           # chars/chief_kit.gd (null with --no-chief-kit)
var x495: Node = null          # chief495: entrance, honest charge lane, overtime pairs (null with --no-chief495 / phones)
var charge_len := CHARGE_T     # this charge's run time

func _ready() -> void:
	super._ready()
	hp = CHIEF_HP; max_hp = CHIEF_HP; nuts = 16     # the wave pays what the two hornets it replaced did
	model_scale = SCALE
	burst_scale = 1.6; scrap_count = 18
	stagger_time = 0.12
	react_mass = 2.5     # flinches, but no staggers, wear or ledge falls (it has a boss bar)
	turn_max = deg_to_rad(230.0)     # foes21: a big, heavy head turns slower (chars/foes21.gd, `--no-turn-weight`)
	for c in get_children():
		if c is CollisionShape3D:
			var sh := SphereShape3D.new(); sh.radius = 0.55 * SCALE
			c.shape = sh; c.position.y = 0.55 * SCALE
	var head: Node3D = cap if cap else model
	# hat beacon (flashes red for the rivet fan), a megaphone on the left, a stencil on the hat
	beacon = Node3D.new(); beacon.position = Vector3(0, 1.08, 0); head.add_child(beacon)
	add_prop(beacon, cyl(0.07, 0.06, 0.09), Color(0.17, 0.19, 0.22), Vector3.ZERO, Vector3.ZERO, 0.7)
	beacon_mat = add_prop(beacon, ball_mesh(0.085), Color(1, 0.55, 0.1), Vector3(0, 0.08, 0), Vector3.ZERO, 0.0, 3.0).material_override
	# the megaphone: held out at its side, bell turned outward so the cone reads in silhouette
	var holder := Node3D.new(); holder.position = Vector3(0.55, 0.5, 0.05); holder.rotation.y = 0.75; head.add_child(holder)
	horn = Node3D.new(); holder.add_child(horn)
	add_prop(horn, cyl(0.035, 0.16), Color(0.2, 0.2, 0.22), Vector3(0, -0.08, 0), Vector3.ZERO, 0.6)
	add_prop(horn, cyl(0.05, 0.12), Color(0.85, 0.2, 0.12), Vector3(0, 0.02, 0.02), Vector3(PI / 2, 0, 0), 0.3)
	var k511 := preload("res://scripts/level/kit511/kit511.gd")     # kit511: a hollow bell with a rolled rim
	add_prop(horn, k511.horn(0.17, 0.05, 0.32) if k511.ON else cyl(0.17, 0.32, 0.05), Color(0.95, 0.95, 0.92), Vector3(0, 0.02, 0.24), Vector3(PI / 2, 0, 0), 0.3)
	add_prop(horn, k511.rim(0.17, 0.016) if k511.ON else cyl(0.175, 0.035), Color(0.85, 0.2, 0.12), Vector3(0, 0.02, 0.4), Vector3(PI / 2, 0, 0), 0.3)
	if cap == null or not preload("res://scripts/level/g1146/g1146.gd").paint_name(head):     # g1146: painted on the helmet on PC
		var lbl := Label3D.new(); lbl.text = "CHIEF"; lbl.font_size = 40; lbl.outline_size = 8
		lbl.modulate = Color(0.1, 0.1, 0.1); lbl.outline_modulate = Color(1, 0.85, 0.3)
		lbl.position = Vector3(0, 0.95, 0.43); lbl.rotation.x = -0.45; lbl.pixel_size = 0.004
		head.add_child(lbl)
	lane_mat = StandardMaterial3D.new(); lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; lane_mat.albedo_color = Color(1, 0.2, 0.12, 0.0)
	lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lm := BoxMesh.new(); lm.size = Vector3(1.7, 0.02, 1.0)
	lane = MeshInstance3D.new(); lane.mesh = lm; lane.material_override = lane_mat; lane.top_level = true; lane.visible = false
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lane)
	_fix_drop.call_deferred()
	if not Kit.off():
		kit = Kit.new(); kit.name = "ChiefKit"; kit.chief = self
		add_child(kit)
	x495 = preload("res://scripts/level/chief495/chief495.gd").attach(self)

func center() -> Vector3:
	return global_position + Vector3(0, 0.55 * SCALE, 0)

## main.spawn_bot drops it from 12 m up: on the Relay Pylon half the deck is roofed by the pylon top (23),
## so make sure it (and its squad, _call_in) comes down under open sky, not onto that roof.
func _fix_drop() -> void:
	if dead or not is_inside_tree(): return
	var fy := global_position.y - 12.0
	var q := _open_drop(global_position - Vector3(0, 12.0, 0), fy, 12.0)
	global_position = Vector3(q.x, global_position.y, q.z)

## p itself if nothing is overhead and there's floor under it, else the nearest such spot in the zone
func _open_drop(p: Vector3, fy: float, h: float) -> Vector3:
	for pass_ in 2:     # first try to keep 3.5 m off Vesk, then anywhere
		for ring in [0.0, 1.5, 3.0, 4.5, 6.0, 7.5]:
			for k in (1 if ring == 0.0 else 8):
				var a: float = k * TAU / 8.0
				var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * float(ring)
				if zone.size.x > 0.0 and not zone.grow(-1.6).has_point(Vector2(q.x, q.z)): continue
				if pass_ == 0 and player and Vector2(player.global_position.x - q.x, player.global_position.z - q.z).length() < 3.5: continue
				if _drop_ok(q, fy, h): return Vector3(q.x, p.y, q.z)
	return p

## nothing overhead (a roof, a railing top) and flat floor at its own height under all of it (not a crate, a
## hazard box or the deck edge)
func _drop_ok(q: Vector3, fy: float, h: float) -> bool:
	var space := get_world_3d().direct_space_state
	for o in [Vector3.ZERO, Vector3(1.7, 0, 0), Vector3(-1.7, 0, 0), Vector3(0, 0, 1.7), Vector3(0, 0, -1.7),
			Vector3(1.2, 0, 1.2), Vector3(-1.2, 0, 1.2), Vector3(1.2, 0, -1.2), Vector3(-1.2, 0, -1.2)]:
		var up := PhysicsRayQueryParameters3D.create(Vector3(q.x, fy + 3.0, q.z) + o, Vector3(q.x, fy + h + 1.0, q.z) + o); up.collision_mask = 1
		var dn := PhysicsRayQueryParameters3D.create(Vector3(q.x, fy + 3.0, q.z) + o, Vector3(q.x, fy - 0.8, q.z) + o); dn.collision_mask = 1
		var hit := space.intersect_ray(dn)
		if not space.intersect_ray(up).is_empty() or hit.is_empty() or absf(float(hit.position.y) - fy) > 0.3: return false
	return true

func can_startle() -> bool:
	return false

func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	# a pylon hazard (systems/hazards.gd hurt_bot tags the bot just before the hit)
	var env := has_meta("env_ms") and preload("res://scripts/level/f939/f939.gd").ms() - int(get_meta("env_ms")) < 40
	if kit and not env: amount = kit.on_damage(amount, point, dir)
	if brain == "dazed": amount *= 2.0
	var killed := super.damage(amount, point, dir)
	if env and has_meta("hz_word"):
		var w: String = get_meta("hz_word"); remove_meta("hz_word")
		if kit and not killed: kit.on_hazard(w)
	Game.boss_health.emit(NAME, maxf(0.0, hp / max_hp))
	if not killed and not reinforced and hp <= max_hp * 0.5: _reinforce()
	return killed

## Patch Drone repair: only what its call-in's budget allows, shown on the boss bar
func patch_heal(n: float) -> void:
	if kit: n = kit.heal_take(n)
	if n <= 0.0: return
	hp = minf(max_hp, hp + n)
	Game.boss_health.emit(NAME, maxf(0.0, hp / max_hp))

func knock(v: Vector3) -> void:
	if brain == "charge": return       # a bulldozer doesn't get pushed around
	velocity += v * 0.6
	stun = maxf(stun, stagger_time)

## f760: the single rivet over his panel leaves from his side of any cover too
func _rivet_from() -> Vector3:
	return F760.muzzle(self, super._rivet_from())

## The crew roller's rivet: one shot, or three in a fan for the chief's own attack.
func _shoot() -> void:
	if not fan: super._shoot(); return
	fan = false
	var muzzle: Node3D = model.find_child("crew_muzzle", true, false)
	var from: Vector3 = muzzle.global_position if muzzle else center() + Vector3(0, 0.5, 0)
	from.y = maxf(from.y, global_position.y + 1.4)
	from = F760.muzzle(self, from)     # f760: from his side of any cover he stands against
	var to := player.global_position + Vector3(0, 0.9, 0)
	var d := to - from; d.y = 0
	var side := Vector3(-d.z, 0, d.x).normalized()
	for k in [-1, 0, 1]:
		combat.enemy_shot(from, to + side * (k * maxf(1.6, d.length() * 0.2)))
	FX.sparks(from, Color(1, 0.7, 0.3), 12, 4.0)
	pop = 0.6

func _physics_process(dt: float) -> void:
	if dead: return
	if not paused():
		_brain(dt)
		if kit: kit.tick(dt)
	super._physics_process(dt)
	# beacon: slow amber turn, red strobe while winding the fan
	if beacon_mat:
		if brain == "fan_wind" or (brain == "fan" and shoot_t >= 0.0):
			beacon_mat.emission = Color(1, 0.12, 0.08)
			# flashing lights reduced: the beacon glows red and swells slowly (the red still reads as the tell)
			Game.glow(beacon_mat, 4.0 + 1.5 * sin(t * 4.0) if Game.reduce_flash else 3.0 + 9.0 * maxf(0.0, sin(t * 30.0)))
		else:
			beacon_mat.emission = Color(1, 0.55, 0.1); Game.glow(beacon_mat, 1.5 + 3.0 * maxf(0.0, sin(t * 5.0)))
	if horn:
		var up := brain == "order"
		horn.rotation.x = lerpf(horn.rotation.x, -0.9 if up else 0.0, 1.0 - exp(-10.0 * dt))

func _brain(dt: float) -> void:
	var pp := player.global_position
	var to := pp - global_position; to.y = 0
	var dist := to.length()
	brain_t -= dt
	squad = squad.filter(func(b): return is_instance_valid(b) and not b.dead)
	match brain:
		"intro":
			has_goal = false
			if is_on_floor() and not squad_spawned: _spawn_squad()
			if brain_t <= 0.0 and is_on_floor(): _roam(x495.first_roam() if x495 else 1.0)
		"roam":
			# stomp about at mid range, facing Vesk
			var want := 6.5
			var g := global_position + (to.normalized() * (dist - want) if dist > 0.1 else Vector3.ZERO)
			g += Vector3(-to.z, 0, to.x).normalized() * 1.5 * sin(t * 0.7)
			goal = g; has_goal = true; speed_mul = 0.8; face_dir = Vector3.ZERO
			if brain_t <= 0.0 and stun <= 0.0: _pick()
		"fan_wind":
			has_goal = false
			if brain_t <= 0.0:
				brain = "fan"; fan = true; shoot_t = WIND; brain_t = WIND + 0.4
				Snd.at("crane_warn", center(), -8, 0.1, 0.1)
		"fan":
			has_goal = false
			if brain_t <= 0.0:
				if x495 and x495.fan_again(): return
				_roam(randf_range(1.2, 2.0))
		"rev":
			has_goal = false; velocity.x *= 0.8; velocity.z *= 0.8
			face_dir = charge_dir
			if F760.ON and x495: x495.lane_follow()     # f760: Vesk can shove him about; his lane goes with him
			# lane telegraph, pulsing brighter as it is about to go
			var k := 1.0 - clampf(brain_t / REV_T, 0.0, 1.0)
			lane_mat.albedo_color.a = 0.15 + 0.35 * k * (0.7 + 0.3 * preload("res://scripts/level/a11y495/a11y495.gd").wave(t, 25.0))
			preload("res://scripts/level/lane517/lane517.gd").paint(lane, lane_mat.albedo_color.a, k)     # lane517: crisp lane with a running fill
			dust_t -= dt
			if dust_t <= 0.0:
				dust_t = 0.12
				FX.dust(global_position - charge_dir * 0.8 + Vector3(0, 0.1, 0), 3, 0.8, -charge_dir + Vector3.UP * 0.4, 40.0)
			if ball: ball.rotate(Vector3(charge_dir.z, 0, -charge_dir.x).normalized(), dt * 25.0)
			if brain_t <= 0.0:
				charge_len = x495.charge_time() if x495 else CHARGE_T
				brain = "charge"; brain_t = charge_len; charge_hit = false
				lane.visible = false
				Snd.at("crane_move", center(), -2, 0.1, 0.1)
				Snd.at("chars_crew_grumble", center(), -2, 0.1, 0.1)
		"charge":
			goal = global_position + charge_dir * 6.0; has_goal = true; speed_mul = 2.9; face_dir = charge_dir
			velocity.x = charge_dir.x * SPEED * 2.9; velocity.z = charge_dir.z * SPEED * 2.9
			var dp := pp - global_position
			if not charge_hit and Vector2(dp.x, dp.z).length() < 1.5 and absf(dp.y) < 1.6:
				charge_hit = true
				combat.hurt_player(1, global_position - charge_dir * 0.5)
				player.velocity.y = maxf(player.velocity.y, 3.0)     # a bump, not a launch: the pylon deck is small
				FX.shake(0.8)
			if x495 and x495.bowled_over(): brain_t = 0.0     # that was Vesk, not a wall
			elif is_on_wall() and brain_t < charge_len - 0.1:
				if kit: kit.crash(global_position + charge_dir * 1.0)
				_daze(); return
			if brain_t <= 0.0:
				has_goal = false
				if x495 and x495.charge_again(): return
				_roam(randf_range(1.0, 1.6))
		"dazed":
			has_goal = false
			if randf() < 0.3: FX.sparks(center() + Vector3(0, 0.9, 0), Color(1, 0.95, 0.5), 2, 1.5)
			if brain_t <= 0.0: _roam(1.0)
		"order":
			has_goal = false; face_dir = Vector3.ZERO
			if brain_t <= 0.0: _give_order(); _roam(randf_range(1.0, 1.6))
		"shield":
			# shove forward behind the panel (the kit pops rivets over the top), stopping short of Vesk
			face_dir = to.normalized() if dist > 0.1 else face_dir
			goal = global_position + (to.normalized() * (dist - 3.2) if dist > 3.4 else Vector3.ZERO); has_goal = dist > 3.4
			speed_mul = 0.3
			if not kit or not kit.shield_up(): _roam(randf_range(0.8, 1.2))
			elif brain_t <= 0.0: kit.lower(); _roam(randf_range(1.0, 1.4))

func _roam(secs: float) -> void:
	brain = "roam"; brain_t = secs; speed_mul = 0.8; stagger_time = 0.12

## Next move: never the same twice running; orders come up when it has a squad to order about.
func _pick() -> void:
	var opts := ["fan", "charge"]
	if not squad.is_empty() or orders % 2 == 0:
		if x495 == null or x495.order_ok(): opts.append("order")
	if kit and kit.can_shield() and last_pick != "": opts.append("shield")
	opts.erase(last_pick)
	if x495 and opts.has("charge") and x495.no_room():
		opts.erase("charge")
		if opts.is_empty(): brain_t = 0.4; return
	var p: String = opts.pick_random()
	if kit and kit.force == "shield" and opts.has("shield"): p = "shield"
	last_pick = p
	if Engine.has_meta("et_log"): print("[chief] %s (hp %.0f, squad %d)" % [p, hp, squad.size()])
	match p:
		"fan":
			if not combat.claim_aim(self, FAN_WIND + WIND + 0.2): brain_t = 0.4; return
			brain = "fan_wind"; brain_t = FAN_WIND
			if not no_tells: Snd.at("hook_lock", center(), -6, 0.05, 0.05)
		"charge": _start_rev()
		"shield":
			brain = "shield"; brain_t = kit.shield_time() + Kit.RAISE_T; has_goal = false
			kit.raise()
		"order":
			brain = "order"; brain_t = ORDER_T; orders += 1
			var welder_up := squad.any(func(b): return b.kind() == "welder")
			order_kind = "weld" if welder_up and (orders % 2 == 0 or randf() < 0.4) else "rally"
			if combat: combat.float_text(center() + Vector3(0, 1.6, 0), "WELD IT!" if order_kind == "weld" else "RALLY!", Color(1, 0.8, 0.25), 64)
			Snd.at("crew_whistle", center(), 0, 0.05, 0.1)
			FX.ring(center() + Vector3(0, 0.6, 0), Color(1, 0.8, 0.3), 1.2)
			Game.combat_event.emit("chief_order", global_position)

func _start_rev() -> void:
	var to := player.global_position - global_position; to.y = 0
	charge_dir = to.normalized() if to.length() > 0.1 else Vector3.FORWARD
	brain = "rev"; brain_t = REV_T; dust_t = 0.0
	var len := clampf(to.length() + 4.0, 6.0, 14.0)
	var c := global_position + charge_dir * len * 0.5
	lane.global_transform = Transform3D(preload("res://scripts/level/scaled453/scaled453.gd").local(Basis.looking_at(charge_dir, Vector3.UP), Vector3(1, 1, len)), Vector3(c.x, global_position.y + 0.05, c.z))   # scaled453: lane along the charge, not across it
	lane.visible = true; lane_mat.albedo_color.a = 0.15
	preload("res://scripts/level/lane517/lane517.gd").paint(lane, 0.15, 0.0)     # lane517
	if x495: x495.lane_set()
	Snd.at("crane_warn", center(), -4, 0.1, 0.1)

func _daze() -> void:
	if kit: kit.lower()
	brain = "dazed"; brain_t = 1.6; has_goal = false
	velocity = -charge_dir * 3.0 + Vector3(0, 3.0, 0)
	pop = 1.0; stun = 0.6
	FX.shake(0.7); FX.sparks(center() + Vector3(0, 0.6, 0), Color(1, 0.9, 0.5), 18, 6.0)
	Snd.at("melee_hit", center(), 0, 0.1, 0.1)
	if combat: combat.float_text(center() + Vector3(0, 1.5, 0), "DAZED!", Color(1, 0.95, 0.5), 60)
	Game.combat_event.emit("chief_dazed", global_position)

## a pylon hazard got it (kit.on_hazard): seeing stars on the spot, taking double damage
func hazard_daze(secs: float, word: String) -> void:
	lane.visible = false; fan = false
	brain = "dazed"; brain_t = secs; has_goal = false
	pop = 1.0; stun = maxf(stun, 0.5)
	FX.sparks(center() + Vector3(0, 0.6, 0), Color(0.7, 0.95, 1.0) if word == "FRIED!" else Color(1, 0.9, 0.5), 18, 6.0)
	if combat: combat.float_text(center() + Vector3(0, 1.5, 0), word, Color(1, 0.95, 0.5), 60)
	Game.combat_event.emit("chief_fried" if word == "FRIED!" else "chief_flattened", global_position)

## a short stagger (a Vent Lance through its panel)
func stagger(secs: float) -> void:
	if brain in ["dazed", "dying"]: return
	lane.visible = false; fan = false
	brain = "dazed"; brain_t = secs; has_goal = false; pop = 0.8

func _give_order() -> void:
	if order_kind == "weld":
		for b in squad:
			if b.kind() == "welder" and b.get("state") == "hover": b.set("st_t", 0.0)
		return
	# rally: the rollers glow and hurry; a fresh one is whistled in if the squad is short
	var rollers := squad.filter(func(b): return b.kind() == "roller")
	for b in rollers:
		b.set("pace", minf(float(b.get("pace")) * 1.45, 1.8))
		b.set("pop", 0.8)
		FX.sparks(b.center() + Vector3(0, 0.6, 0), Color(1, 0.7, 0.2), 8, 3.0)
	if rollers.size() < 2 and rally_calls < 3: rally_calls += 1; _call_in("roller", 1)
	Game.combat_event.emit("chief_rally", global_position)

func _spawn_squad() -> void:
	squad_spawned = true
	if x495: x495.land()
	if not announced:
		announced = true
		Game.boss_started.emit(NAME)
		Game.combat_event.emit("chief_seen", global_position)
	_call_in("roller", 2)
	_call_in("welder", 1)

func _reinforce() -> void:
	reinforced = true
	if combat: combat.float_text(center() + Vector3(0, 1.6, 0), "EVERYBODY IN!", Color(1, 0.8, 0.25), 64)
	Snd.at("crew_whistle", center(), 2, 0.05, 0.1)
	_call_in("roller", 2)

func _call_in(kind_: String, n: int) -> void:
	if Game.main == null: return
	for i in n:
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a), 0, sin(a)) * 3.5
		if zone.size.x > 0.0:
			p.x = clampf(p.x, zone.position.x + 1.5, zone.end.x - 1.5); p.z = clampf(p.z, zone.position.y + 1.5, zone.end.y - 1.5)
		p = _open_drop(Vector3(p.x, global_position.y, p.z), global_position.y, 6.0 if kind_ == "roller" else 12.0)
		var b: Node3D = Game.main.spawn_bot(kind_, Vector3(p.x, global_position.y, p.z), zone)
		if b: squad.append(b)

func die(self_destruct := false) -> void:
	if dead: return
	lane.visible = false
	if kit: kit.lower()
	super.die(self_destruct)
	if Engine.has_meta("et_log"): print("[chief] down after %.1f s%s" % [t, (" kit %s" % kit.stats) if kit else ""])
	Game.boss_defeated.emit(NAME)
	Game.combat_event.emit("chief_down", global_position)
	# the squad panics and scatters: a hop and a "!", a run for it, then they pop
	var c := center()
	for b in squad:
		if not is_instance_valid(b) or b.dead: continue
		var away: Vector3 = b.global_position - c; away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		b.velocity += away * 6.0 + Vector3(0, 4.0, 0)
		b.set("stun", 1.5)
		if combat: combat.float_text(b.center() + Vector3(0, 0.9, 0), "!", Color(1, 0.9, 0.35), 56)
		var tm := get_tree().create_timer(randf_range(0.6, 1.4), not preload("res://scripts/level/f939/f939.gd").ON)
		tm.timeout.connect(b.die.bind(true))     # they ran for it: no sprockets (bound to the bot, dropped if it is gone)
	FX.slow(0.35, 0.5)

func _death_fx(self_destruct: bool) -> void:
	_burst()
	FX.ring(global_position + Vector3(0, 0.1, 0), Color(1, 0.75, 0.3), 1.8)
	queue_free()
