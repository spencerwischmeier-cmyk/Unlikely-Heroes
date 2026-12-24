extends Node3D
## Crane Bot finale kit (2026-11-29): the boss fight rebuilt around what Vesk picked up on the way: the yard's
## own machinery to turn on the crane, a use for every weapon trick and for Dodger Ping, and Patch Drones late
## on. cranebot.gd makes one in spawn() and calls tick(), on_damage(), phase2(), cab_struck(), can_shutter() /
## shutter_down() and cleanup(). Every piece is a bonus: the plain fight (shoot the cab) still wins.
##   YARD MAGNETS   two tall electromagnets on posts at the arena's east and west sides, a blue ring painted on
##                  the floor under each. Hit a post's control box (bolt, wrench, blast): it charges, then grabs
##                  any crane steel under its ring: the slam magnet in phase 1 (stand in the ring, bait the slam)
##                  or the jib in phase 2 (catch the sweep). SNAGGED: stuck for 3 s, taking extra damage.
##   COUNTERWEIGHT  the yard's overhead crane carries a scrap counterweight over the arena on a slow figure-of-
##                  eight that crosses the middle; a striped ring follows it on the floor and lights up while it
##                  is over the Crane Bot. Shoot the red latch: it drops. On the crane: CRUSHED (big damage and a
##                  stun); bots under it are flattened, Vesk under it gets a bump. A new one is hung up later.
##   PETAL PUNCH    phase 1: after a slam the magnet sits on the floor for a moment; a point-blank Scatter Bloom
##                  blast (or a wrench swing) on it shorts it out: SHORTED, sparks run up the cable, a stun.
##   BLAST SHUTTERS phase 2: the crane bolts an armour plate over its cab for a while; bolts glance off (a quarter
##                  damage). A Vent Lance pierces it in one shot (PIERCED: bonus damage and a stagger); heavy hits,
##                  a Dodger Ping or the cab strike crack it too; otherwise it opens again by itself.
##   RIVET BUZZERS  phase 2: small drones lift off the cab roof and circle above it, taking turns to flick a rivet
##                  at Vesk (they ask combat for aim turns like any bot). Two bolts or one locked Hive drone pops
##                  one; an Airburst among them knocks them all out at once and the feedback rattles the crane.
##   DODGER PING    scans the crane: its rivet port glows lime for 6 s and hits there do double damage (WEAK
##                  POINT); the ping also pops the shutters and stuns the buzzers.
##   PATCH DRONES   phase 2, low on health: the crane calls in Patch Drones (one on Relaxed, two otherwise) that
##                  tape themselves to the cab and mend it (the health bar creeps back up) until they are swatted.
##                  (Only in specs with the "patch" part: level 1's skyharbor() leaves it out. foes41: where the level's
##                  enemy roster leaves the Patch Drone out, the call brings its stand-in instead, Tin Hornets, as
##                  BACKUP with no repair, e.g. under --no-boss33-focus on level 1.)
## Stuns from the kit leave a short immunity after each one, so they can't chain-lock the crane.
## Flags: `--no-boss-mechanics` (none of this: the fight as before), finer: `--no-boss-magnets`,
## `--no-boss-counterweight`, `--no-boss-short`, `--no-boss-shutters`, `--no-boss-buzzers`, `--no-boss-ping`,
## `--no-boss-patch`; `--boss-kit-log` prints placements and every trigger.
## Meshes and materials are shared (hazards/look.gd caches them); nothing is built per frame or per shot.

const Look := preload("res://scripts/level/hazards/look.gd")
const Device := preload("res://scripts/device.gd")
const Roster := preload("res://scripts/level/enemy_roster.gd")   # foes41
const PING_COL := Color(0.62, 1.0, 0.35)
const MAG_COL := Color(0.45, 0.75, 1.0)
const TEAL := Color(0.45, 1.0, 0.88)
const BLOOM := Color(1.0, 0.5, 0.75)

const MAG_R := 3.3             # yard magnet ring radius
const MAG_OFF := Vector2(10.5, 2.0)   # magnet head offset from the arena centre (x mirrored)
const CW_R := 2.4              # counterweight drop ring
const CW_HIT := 3.4            # crane centre within this of the drop point: crushed
const WEAK_T := 6.0
const SHUT_T := [7.0, 9.0, 10.0]
const BUZZ_N := [2, 3, 3]
const BUZZ_HP := 1.6
const STUN_IMMUNE := 3.0

static var _args := OS.get_cmdline_user_args()
static func off() -> bool:
	return _args.has("--no-boss-mechanics")
static func part_on(p: String) -> bool:
	return not off() and not _args.has("--no-boss-" + p)
## part_on() and the level's spec (crane_spec.gd, boss33) both want it
const O696 := preload("res://scripts/level/o696/o696.gd")   # o696
var _pn: Node = null
func kit_has(p: String) -> bool:
	return part_on(p) and (boss == null or boss.get("spec") == null or boss.spec.has_part(p))

var boss: Node3D               # cranebot.gd
var combat: Node
var player: Node3D
var area := Rect2()
var floor_y := 0.0
var c := Vector3.ZERO
var log_on := _args.has("--boss-kit-log")
var t := 0.0
var diff_i := 1
var hints := {}                # hint id -> times shown

var magnets: Array = []        # MagnetPost
var cw: Node3D                 # Counterweight
var bridge: Node3D
var trolley: Node3D
var hook: Node3D
var drive_k := 0.0             # blend from the yard's own crane motion into the fight pattern
var drive_t := 0.0
var buzzers: Array = []
var buzz_wave_t := -1.0
var buzz_fire_t := 2.5
var weak_t := 0.0
var weak_plate: MeshInstance3D
var shut_t := 0.0
var shut_cd := 6.0
var shut_armor := 0.0
var shutter: Node3D
var lance_t := 0.0
var glance_ms := 0
var weak_ms := 0
var proxy: Node3D
var short_used_hold := false
var patch_calls := 0
var drones: Array = []
var ping_uses := -1
var stats := {}                # trigger counts (the enemy test prints them)
var told := false
var pops: Array = []           # [physics frame, where] of buzzers popped lately (an airburst's own blast gets there first)
var ping_told := false

func setup(b: Node3D) -> void:
	boss = b; combat = b.combat; player = b.player; area = b.area; floor_y = b.floor_y
	diff_i = clampi(Game.difficulty, 0, 2)
	c = Vector3(area.get_center().x, floor_y, area.get_center().y)
	name = "CraneFinale"
	Game.combat_event.connect(_on_event)
	if kit_has("magnets"):
		for s in [-1.0, 1.0]:
			var head := Vector3(c.x + MAG_OFF.x * s, floor_y, c.z + MAG_OFF.y)
			var at := _fit_post(head, s)
			if at == Vector3.INF:
				_log("magnet %s skipped (no room)" % ("east" if s > 0 else "west")); continue
			var m := MagnetPost.new(); m.kit = self; m.side = s
			add_child(m); m.global_position = at
			magnets.append(m)
			_log("magnet %s at %s" % ["east" if s > 0 else "west", at.snapped(Vector3(0.1, 0.1, 0.1))])
	if kit_has("counterweight") and Game.level:
		bridge = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "ArenaBridge") if preload("res://scripts/level/o731/o731.gd").ON else Game.level.find_child("ArenaBridge", true, false)
		if bridge: trolley = bridge.get_node_or_null("Trolley")
		if trolley:
			for ch in trolley.get_children():
				if ch is Node3D and (ch as Node3D).position.y < -4.0: hook = ch
		if hook:
			bridge.set_meta("finale", true)     # yard_life.gd stops driving the overhead crane while we do
			cw = Counterweight.new(); cw.kit = self
			add_child(cw)
			_log("counterweight on the overhead crane")
		else: _log("counterweight skipped (no overhead crane)")
	if kit_has("short"):
		proxy = MagnetProxy.new(); proxy.kit = self; add_child(proxy)
	if kit_has("ping"):
		var pn := _ping_node()
		ping_uses = int(pn.uses) if pn else 0
		_build_weak_plate()
	if kit_has("shutters"): _build_shutter()

func _log(s: String) -> void:
	if log_on or Engine.has_meta("et_log"): print("[boss-kit] ", s)

func _count(k: String) -> void:
	stats[k] = int(stats.get(k, 0)) + 1
	_log("%s (#%d) boss hp %.0f" % [k, stats[k], boss.hp])

func _hint(id: String, at: Vector3, text: String, col: Color, times := 2) -> void:
	if int(hints.get(id, 0)) >= times or combat == null: return
	hints[id] = int(hints.get(id, 0)) + 1
	combat.float_text(at, text, col, 36)

func _fighting() -> bool:
	return is_instance_valid(boss) and not boss.dead and boss.state not in ["off", "intro", "rip", "dying"]

## a magnet post: room for the post and its control box at the arena height, nudged along z if not
func _fit_post(head: Vector3, s: float) -> Vector3:
	var space := Game.main.get_world_3d().direct_space_state
	for dz in [0.0, 1.5, -1.5, 3.0, -3.0, 4.5]:
		var h := head + Vector3(0, 0, dz)
		var post := h + Vector3(3.2 * s, 0, 0)
		var ok := true
		for p in [h, post, post - Vector3(0.6 * s, 0, 0)]:
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4, 0), p + Vector3(0, -1, 0)); q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if hit.is_empty() or absf(hit.position.y - floor_y) > 0.3: ok = false
		if not ok: continue
		var sh := BoxShape3D.new(); sh.size = Vector3(1.6, 2.2, 1.4)
		var qp := PhysicsShapeQueryParameters3D.new(); qp.shape = sh; qp.collision_mask = 1
		qp.transform = Transform3D(Basis(), post + Vector3(-0.3 * s, 1.4, 0))
		if not space.intersect_shape(qp, 1).is_empty(): continue
		return h
	return Vector3.INF

## the crane drives round the posts instead of through them (phase 1)
func keep_clear(p: Vector3) -> Vector3:
	for m in magnets:
		var post: Vector3 = (m as Node3D).global_position + Vector3(3.2 * m.side, 0, 0)
		var d := Vector2(p.x - post.x, p.z - post.z)
		if d.length() < 3.4:
			var n := d.normalized() if d.length() > 0.05 else Vector2(-m.side, 0)
			var q := Vector2(post.x, post.z) + n * 3.4
			p.x = q.x; p.z = q.y
	return p

func _ping_node() -> Node:
	if O696.ON and is_instance_valid(_pn) and _pn.is_inside_tree(): return _pn      # o696: looked up once
	_pn = Game.main.get_node_or_null("DodgerPing") if Game.main else null
	return _pn

# ------------------------------------------------------------------ per frame (from cranebot._physics_process)
func tick(dt: float) -> void:
	t += dt
	# (boss33 focus: on level 1 the yard toast waits for the first magnet slam to land, so the crane's own
	# pattern is read first; 14 s at the latest)
	var late: bool = boss.get("spec") != null and boss.spec.kit_hint_late
	if not told and t > 1.5 and (not late or t > 14.0 or boss.state == "hold"):
		told = true
		if (not magnets.is_empty() or cw) and Game.hud and Game.hud.has_method("toast"):
			var yt: String = preload("res://scripts/level/text495/text495.gd").v("Its magnet over a blue ring? Hit the magnet box. Striped ring over the crane? Shoot the latch.", "Crane steel in a blue ring: hit the magnet box. Striped ring over the crane: shoot the latch.")
			if not preload("res://scripts/level/teach415/teach415.gd").yard_card("TURN THE YARD ON IT", yt, MAG_COL, 6.0):   # teach415: a fight card, not held for the whole fight
				Game.hud.toast("TURN THE YARD ON IT", yt, MAG_COL, 6.0)
	lance_t = maxf(0.0, lance_t - dt)
	for m in magnets: m.tick(dt)
	_drive_crane(dt)
	if cw: cw.tick(dt)
	if proxy: proxy.tick(dt)
	_tick_ping(dt)
	_tick_shutter(dt)
	if not O696.ON or boss.phase == 2 or not buzzers.is_empty(): _tick_buzzers(dt)      # o696: both are phase 2 parts
	if not O696.ON or boss.phase == 2 or not drones.is_empty(): _tick_patch(dt)

## the overhead crane: a figure of eight over the arena that crosses the middle every ~12 s
func _drive_crane(dt: float) -> void:
	if bridge == null or not is_instance_valid(bridge) or Game.input_locked: return
	drive_t += dt
	drive_k = minf(1.0, drive_k + dt * 0.4)
	var a := drive_t * TAU / 24.0
	var w := c + Vector3(12.0 * sin(a), 0, 8.0 * sin(2.0 * a))
	var par := bridge.get_parent() as Node3D
	var lz := par.to_local(w).z if par else w.z
	bridge.position.z = lerpf(bridge.position.z, lz, 1.0 - exp(-4.0 * drive_k * dt))
	trolley.position.x = lerpf(trolley.position.x, bridge.to_local(w).x, 1.0 - exp(-4.0 * drive_k * dt))

func _on_event(kind: String, at: Vector3) -> void:
	match kind:
		"lance_vent": lance_t = 0.5
		"airburst": _airburst(at)

# ------------------------------------------------------------------ damage on the crane
## Shutters and the weak point change what a hit on the crane does. Returns the damage to apply.
func on_damage(amount: float, point: Vector3) -> float:
	var a := amount
	if shut_t > 0.0:
		if lance_t > 0.0 and amount >= 2.0 and kit_has("shutters"):
			_break_shutter("PIERCED!", 6.0, 1.5)
			_count("shutters pierced by a vent lance")
			return amount
		if amount >= 3.0:
			shut_armor -= amount
			FX.sparks(point, Color(1, 0.85, 0.5), 14, 6.0)
			if shut_armor <= 0.0:
				_break_shutter("SHUTTERS CRACKED!", 0.0, 1.0); _count("shutters cracked by heavy hits")
				return amount
			_mark_number(point, amount * 0.5)
			return amount * 0.5
		var now := Time.get_ticks_msec()
		FX.hit_sparks(point, Vector3.UP, Color(0.9, 0.9, 1.0), 4)
		if now - glance_ms > 900:
			glance_ms = now
			combat.float_text(point + Vector3(0, 0.5, 0), "CLANG", Color(0.8, 0.85, 0.95), 30)
			Snd.at("boss_armor_clang", point, -8, 0.15, 0.1)
		boss.no_number_frame = Engine.get_physics_frames()
		return amount * 0.25
	if weak_t > 0.0 and point.distance_to(port_pos()) < 1.35:
		a = amount * 2.0
		FX.hit_sparks(point, Vector3.UP, PING_COL, 6)
		var now := Time.get_ticks_msec()
		if now - weak_ms > 700:
			weak_ms = now
			combat.float_text(point + Vector3(0, 0.6, 0), "WEAK POINT!", PING_COL, 34)
		_mark_number(point, a)
		stats["weak hits"] = int(stats.get("weak hits", 0)) + 1
	return a

func _mark_number(point: Vector3, a: float) -> void:
	boss.no_number_frame = Engine.get_physics_frames()
	combat.damage_number(point, a, false)

func port_pos() -> Vector3:
	return boss.turn.to_global(Vector3(0, 1.28, 1.44))

# ------------------------------------------------------------------ Dodger Ping: the weak point
func _build_weak_plate() -> void:
	weak_plate = MeshInstance3D.new(); weak_plate.mesh = Look.box(Vector3(1.15, 0.34, 0.08)) if not preload("res://scripts/level/lip520/lip520.gd").ON else preload("res://scripts/level/debris505/debris505.gd").box(Vector3(1.15, 0.34, 0.08))
	weak_plate.material_override = Look.mat("glow:#9eff59:6")
	weak_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weak_plate.position = Vector3(0, 1.28, 1.47); weak_plate.visible = false
	boss.turn.add_child(weak_plate)

func _tick_ping(dt: float) -> void:
	if weak_plate == null: return
	weak_t = maxf(0.0, weak_t - dt)
	weak_plate.visible = weak_t > 0.0 and (weak_t > 1.5 or preload("res://scripts/level/a11y495/a11y495.gd").blink(fmod(weak_t, 0.3) < 0.18))
	if weak_plate.visible: weak_plate.scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 12.0))
	var pn := _ping_node()
	if pn == null: return
	if not ping_told and t > 9.0 and pn.is_unlocked() and pn.charge >= pn.MAX and _fighting() and Game.hud and Game.hud.has_method("toast_small"):
		ping_told = true
		Game.hud.toast_small(preload("res://scripts/level/pad498/pad498.gd").words("%s: PING IT! DODGER FINDS THE WEAK POINT" % pn.key_word(), [pn.key_word]), PING_COL)
	var u := int(pn.uses)
	if ping_uses < 0: ping_uses = u
	if u == ping_uses: return
	ping_uses = u
	if not _fighting() or player.global_position.distance_to(boss.global_position) > 28.0: return
	_count("dodger ping scanned the crane")
	weak_t = WEAK_T
	var pp := port_pos()
	FX.ring(pp, PING_COL, 0.7); FX.sparks(pp, PING_COL, 14, 4.0)
	combat.float_text(pp + Vector3(0, 1.3, 0), "WEAK POINT EXPOSED!", PING_COL, 44)
	Snd.at("hz_short_zap", pp, -4, 0.1, 0.1)
	if shut_t > 0.0: _break_shutter("PINGED LOOSE!", 0.0, 1.0); _count("shutters popped by the ping")
	for bz in buzzers:
		if is_instance_valid(bz) and not bz.dead and bz.global_position.distance_to(player.global_position) < 26.0: bz.stun_for(1.8)

# ------------------------------------------------------------------ blast shutters (Vent Lance)
func _build_shutter() -> void:
	shutter = Node3D.new(); shutter.position = Vector3(0, 3.4, 1.56); shutter.visible = false
	boss.turn.add_child(shutter)
	Look.piece(shutter, Look.box(Vector3(2.3, 1.5, 0.16)), Look.mat("metal:#5b6068"))
	for y in [-0.55, 0.55]: Look.piece(shutter, Look.box(Vector3(2.34, 0.16, 0.2)), Look.mat("hazard"), Vector3(0, y, 0))
	for x in [-0.9, -0.3, 0.3, 0.9]:
		for y in [-0.3, 0.3]: Look.piece(shutter, Look.ball(0.06), Look.mat("metal:#2a2e34"), Vector3(x, y, 0.09), false)
	# an eye slit so it still reads as angry behind its plate
	Look.piece(shutter, Look.box(Vector3(1.2, 0.08, 0.04)), Look.mat("glow:#ff3a2a:6"), Vector3(0, 0.25, 0.09), false)

func can_shutter() -> bool:
	return shutter != null and shut_t <= 0.0 and shut_cd <= 0.0 and boss.phase == 2

func shutter_down() -> void:
	shut_t = SHUT_T[diff_i]; shut_armor = 7.0
	shutter.visible = true; shutter.scale = Vector3.ONE; shutter.rotation = Vector3.ZERO
	shutter.position = Vector3(0, 3.4, 1.56)
	var tw := shutter.create_tween()
	tw.tween_property(shutter, "position:y", 1.5, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		FX.sparks(boss.turn.to_global(Vector3(0, 0.8, 1.6)), Color(1, 0.8, 0.4), 16, 5.0); FX.shake(0.5)
		Snd.at("boss_armor_clang", boss.center(), 2, 0.05, 0.0))
	Snd.at("crane_warn", boss.center(), 0, 0.0)
	_count("shutters down")
	var how := "VENT LANCE IT!" if combat.owned_weapons().has("arc_lancer") else "HIT IT HARD!"
	_hint("shut", boss.center() + Vector3(0, 2.4, 0), "SHUTTERS! " + how, Color(0.75, 1.0, 1.0), 2)

func _tick_shutter(dt: float) -> void:
	if shutter == null: return
	if shut_t > 0.0:
		shut_t -= dt
		if shut_t <= 0.0: _open_shutter()
	elif shut_cd > 0.0: shut_cd -= dt

func _open_shutter() -> void:
	shut_t = 0.0; shut_cd = 14.0
	var tw := shutter.create_tween()
	tw.tween_property(shutter, "position:y", 3.4, 0.4).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): shutter.visible = false)
	Snd.at("hook_latch", boss.center(), -4, 0.1, 0.1)

func _break_shutter(text: String, bonus: float, stun: float) -> void:
	shut_t = 0.0; shut_cd = 16.0
	var at: Vector3 = boss.turn.to_global(Vector3(0, 1.5, 1.7))
	FX.explosion(at, 0.6); FX.sparks(at, Color(0.75, 1.0, 1.0), 24, 8.0); FX.shake(0.9); FX.stop(0.06)
	Snd.at("hz_cover_break", at, 2, 0.05, 0.0); Snd.at("boss_armor_clang", at, 2, 0.05, 0.0)
	combat.float_text(at + Vector3(0, 1.0, 0), text, Color(0.75, 1.0, 1.0), 50)
	var tw := shutter.create_tween().set_parallel()
	tw.tween_property(shutter, "position", shutter.position + Vector3(0, -1.2, 2.2), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(shutter, "rotation:x", 1.4, 0.45)
	tw.tween_property(shutter, "scale", Vector3.ONE * 0.05, 0.35).set_delay(0.5)
	tw.chain().tween_callback(func(): shutter.visible = false)
	if bonus > 0.0: hit(bonus, text, 0.0)
	if stun > 0.0: boss.kit_stun(stun, "", Color.WHITE)

## damage from the kit: a number and the crane's own reactions
func hit(amount: float, _why: String, stun: float, text := "", col := Color.WHITE) -> void:
	if not _fighting(): return
	boss._hurt(amount)
	combat.damage_number(boss.center() + Vector3(0, 1.2, 0), amount, boss.hp <= 0.0)
	Game.bot_hit.emit(boss, amount)
	if stun > 0.0 and boss.hp > 0.0: boss.kit_stun(stun, text, col)

# ------------------------------------------------------------------ rivet buzzers (Airburst, Hive Lock)
func phase2() -> void:
	if kit_has("buzzers"): buzz_wave_t = 3.5
	if proxy: proxy.dead = true

func _tick_buzzers(dt: float) -> void:
	buzzers = buzzers.filter(func(b): return is_instance_valid(b) and not b.dead)
	if not kit_has("buzzers") or boss.phase != 2 or not _fighting(): return
	if buzzers.is_empty() and buzz_wave_t > 0.0:
		buzz_wave_t -= dt
		if buzz_wave_t <= 0.0: _launch_buzzers()
	if buzzers.is_empty(): return
	buzz_fire_t -= dt
	if buzz_fire_t <= 0.0 and boss.state != "stunned":
		var ready := buzzers.filter(func(b): return b.can_fire())
		if not ready.is_empty():
			var b: Node3D = ready[int(t * 7.0) % ready.size()]
			if combat.claim_aim(b, 0.7):
				b.tell()
				buzz_fire_t = randf_range(2.6, 3.6) * float(combat.diff().gap)
			else: buzz_fire_t = 0.4

func _launch_buzzers() -> void:
	var n: int = BUZZ_N[diff_i]
	for i in n:
		var b := Buzzer.new(); b.kit = self; b.slot = float(i) / n * TAU
		add_child(b); b.global_position = boss.center() + Vector3(0, 1.2, 0)
		buzzers.append(b)
	Snd.at("seeker_whir", boss.center(), 0, 0.05, 0.0); Snd.at("crane_warn", boss.center(), -2, 0.1)
	_count("rivet buzzers launched")
	var how := "AIRBURST THEM!" if combat.owned_weapons().has("thump_lobber") else "SHOOT THEM DOWN!"
	_hint("buzz", boss.center() + Vector3(0, 3.5, 0), "RIVET BUZZERS! " + how, Color(1, 0.85, 0.4), 1)

func buzzer_down(_b: Node3D) -> void:
	pops.append([Engine.get_physics_frames(), _b.global_position])
	if pops.size() > 6: pops.pop_front()
	if buzzers.filter(func(x): return is_instance_valid(x) and not x.dead and x != _b).is_empty():
		buzz_wave_t = 20.0
		_count("buzzer wave cleared")

func _airburst(at: Vector3) -> void:
	var n := 0
	for pp in pops:
		if int(pp[0]) == Engine.get_physics_frames() and (pp[1] as Vector3).distance_to(at) < 5.2: n += 1
	for b in buzzers:
		if is_instance_valid(b) and not b.dead and b.global_position.distance_to(at) < 5.2:
			b.pop(); n += 1
	if n == 0: return
	_count("airburst popped %d buzzers" % n)
	if n >= 2:
		combat.float_text(at + Vector3(0, 1.2, 0), "AIRBURST x%d!" % n, Color(0.6, 1.0, 0.6), 48)
		if _fighting(): hit(3.0, "feedback", 1.2, "RATTLED!", Color(0.6, 1.0, 0.6))

# ------------------------------------------------------------------ Patch Drones (late phase 2)
func _tick_patch(_dt: float) -> void:
	drones = drones.filter(func(d): return is_instance_valid(d) and not d.dead)
	if not kit_has("patch") or boss.phase != 2 or not _fighting() or Game.main == null: return
	var f: float = boss.hp / boss.BOSS_HP
	if (patch_calls == 0 and f < 0.35) or (patch_calls == 1 and f < 0.15 and drones.is_empty()):
		patch_calls += 1
		_call_patches()

func _call_patches() -> void:
	var n := 1 if diff_i == 0 or patch_calls > 1 else 2
	# foes41: a level whose roster leaves the Patch Drone out (level 1) gets its stand-in instead (a Tin Hornet), with
	# no repair: the call becomes a call for backup
	var sub := Roster.pick("patch", "")
	if sub != "patch":
		_call_backup(sub, n); return
	boss.heal_left = [8.0, 12.0, 16.0][diff_i] * (1.0 if patch_calls == 1 else 0.6)
	var away := boss.global_position - player.global_position; away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	for i in n:
		var side := away.cross(Vector3.UP) * (i * 2 - (n - 1)) * 5.0
		var p := boss.global_position + away * 9.0 + side
		p.x = clampf(p.x, area.position.x + 2, area.end.x - 2); p.z = clampf(p.z, area.position.y + 2, area.end.y - 2)
		var d := BossPatch.new(); d.boss = boss; d.combat = combat; d.player = player; d.zone = area
		Game.main.add_child(d)
		d.global_position = Vector3(p.x, floor_y + 9.0, p.z)
		FX.ring(Vector3(p.x, floor_y + 0.05, p.z), TEAL)
		drones.append(d)
	Snd.at("crane_alarm_whoop", boss.center(), 0, 0.05, 0.0)
	combat.float_text(boss.center() + Vector3(0, 3.2, 0), "IT'S CALLING FOR REPAIRS!", TEAL, 44)
	_count("patch drones called (%d)" % n)

## foes41: the stand-in for the Patch Drone call (the level's roster pick), dropped where the drones would come
func _call_backup(kind: String, n: int) -> void:
	if kind == "": return
	var away := boss.global_position - player.global_position; away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	for i in n:
		var side := away.cross(Vector3.UP) * (i * 2 - (n - 1)) * 5.0
		var p := boss.global_position + away * 9.0 + side
		p.x = clampf(p.x, area.position.x + 2, area.end.x - 2); p.z = clampf(p.z, area.position.y + 2, area.end.y - 2)
		var b: Node3D = Game.main.spawn_bot(kind, Vector3(p.x, floor_y, p.z), area)
		if b: drones.append(b)
	Snd.at("crane_alarm_whoop", boss.center(), 0, 0.05, 0.0)
	combat.float_text(boss.center() + Vector3(0, 3.2, 0), "IT'S CALLING FOR BACKUP!", Color(1, 0.7, 0.3), 44)
	_count("backup called instead of patch drones (%d %s)" % [n, kind])

# ------------------------------------------------------------------ the magnet short (Petal Punch)
func _short() -> void:
	if not _fighting() or boss.phase != 1 or short_used_hold: return
	short_used_hold = true
	var m: Vector3 = boss.magnet.global_position
	FX.explosion(m + Vector3(0, 0.4, 0), 0.5); FX.sparks(m, BLOOM, 26, 7.0)
	Snd.at("hz_short_zap", m, 2, 0.05, 0.0)
	# sparks race up the cable to the cab
	var top: Vector3 = boss.tip.global_position
	for i in 6:
		var u := (i + 1) / 6.0
		get_tree().create_timer(u * 0.35, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if is_instance_valid(self): FX.sparks(m.lerp(top, u), Color(1, 0.8, 1.0), 8, 4.0))
	_count("petal punch shorted the magnet")
	get_tree().create_timer(0.36, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if is_instance_valid(self): hit(6.0, "short", 2.2, "SHORTED!", BLOOM))

# ------------------------------------------------------------------ end
func cab_struck() -> void:
	if shut_t > 0.0: _break_shutter("SMASHED!", 0.0, 0.0)

func cleanup() -> void:
	if bridge and is_instance_valid(bridge): bridge.remove_meta("finale")
	for d in drones: if is_instance_valid(d) and not d.dead: d.die(true)
	drones.clear()
	for b in buzzers: if is_instance_valid(b) and not b.dead: b.pop(true)
	buzzers.clear()
	if weak_plate and is_instance_valid(weak_plate): weak_plate.queue_free()
	if shutter and is_instance_valid(shutter): shutter.queue_free()
	if stats.size() > 0: _log("summary " + str(stats))

## a target that ignores aim helpers' damage numbers (kit pieces): in "targets" + "crate", like the hazards
class Piece extends Node3D:
	var kit: Node
	var dead := false
	func center() -> Vector3: return global_position
	func damage(_a: float, _p: Vector3, _d: Vector3) -> bool: return false
	func _target(on: bool) -> void:
		dead = not on
		set_meta("no_ping", true)   # Dodger Ping must not pin kit pieces as sprocket crates
		if on: add_to_group("targets"); add_to_group("crate")
		else: remove_from_group("targets"); remove_from_group("crate")
	func hit_body(size: Vector3, at: Vector3, solid: bool, host: Node3D = null) -> StaticBody3D:
		var sb := StaticBody3D.new(); sb.collision_layer = (1 | 4) if solid else 4; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
		sb.add_child(cs); sb.position = at; sb.set_meta("owner", self)
		(host if host else self).add_child(sb)
		return sb

## ------------------------------------------------------------------ yard magnet post
class MagnetPost extends Piece:
	var side := 1.0
	var state := "ready"          # ready, charge, grab, snag, cool
	var st := 0.0
	var head: Node3D
	var face: MeshInstance3D
	var lamp: MeshInstance3D
	var ring: MeshInstance3D
	var beam: MeshInstance3D
	var post := Vector3.ZERO      # local
	var spark_t := 0.0

	func _ready() -> void:
		post = Vector3(3.2 * side, 0, 0)
		# the control box at the foot, facing the middle
		var cb := post - Vector3(0.65 * side, 0, 0)
		const M515 := preload("res://scripts/level/mag515/mag515.gd")
		if M515.ON: M515.build(self, post, cb, side)     # mag515: built like machines
		else:
			var paint: Material = Look.mat("paint:#e2b12c")
			Look.piece(self, Look.box(Vector3(0.5, 8.2, 0.5)), paint, post + Vector3(0, 4.1, 0))
			for k in 3: Look.piece(self, Look.box(Vector3(0.52, 0.3, 0.52)), Look.mat("hazard"), post + Vector3(0, 1.2 + k * 2.2, 0), false)
			var arm := Look.piece(self, Look.box(Vector3(3.9, 0.36, 0.36)), paint, Vector3(1.55 * side, 8.0, 0))
			arm.rotation.y = 0.0
			Look.piece(self, Look.box(Vector3(0.9, 0.25, 0.9)), Look.mat("metal:#3a3f48"), post + Vector3(0, 0.12, 0))
			# brace so the arm reads as load-bearing
			var brace := Look.piece(self, Look.box(Vector3(0.18, 2.4, 0.18)), paint, post + Vector3(-0.8 * side, 7.1, 0))
			brace.rotation.z = 0.62 * side
			# control box at the foot, facing the middle
			Look.piece(self, Look.box(Vector3(0.6, 1.15, 0.85)), Look.mat("metal:#3a3f48"), cb + Vector3(0, 0.58, 0))
			var plate := Look.piece(self, Look.box(Vector3(0.05, 0.32, 0.55)), Look.mat("glow:#3fa8ff:3"), cb + Vector3(-0.31 * side, 0.75, 0), false)
			plate.rotation.y = 0.0
			lamp = Look.piece(self, Look.ball(0.13), Look.mat("glow:#4cff6a:5"), cb + Vector3(0, 1.28, 0), false)
			# the magnet head on a short cable over the ring
			Look.piece(self, Look.cyl(0.04, 0.04, 1.3, 6), Look.mat("metal:#20242a"), Vector3(0, 7.2, 0), false)
			head = Node3D.new(); head.position = Vector3(0, 6.4, 0); add_child(head)
			Look.piece(head, Look.cyl(1.15, 1.2, 0.42, 20), Look.mat("paint:#c8463c"))
			face = Look.piece(head, Look.cyl(0.95, 0.95, 0.05, 20), Look.mat("glow:#3a6fb0:1.2"), Vector3(0, -0.23, 0), false)
			Look.piece(head, Look.box(Vector3(0.34, 0.34, 0.34)), Look.mat("metal:#3a3f48"), Vector3(0, 0.36, 0))
		hit_body(Vector3(0.55, 8.2, 0.55), post + Vector3(0, 4.1, 0), true)
		hit_body(Vector3(0.7, 1.25, 0.95), cb + Vector3(0, 0.62, 0), true)
		hit_body(Vector3(2.2, 0.5, 2.2), Vector3.ZERO, false, head)
		# the reach painted on the floor
		ring = Look.piece(self, Look.torus(kit.MAG_R - 0.22, kit.MAG_R, 96 if M515.ON else 40), Look.mat("glow:#2e6fd0:1.2"), Vector3(0, 0.035, 0), false)
		ring.scale = Vector3(1, 0.05, 1)
		beam = Look.piece(self, Look.cyl(0.07, 0.07, 1.0, 6), Look.mat("glow:#8fd0ff:6"), Vector3.ZERO, false)
		beam.top_level = true; beam.visible = false
		_target(true)

	func center() -> Vector3:
		return global_position + post - Vector3(0.65 * side, 0, 0) + Vector3(0, 0.7, 0)

	func damage(_a: float, _p: Vector3, _d: Vector3) -> bool:
		if state != "ready": return false
		state = "charge"; st = 0.7
		_target(false)
		face.material_override = Look.mat(preload("res://scripts/level/g900/g900.gd").magnet("glow:#7fd8ff:7"))
		lamp.material_override = Look.mat("glow:#ffd23a:6")
		ring.material_override = Look.mat("glow:#7fd8ff:4")
		Snd.at(Snd.alt("hz_magnet_charge", "magnet_hum"), head.global_position, 2, 0.05, 0.2)
		kit._log("magnet %s switched on" % ("east" if side > 0 else "west"))
		return false

	## the crane steel under the ring: the slam magnet (phase 1) or the jib's dangling magnet (phase 2)
	func _steel_in() -> bool:
		var b: Node3D = kit.boss
		if not kit._fighting(): return false
		var g := global_position
		var m: Vector3 = b.magnet.global_position
		if Vector2(m.x - g.x, m.z - g.z).length() < kit.MAG_R + 0.5 and m.y < g.y + 6.0: return true
		if b.phase == 2:
			var tp: Vector3 = b.tip.global_position
			return Vector2(tp.x - g.x, tp.z - g.z).length() < kit.MAG_R + 0.5
		return false

	func tick(dt: float) -> void:
		st -= dt
		match state:
			"ready":
				var hot := _steel_in()
				var rm: Material = Look.mat("glow:#7fd8ff:5") if hot and preload("res://scripts/level/a11y495/a11y495.gd").blink(fmod(kit.t, 0.4) < 0.25) else Look.mat("glow:#2e6fd0:1.2")
				if not kit.O696.ON or ring.material_override != rm: ring.material_override = rm
				if hot: kit._hint("mag", center() + Vector3(0, 1.6, 0), "HIT THE MAGNET BOX!", kit.MAG_COL, 2)
			"charge":
				spark_t -= dt
				if spark_t <= 0.0:
					spark_t = 0.07
					FX.sparks(head.global_position + Vector3(randf_range(-1, 1), -0.3, randf_range(-1, 1)), Color(0.55, 0.8, 1.0), 3, 2.0)
				head.position.y = 6.4 + sin(kit.t * 50.0) * 0.03
				if st <= 0.0: state = "grab"; st = 1.6; Snd.at(Snd.alt("hz_magnet_yank", "hook_fire"), head.global_position, 0, 0.05, 0.1)
			"grab":
				if _steel_in():
					var b: Node3D = kit.boss
					state = "snag"; st = 3.0
					kit._count("yard magnet snagged the crane (%s)" % ("slam magnet" if b.phase == 1 else "jib"))
					FX.sparks(b.magnet.global_position, Color(0.6, 0.85, 1.0), 26, 7.0); FX.shake(1.0); FX.stop(0.06)
					Snd.at(Snd.alt("hz_magnet_clang", "boss_armor_clang"), b.magnet.global_position, 3, 0.05, 0.0)
					kit.hit(4.0, "snag", 3.0, "SNAGGED!", kit.MAG_COL)
				elif st <= 0.0:
					FX.sparks(head.global_position + Vector3(0, -0.4, 0), Color(0.5, 0.7, 1.0), 8, 2.0)
					Snd.at("rail_spark", head.global_position, -6, 0.1, 0.1)
					_cool(3.5)
			"snag":
				var b: Node3D = kit.boss
				var on: bool = is_instance_valid(b) and b.state == "stunned" and st > 0.0
				beam.visible = on
				if on:
					var a := head.global_position + Vector3(0, -0.3, 0)
					var z: Vector3 = b.magnet.global_position + Vector3(0, 0.4, 0)
					var d := z - a
					if d.length() > 0.2:
						beam.global_transform = Transform3D(preload("res://scripts/level/scaled453/scaled453.gd").line(d, Vector3(1.0 + 0.4 * sin(kit.t * 40.0), d.length(), 1.0)), a + d * 0.5)   # scaled453: the beam reaches the magnet
					if randf() < dt * 14.0: FX.sparks(a.lerp(z, randf()), Color(0.6, 0.85, 1.0), 3, 2.5)
				else: _cool(9.0)
			"cool":
				if st <= 0.0:
					state = "ready"; _target(true)
					lamp.material_override = Look.mat("glow:#4cff6a:5")
					Snd.at(Snd.alt("hz_magnet_ready", "mast_relay_click"), center(), -4, 0.05, 0.2)

	func _cool(s: float) -> void:
		state = "cool"; st = s; beam.visible = false; head.position.y = 6.4
		face.material_override = Look.mat("glow:#3a6fb0:1.2")
		lamp.material_override = Look.mat(preload("res://scripts/level/cvd272/cvd272.gd").lamp("cool"))   # cvd272: cooling lamp glows low
		ring.material_override = Look.mat("glow:#1a3a70:0.6")

## ------------------------------------------------------------------ the overhead crane's counterweight
class Counterweight extends Piece:
	var state := "hang"           # hang, fall, down, gone, hoist
	var st := 0.0
	var block: Node3D
	var latch: MeshInstance3D
	var cable: MeshInstance3D
	var ring: MeshInstance3D
	var calm: Material             # the ring's stripes while he is not under it
	var vy := 0.0
	var spin := Vector3.ZERO
	var over := false
	const DROP := 2.2              # cable length under the hook

	func _ready() -> void:
		top_level = true
		block = Node3D.new(); add_child(block)
		Look.piece(block, Look.box(Vector3(1.7, 1.5, 1.7)), Look.mat("metal:#3b3f46"), Vector3(0, -0.75, 0))
		for y in [-0.3, -1.2]: Look.piece(block, Look.box(Vector3(1.74, 0.18, 1.74)), Look.mat("hazard"), Vector3(0, y, 0))
		Look.piece(block, Look.box(Vector3(0.9, 0.3, 0.9)), Look.mat("paint:#e2b12c"), Vector3(0, 0.12, 0))
		latch = Look.piece(block, Look.box(Vector3(0.42, 0.28, 0.42)), Look.mat("glow:#ff3a2a:5"), Vector3(0, 0.42, 0), false)
		hit_body(Vector3(1.8, 2.0, 1.8), Vector3(0, -0.5, 0), false, block)
		cable = Look.piece(self, Look.cyl(0.05, 0.05, 1.0, 6), Look.mat("metal:#20242a"), Vector3.ZERO, false)
		cable.top_level = true
		ring = Look.piece(self, Look.torus(kit.CW_R - 0.25, kit.CW_R, 96 if preload("res://scripts/level/lip520/lip520.gd").ON else 40), Look.mat("hazard"), Vector3.ZERO, false)
		ring.top_level = true; ring.scale = Vector3(1, 0.06, 1)
		preload("res://scripts/systems/swim579.gd").at_birth(self)      # g1102: it sways, falls and is hoisted all fight long
		calm = ring.material_override
		_target(true)

	func center() -> Vector3:
		return block.global_position + Vector3(0, -0.3, 0)

	func damage(_a: float, _p: Vector3, _d: Vector3) -> bool:
		if state != "hang": return false
		state = "fall"; vy = 0.0; st = 0.0
		_target(false)
		Snd.at(Snd.alt("hz_cargo_latch", "hook_latch"), center(), 1, 0.05, 0.0)
		FX.sparks(block.global_position + Vector3(0, 0.6, 0), Color(1, 0.8, 0.4), 14, 4.0)
		kit._log("counterweight released over %s (crane %.1f m off)" % [_ground().snapped(Vector3(0.1, 0.1, 0.1)), _crane_d()])
		return false

	func _hook_bottom() -> Vector3:
		return kit.hook.global_position + Vector3(0, -0.8, 0)

	func _ground() -> Vector3:
		var p := block.global_position
		return Vector3(p.x, kit.floor_y, p.z)

	func _crane_d() -> float:
		var b: Node3D = kit.boss
		var g := _ground()
		return Vector2(b.global_position.x - g.x, b.global_position.z - g.z).length()

	func tick(dt: float) -> void:
		st -= dt
		var hb := _hook_bottom()
		match state:
			"hang", "hoist":
				var sway := Vector3(sin(kit.t * 1.3) * 0.15, 0, cos(kit.t * 1.1) * 0.15)
				block.global_position = hb + Vector3(0, -DROP, 0) + sway
				block.rotation = Vector3(sway.z * 0.3, kit.t * 0.2, -sway.x * 0.3)
				if state == "hoist":
					var k := clampf(1.0 - st / 1.0, 0.0, 1.0)
					block.scale = Vector3.ONE * maxf(0.05, k)
					if st <= 0.0: state = "hang"; block.scale = Vector3.ONE; _target(true)
				over = state == "hang" and kit._fighting() and _crane_d() < kit.CW_HIT - 0.3
				var rm: Material = Look.mat("glow:#ffb43a:5") if over and preload("res://scripts/level/a11y495/a11y495.gd").blink(fmod(kit.t, 0.3) < 0.2) else calm
				if not kit.O696.ON or ring.material_override != rm: ring.material_override = rm
				if over: kit._hint("cw", center() + Vector3(0, 1.2, 0), "SHOOT THE LATCH!", Color(1, 0.75, 0.35), 2)
			"fall":
				vy -= 34.0 * dt
				block.global_position.y += vy * dt
				block.rotation += spin * dt
				var b: Node3D = kit.boss
				var on_crane: bool = kit._fighting() and _crane_d() < kit.CW_HIT
				var stop_y: float = kit.floor_y + (4.0 if on_crane else 1.5)
				if block.global_position.y <= stop_y + 0.75: _land(on_crane, b)
			"down":
				if st <= 0.8: block.scale = Vector3.ONE * maxf(0.05, st / 0.8)
				if st <= 0.0: state = "gone"; st = 11.0; block.visible = false
			"gone":
				if st <= 0.0:
					state = "hoist"; st = 1.0; block.visible = true; block.scale = Vector3.ONE * 0.05; spin = Vector3.ZERO
					Snd.at(Snd.alt("hz_cargo_winch", "os_winch"), hb, -2, 0.1, 0.2)
		# the cable and the drop ring follow the hook
		var top := hb
		var bot := block.global_position + Vector3(0, 0.3, 0)
		cable.visible = state in ["hang", "hoist"]
		if cable.visible:
			cable.global_position = (top + bot) * 0.5
			cable.scale = Vector3(1, maxf(0.05, top.distance_to(bot)), 1)
		ring.visible = state in ["hang", "hoist", "fall"]
		if ring.visible: ring.global_position = _ground() + Vector3(0, 0.04, 0)

	func _land(on_crane: bool, b: Node3D) -> void:
		var g := _ground()
		if on_crane:
			kit._count("counterweight crushed the crane")
			FX.explosion(b.center() + Vector3(0, 1.2, 0), 1.0); FX.shake(1.6); FX.stop(0.1)
			Snd.at(Snd.alt("hz_cargo_crash", "yard_crate_land"), b.center(), 4, 0.05, 0.0); Snd.at("boss_armor_clang", b.center(), 3, 0.05, 0.0)
			kit.hit(16.0, "crush", 3.0, "CRUSHED!", Color(1, 0.75, 0.35))
			# it bounces off the cab and lands beside the tracks
			var out := g - b.global_position; out.y = 0
			out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
			var to := b.global_position + out * 3.6
			to.y = kit.floor_y + 0.75
			var tw := block.create_tween().set_parallel()
			tw.tween_property(block, "global_position", to, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(block, "rotation", block.rotation + Vector3(1.2, 0.4, 0.8), 0.5)
		else:
			block.global_position.y = kit.floor_y + 1.5
			FX.dust(g, 12, 1.5); FX.ring(g + Vector3(0, 0.1, 0), Color(1, 0.8, 0.45), 1.0); FX.shake(0.9)
			Snd.at(Snd.alt("hz_cargo_crash", "yard_crate_land"), g, 2, 0.08, 0.0)
		# bots and Vesk under it
		for bot in get_tree().get_nodes_in_group("bots"):
			if bot.dead or not bot.has_method("center"): continue
			var bc: Vector3 = bot.center()
			if Vector2(bc.x - g.x, bc.z - g.z).length() < kit.CW_R and bc.y < kit.floor_y + 4.0:
				bot.set_meta("env_ms", preload("res://scripts/level/f939/f939.gd").ms())     # an ENVIRONMENTAL kill (systems/hazards.gd)
				bot.damage(8.0, bc, Vector3.UP)
		var pp: Vector3 = kit.player.global_position
		if Vector2(pp.x - g.x, pp.z - g.z).length() < preload("res://scripts/level/hazard398/hazard398.gd").r(kit.CW_R, kit.CW_R - 0.4) and pp.y < kit.floor_y + 2.0:     # hazard398
			kit.combat.hurt_player(1, g + Vector3(0.01, 0, 0))
		state = "down"; st = 2.6

## ------------------------------------------------------------------ the grounded slam magnet (a short target)
class MagnetProxy extends Node3D:
	var kit: Node
	var dead := true
	var no_number_frame := -1
	func center() -> Vector3: return kit.boss.magnet.global_position + Vector3(0, 0.5, 0)
	func tick(_dt: float) -> void:
		var b: Node3D = kit.boss
		var on: bool = kit._fighting() and b.phase == 1 and b.state == "hold" and not kit.short_used_hold
		if b.state != "hold": kit.short_used_hold = false
		if on == not dead: return
		dead = not on
		if on:
			add_to_group("targets")
			var pp: Vector3 = kit.player.global_position
			if kit.combat.current == "scatter_bloom" and pp.distance_to(center()) < 8.0:
				kit._hint("short", center() + Vector3(0, 1.4, 0), "PETAL PUNCH THE MAGNET!", kit.BLOOM, 3)
		else: remove_from_group("targets")
	## a point-blank blast (Petal Punch) or a wrench swing while Vesk is right there shorts it
	func damage(a: float, _p: Vector3, _d: Vector3) -> bool:
		no_number_frame = Engine.get_physics_frames()
		if dead: return false
		if a >= 1.4 and kit.player.global_position.distance_to(center()) < 4.6: kit._short()
		return false

## ------------------------------------------------------------------ rivet buzzer
class Buzzer extends Node3D:
	var kit: Node
	var dead := false
	var hp := 1.6
	var slot := 0.0
	var born := 0.0
	var stun := 0.0
	var tell_t := -1.0
	var rotor: Node3D
	var eye: MeshInstance3D
	var wob := 0.0
	var start := Vector3.ZERO

	func _ready() -> void:
		hp = kit.BUZZ_HP
		add_to_group("targets"); add_to_group("boss_parts")
		Look.piece(self, Look.cyl(0.36, 0.3, 0.2, 14), Look.mat("paint:#e2b12c"))
		Look.piece(self, Look.ball(0.2), Look.mat("metal:#3a3f48"), Vector3(0, 0.12, 0))
		eye = Look.piece(self, Look.box(Vector3(0.26, 0.08, 0.06)), Look.mat("glow:#ff3a2a:4"), Vector3(0, 0.0, 0.32), false)
		Look.piece(self, Look.cyl(0.05, 0.02, 0.22, 6), Look.mat("metal:#20242a"), Vector3(0, -0.2, 0), false)
		rotor = Node3D.new(); rotor.position = Vector3(0, 0.3, 0); add_child(rotor)
		Look.piece(rotor, Look.box(Vector3(0.95, 0.02, 0.09)), Look.mat("metal:#20242a"), Vector3.ZERO, false)
		var sb := StaticBody3D.new(); sb.collision_layer = 4; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.5; cs.shape = sh
		sb.add_child(cs); sb.set_meta("owner", self); add_child(sb)

	func center() -> Vector3: return global_position
	func can_fire() -> bool: return not dead and born > 1.2 and stun <= 0.0 and tell_t < 0.0
	func stun_for(s: float) -> void:
		stun = maxf(stun, s); wob = 1.0; tell_t = -1.0
		eye.material_override = Look.mat("glow:#ff3a2a:4")
		FX.sparks(global_position, kit.PING_COL, 6, 3.0)

	func tell() -> void:
		tell_t = 0.6
		eye.material_override = Look.mat("glow:#ffd23a:9")
		Snd.at(Snd.alt("enemy_windup_hornet", "hornet_buzz"), global_position, -4, 0.1, 0.1)

	func damage(a: float, p: Vector3, _d: Vector3) -> bool:
		if dead: return false
		hp -= a; wob = 1.0
		FX.hit_sparks(p, Vector3.UP, Color(1, 0.85, 0.4), 5)
		if hp <= 0.0: pop(); return true
		return false

	func pop(quiet := false) -> void:
		if dead: return
		dead = true
		remove_from_group("targets"); remove_from_group("boss_parts")
		if not quiet:
			FX.explosion(global_position, 0.35); FX.sparks(global_position, Color(1, 0.8, 0.4), 12, 5.0)
			Snd.at("explode_small", global_position, -4, 0.15, 0.05)
			kit.buzzer_down(self)
		queue_free()

	func _physics_process(dt: float) -> void:
		if dead or not is_instance_valid(kit.boss): return
		if born == 0.0: start = global_position     # (placed just after it entered the tree)
		born += dt; stun = maxf(0.0, stun - dt); wob = maxf(0.0, wob - dt * 2.0)
		var b: Node3D = kit.boss
		var a: float = slot + kit.t * 0.8
		var goal := Vector3(b.global_position.x + cos(a) * 4.4, kit.floor_y + 5.4 + sin(kit.t * 2.0 + slot) * 0.35, b.global_position.z + sin(a) * 4.4)
		if stun > 0.0: goal.y -= 1.6
		if born < 1.0: global_position = start.lerp(goal, smoothstep(0.0, 1.0, born)) + Vector3(0, sin(born * PI) * 1.5, 0)
		else: global_position = global_position.lerp(goal, 1.0 - exp(-(2.0 if stun > 0.0 else 5.0) * dt))
		rotor.rotation.y += dt * (40.0 if stun <= 0.0 else 8.0)
		var pp: Vector3 = kit.player.global_position + Vector3(0, 0.9, 0)
		var f := pp - global_position; f.y = 0
		if f.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(f.x, f.z), 1.0 - exp(-8.0 * dt))
		rotation.x = sin(kit.t * 23.0) * wob * 0.4; rotation.z = sin(kit.t * 29.0) * wob * 0.5 + (0.5 * sin(kit.t * 5.0) if stun > 0.0 else 0.0)
		if tell_t >= 0.0:
			tell_t -= dt
			if tell_t < 0.0:
				eye.material_override = Look.mat("glow:#ff3a2a:4")
				if stun <= 0.0 and b.state != "stunned" and not b.dead: kit.combat.enemy_shot(global_position + Vector3(0, -0.15, 0), pp)

## ------------------------------------------------------------------ a Patch Drone that mends the crane
class BossPatch extends "res://scripts/enemy_patch.gd":
	var boss: Node3D
	func _pick_ward() -> Node3D:
		if is_instance_valid(boss) and not boss.dead and boss.state != "dying": return boss
		return super._pick_ward()
	func _ward_spot() -> Vector3:
		if ward != boss: return super._ward_spot()
		var wc: Vector3 = boss.center()
		var back: Vector3 = wc - player.global_position; back.y = 0
		back = back.normalized() if back.length() > 0.1 else Vector3.BACK
		var side := back.cross(Vector3.UP) * (1.6 if get_instance_id() % 2 == 0 else -1.6)
		return wc + back * 2.6 + side + Vector3(0, 2.4, 0)
	func _bubble_r(b: Node3D) -> float:
		return 2.3 if b == boss else super._bubble_r(b)
