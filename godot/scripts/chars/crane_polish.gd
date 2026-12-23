extends Node3D
## Crane Bot polish (2026-12-04): pacing, spectacle and feedback for the Crane Yard finale. cranebot.gd makes one
## in spawn() and calls tick(), on_hit(), on_rip(), on_phase2(), on_dying(), on_dead(); its "overtime" and "deck"
## states run step_overtime() / step_deck(). `--no-boss-polish` turns all of it off (the fight as before).
##   PHASE BEATS   the jib rip and the last stand each get a short in-engine beat: the view glances over to
##                 the crane and pulls back (view only, steering never changes), a slow-motion moment, a title
##                 banner that says what changes. Shots that hit it while it is busy ripping clang off.
##   OVERTIME      the last stand (below 25%, phase 2) opens with a 2.6 s beat instead of just speeding up: it
##                 rears on its tracks, its stacks spit fire, its visor turns electric blue and Foreman Grudd
##                 yells over the yard speaker; then it rams its magnet into the deck and the first Live Deck goes.
##   LIVE DECK     (last stand only) the arena floor is laid in long steel plates. The crane drives current into
##                 every other plate: the plates about to go live crawl with blue arcs and hum for a good second
##                 and a half (two seconds the first time), then zap. Then the other set lights up and zaps.
##                 Safe: a dark plate (never more than two steps away), anything high (the rust blocks, the
##                 crane's own tracks) or being in the air at the zap. The zap also fries any of its own crew on
##                 the live plates. Pushing that much current blows its fuse: it is drained for 2.4 s afterwards
##                 (sagging, sparking, taking extra damage): the reward for staying on your feet.
##   HIT FEEDBACK  every hit sparks where it lands (gold on a stunned crane), small hits tink, and as it loses
##                 health armour panels shear off with a crunch at set marks; the last blow gets a camera beat
##                 and Vesk clocks it out.
## Meshes and materials are built once per fight (the deck plates on the first Overtime); nothing per frame.

const Device := preload("res://scripts/device.gd")
const ScrapBurst := preload("res://scripts/chars/scrap_burst.gd")
static var _off := OS.get_cmdline_user_args().has("--no-boss-polish")
static func off() -> bool:
	return _off

const DECK_COL := Color(0.45, 0.85, 1.0)
const BAND_N := 12            # plates across the arena (alternating sets)
const OT_T := 2.6             # the Overtime beat
const TELL_FIRST := 2.0       # the first Live Deck's first plates: a longer read
const TELL := 1.55
const TELL_NEXT := 1.5         # the second set lights while the first zaps (so it shows 1.5 s in all)
const ZAP_T := 0.4
const DRAIN_T := 2.4
const SHEDS := [0.85, 0.7, 0.35, 0.15]   # health marks where armour shears off

var boss: Node3D              # cranebot.gd
var bands: Array = []         # one plate overlay per band (MeshInstance3D)
var mats: Array = []          # the two sets' materials
var band_w := 3.6
var x0 := 0.0
var pending_overtime := false
var overtime_done := false
var deck_n := 0
var ph := "off"               # "tell" / "zap" (Live Deck), "tease" (Overtime), "" / "off" (dark)
var pulse := 0
var pulses := 2
var set_ := 0
var pt := 0.0
var tell_len := TELL
var zapped := false
var ot_t := 0.0
var ot_fx := 0.0
var hit_cd := 0.0
var tink_cd := 0.0
var clang_cd := 0.0
var sheds_done := 0
var said_drain := false
# camera beat (view only, added on top of whatever else is framing)
var cam_t := 0.0
var cam_len := 0.0
var cam_boom := 0.0
var cam_fov := 0.0
var cam_ap := Vector3.ZERO    # (yaw, boom, fov) applied last frame
var stats := { "decks": 0, "deck_hits": 0, "deck_frys": 0, "overtime": 0 }

func setup(b: Node3D) -> void:
	boss = b
	name = "CranePolish"

func cleanup() -> void:
	_cam_release()
	for n in bands: if is_instance_valid(n): n.queue_free()
	bands.clear()

# ---------- every frame ----------
func tick(dt: float) -> void:
	hit_cd -= dt; tink_cd -= dt; clang_cd -= dt
	if not bands.is_empty() and boss.state not in ["deck", "overtime"] and ph != "off": _bands_off(); ph = "off"
	_cam_step(dt)

## A short camera beat on the crane: the view swings most of the way to it and pulls back, then eases home.
func beat(secs: float, boom := 2.4, fov := 6.0) -> void:
	cam_len = secs; cam_t = secs; cam_boom = boom; cam_fov = fov

func _cam_step(dt: float) -> void:
	var cam = Game.cam
	if cam == null or not ("extra_yaw" in cam): return
	var want := Vector3.ZERO
	if cam_t > 0.0 and Game.shake_scale > 0.0:
		cam_t = maxf(0.0, cam_t - dt)
		var u := 1.0 - cam_t / cam_len
		var env := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.7, 1.0, u))
		var p: Vector3 = boss.player.global_position
		var c: Vector3 = boss.center()
		var d := 0.0
		if Vector2(c.x - p.x, c.z - p.z).length() > 2.0:
			d = angle_difference(float(cam.yaw), atan2(c.x - p.x, c.z - p.z))
		want = Vector3(d * 0.8 * env, cam_boom * env, cam_fov * env)
	_cam_apply(want)

func _cam_apply(want: Vector3) -> void:
	var cam = Game.cam
	if cam == null or not ("extra_yaw" in cam): return
	cam.extra_yaw += want.x - cam_ap.x
	cam.extra_boom += want.y - cam_ap.y
	cam.extra_fov += want.z - cam_ap.z
	cam_ap = want

## The crane is gone: the plates go, the camera beat eases home over a moment, then this frees itself.
func retire() -> void:
	for n in bands: if is_instance_valid(n): n.queue_free()
	bands.clear()
	cam_t = 0.0
	var from := cam_ap
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(k: float): _cam_apply(from * (1.0 - k)), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)

func _cam_release() -> void:
	var cam = Game.cam
	if cam and "extra_yaw" in cam:
		cam.extra_yaw -= cam_ap.x; cam.extra_boom -= cam_ap.y; cam.extra_fov -= cam_ap.z
	cam_ap = Vector3.ZERO; cam_t = 0.0

# ---------- hits ----------
## Every hit that lands: sparks where it hit (rate-limited), a tink on small ones, armour shedding at the marks.
func on_hit(amount: float, point: Vector3, mult: float) -> void:
	var c: Vector3 = boss.center()
	var at := point if point != Vector3.ZERO and point.distance_to(c) < 5.0 else c + Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.8), randf_range(-0.8, 0.8))
	if hit_cd <= 0.0:
		hit_cd = 0.12 if Device.phone() else 0.07
		var col := Color(1, 0.95, 0.55) if mult > 1.0 else Color(1, 0.7, 0.35)
		FX.sparks(at, col, 7 if amount < 3.0 else 12, 4.5 if amount < 3.0 else 6.5)
	if amount < 3.0 and tink_cd <= 0.0:
		tink_cd = 0.11
		Snd.at("boss_armor_clang", at, -12.0, 0.25, 0.05)
	var f: float = boss.hp / boss.BOSS_HP
	while sheds_done < SHEDS.size() and f <= SHEDS[sheds_done]:
		sheds_done += 1
		_shed()

## An armour panel shears off: a crunch, a puff of fire and a few plates tumbling away.
func _shed() -> void:
	var c: Vector3 = boss.center() + Vector3(randf_range(-0.9, 0.9), 0.5, randf_range(-0.9, 0.9))
	FX.explosion(c, 0.45)
	ScrapBurst.burst(boss.get_parent(), c, 1.0, boss.G931.paint(boss, boss.skin_mats), 5)
	FX.stop(0.05); FX.shake(0.6)
	Snd.at("boss_armor_clang", c, 2.0, 0.1, 0.05); Snd.at("explode_small", c, -2.0, 0.1, 0.05)
	boss.rock_v += Vector2(-1.6, randf_range(-1.2, 1.2))

## A shot while it's tearing its jib off: it clangs off (the rip can't be hurt, now the player can tell).
func on_busy_hit(point: Vector3) -> void:
	if clang_cd > 0.0: return
	clang_cd = 0.25
	var at: Vector3 = point if point != Vector3.ZERO else boss.center()
	FX.sparks(at, Color(0.85, 0.9, 1.0), 6, 5.0)
	Snd.at("boss_armor_clang", at, -8.0, 0.2, 0.05)
	if boss.combat and randf() < 0.35: boss.combat.float_text(at + Vector3(0, 0.8, 0), "CLANG", Color(0.8, 0.85, 0.95), 34)

# ---------- phase change beat ----------
func on_rip() -> void:
	beat(3.4, 2.6, 7.0)

func on_phase2() -> void:
	FX.stop(0.08)

# ---------- Overtime: the last stand's opening beat ----------
func want_overtime() -> bool:
	return not overtime_done and boss.phase == 2 and boss.hp > 0.0 and boss.hp < boss.BOSS_HP * 0.25

func start_overtime() -> void:
	overtime_done = true; pending_overtime = false
	stats.overtime = 1
	boss.state = "overtime"; ot_t = 0.0; ot_fx = 0.0
	boss.warn.visible = false; boss._fan_hide(); boss.sprays = 0
	Game.glow_to(boss.cab_glow, 0.5)
	boss.eye_mat.emission = Color(0.35, 0.8, 1.0)
	_build_bands()
	beat(OT_T + 0.6, 3.0, 8.0)
	FX.slow(0.45, 0.7); FX.shake(0.9)
	Snd.at("mast_dish_powerup", boss.center(), 4, 0.0)
	Snd.at("chars_crane_roar", boss.center(), 4, 0.0)
	# (audio20: Grudd's line waits for the roar's peak to pass instead of starting under it; `--no-audio20`)
	if Snd.has_voice("bp_grudd_overtime"):
		if Snd.audio20: get_tree().create_timer(0.9, false).timeout.connect(func(): Game.say("bp_grudd_overtime", true))
		else: Game.say("bp_grudd_overtime", true)
	if Game.hud and Game.hud.has_method("show_banner"):
		Game.hud.show_banner("OVERTIME!", preload("res://scripts/level/text495/text495.gd").v("The deck's going live: stand on a dark plate or get up high!", "The deck goes live: dark plates or high ground!"), DECK_COL)
	Game.combat_event.emit("boss_overtime", boss.position)
	if Engine.has_meta("et_log"): print("[boss] overtime at hp %.0f" % boss.hp)

## Returns true when the beat is over (the crane has started its first Live Deck).
func step_overtime(dt: float) -> bool:
	ot_t += dt
	var u := clampf(ot_t / OT_T, 0.0, 1.0)
	# rear up on the tracks, shuddering, then slam down onto the deck
	boss.rotation.x = -0.14 * sin(minf(u, 0.82) / 0.82 * PI * 0.5) + sin(boss.t * 38.0) * 0.01 if u < 0.86 else 0.0
	boss.jib_h += ((boss.JIB_UP + 1.0 if u < 0.82 else 0.45) - boss.jib_h) * (1.0 - exp(-(4.0 if u < 0.82 else 14.0) * dt))
	ot_fx -= dt
	if ot_fx <= 0.0 and u < 0.85:
		ot_fx = 0.22 if Device.phone() else 0.14
		var st: Array = boss.stacks
		var p: Vector3 = (st.pick_random() as Node3D).global_position if not st.is_empty() else boss.center() + Vector3(0, 1.4, 0)
		FX.explosion(p + Vector3(0, 0.3, 0), 0.35)
		FX.sparks(boss.magnet.global_position, DECK_COL, 6, 4.0)
	if u > 0.4: _bands_tease(u)
	if ot_t >= OT_T:
		boss.rotation.x = 0.0
		FX.explosion(boss.magnet.global_position, 0.8); FX.ring(Vector3(boss.position.x, boss.position.y + 0.1, boss.position.z), DECK_COL, 2.2)
		FX.shake(1.3); FX.stop(0.06)
		Snd.at("crane_slam", boss.position, 4, 0.05)
		if bands.is_empty(): boss.state = "idle"; boss.st_t = 0.6
		else: start_deck(true)
		return true
	return false

# ---------- Live Deck ----------
func can_deck() -> bool:
	return overtime_done and not bands.is_empty()

func start_deck(first := false) -> void:
	boss.state = "deck"
	deck_n += 1; stats.decks += 1
	pulse = 0; pulses = 3 if boss.hp < boss.BOSS_HP * 0.1 else 2
	# the first set is the one under Vesk: it is always a real threat
	set_ = _band_of(boss.player.global_position.x) % 2
	_bands_off()                                                  # (the Overtime tease lit both sets)
	ph = "tell"; pt = 0.0; zapped = false
	tell_len = TELL_FIRST if first else TELL
	boss.warn.visible = false
	Snd.at("hz_volt_fuse", boss.magnet.global_position, 4, 0.05, 0.0)
	Game.combat_event.emit("boss_deck", boss.position)

func _band_of(x: float) -> int:
	return clampi(int(floor((x - x0) / band_w)), 0, BAND_N - 1)

## The deck: tell, zap, (next set) tell, zap... then the fuse blows and the crane is drained.
func step_deck(dt: float) -> void:
	pt += dt
	boss.jib_h += (0.45 - boss.jib_h) * (1.0 - exp(-10.0 * dt))
	boss.rotation.z = sin(boss.t * 40.0) * 0.008
	var cur: StandardMaterial3D = mats[set_]
	var oth: StandardMaterial3D = mats[1 - set_]
	if ph == "tell":
		var k := clampf(pt / tell_len, 0.0, 1.0)
		var flick := 1.0 if Game.reduce_flash else 0.85 + 0.15 * sin(boss.t * (10.0 + k * 14.0))   # (a gentle shimmer, under 4 Hz)
		cur.albedo_color = Color(DECK_COL.r, DECK_COL.g, DECK_COL.b, (0.2 + 0.5 * k) * flick)
		_show_set(set_, true)
		if randf() < dt * (10.0 if Device.phone() else 22.0) * (0.4 + k): _arc(set_, 3 + int(k * 4.0))
		if randf() < dt * 3.0: Snd.at("mast_spark", _band_point(set_), -4, 0.15, 0.1)
		if pt >= tell_len:
			ph = "zap"; pt = 0.0; zapped = false
			cur.albedo_color = Color(0.85, 0.97, 1.0, 0.95)
			Snd.at("hz_volt_blast", boss.player.global_position, 2, 0.08, 0.0)
			Snd.at("hz_short_zap", boss.magnet.global_position, 2, 0.1, 0.0)
			FX.shake(0.7)
			for i in (3 if Device.phone() else 6): _arc(set_, 6)
			_fry_bots(set_)
			# the other set starts its tell under the zap (unless this was the last pulse)
			if pulse + 1 < pulses: _show_set(1 - set_, true); oth.albedo_color = Color(DECK_COL.r, DECK_COL.g, DECK_COL.b, 0.15)
	elif ph == "zap":
		cur.albedo_color.a = 0.95 * (1.0 - pt / ZAP_T * 0.6) * (1.0 if Game.reduce_flash else 0.85 + 0.15 * sin(boss.t * 24.0))
		if not zapped: _zap_check(set_)
		if pulse + 1 < pulses:
			oth.albedo_color = Color(DECK_COL.r, DECK_COL.g, DECK_COL.b, 0.15 + 0.1 * pt / ZAP_T)
		if pt >= ZAP_T:
			_show_set(set_, false)
			pulse += 1
			if pulse >= pulses:
				_drained()
				return
			set_ = 1 - set_
			ph = "tell"; pt = ZAP_T; tell_len = TELL_NEXT     # (the tell started under the zap)

func _zap_check(s: int) -> void:
	var pl: Node3D = boss.player
	var p := pl.global_position
	if p.y - boss.floor_y > 0.4: return                          # on a block, the tracks, or in the air
	var a: Rect2 = boss.area
	if not a.grow(-0.2).has_point(Vector2(p.x, p.z)): return
	var b := _band_of(p.x)
	if b % 2 != s: return
	var inside := minf(p.x - (x0 + b * band_w), x0 + (b + 1) * band_w - p.x)
	if inside < 0.3: return                                     # on the seam: the benefit of the doubt
	if boss.combat.invuln > 0.0: return
	zapped = true
	stats.deck_hits += 1
	boss.combat.hurt_player(1, null)
	if pl is CharacterBody3D: (pl as CharacterBody3D).velocity.y = maxf((pl as CharacterBody3D).velocity.y, 6.5)
	FX.sparks(p + Vector3(0, 0.6, 0), DECK_COL, 14, 6.0)
	if Engine.has_meta("et_log"): print("[boss] live deck hit Vesk")

func _fry_bots(s: int) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.dead or not b.has_method("damage"): continue
		var p: Vector3 = (b as Node3D).global_position
		if b.get("flier") or p.y - boss.floor_y > 0.6 or not boss.area.has_point(Vector2(p.x, p.z)): continue
		if _band_of(p.x) % 2 != s: continue
		FX.sparks(p + Vector3(0, 0.5, 0), DECK_COL, 10, 5.0)
		if b.damage(6.0, p, Vector3.UP): stats.deck_frys += 1

## All that current blows its fuse: it sags and sparks, taking extra damage, for a couple of seconds.
func _drained() -> void:
	_bands_off()
	boss.state = "stunned"; boss.stun_t = maxf(boss.stun_t, DRAIN_T)
	boss.rotation.z = 0.0
	FX.explosion(boss.center() + Vector3(0, 1.2, 0), 0.7)
	FX.sparks(boss.center(), DECK_COL, 20, 6.0)
	Snd.at("crane_stun", boss.center(), 2, 0.05); Snd.at("crane_jam_sputter", boss.center(), 0, 0.05, 0.2)
	if boss.combat: boss.combat.float_text(boss.center() + Vector3(0, 2.2, 0), "FUSE BLOWN!", DECK_COL, 52)
	Game.combat_event.emit("boss_drained", boss.position)

# ---------- the plates ----------
func _build_bands() -> void:
	if not bands.is_empty(): return
	var a: Rect2 = boss.area
	if a.size.x <= 0.0: return
	band_w = a.size.x / BAND_N; x0 = a.position.x
	var pm := PlaneMesh.new(); pm.size = Vector2(band_w - 0.3, a.size.y - 0.8)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 0.88, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.75), Color(1, 1, 1, 1)])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 32; gt.height = 2
	for s in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA     # (mixed, not added: it has to read on a sunlit floor too)
		m.albedo_texture = gt; m.albedo_color = Color(DECK_COL.r, DECK_COL.g, DECK_COL.b, 0.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats.append(m)
	for i in BAND_N:
		var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = mats[i % 2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true; add_child(mi)
		mi.global_position = Vector3(x0 + (i + 0.5) * band_w, boss.floor_y + 0.1, a.get_center().y)
		mi.visible = false
		bands.append(mi)
	preload("res://scripts/level/deck518/deck518.gd").dress(self)     # deck518: arcs over the live plates

## During the Overtime roar the plates flicker faintly in turn, so the player sees the deck before it goes live.
func _bands_tease(u: float) -> void:
	if bands.is_empty(): return
	ph = "tease"
	for s in 2:
		_show_set(s, true)
		(mats[s] as StandardMaterial3D).albedo_color.a = 0.2 * (0.5 + 0.5 * preload("res://scripts/level/a11y495/a11y495.gd").wave(u + s * PI / 30.0, 30.0)) * clampf((u - 0.4) * 3.0, 0, 1)

func _show_set(s: int, on: bool) -> void:
	for i in range(s, bands.size(), 2): (bands[i] as Node3D).visible = on

func _bands_off() -> void:
	for n in bands: (n as Node3D).visible = false
	for m in mats: (m as StandardMaterial3D).albedo_color.a = 0.0
	ph = ""

func _band_point(s: int) -> Vector3:
	var i := s + 2 * (randi() % (BAND_N / 2))
	var a: Rect2 = boss.area
	return Vector3(x0 + (i + randf_range(0.15, 0.85)) * band_w, boss.floor_y + 0.15, randf_range(a.position.y + 1.0, a.end.y - 1.0))

func _arc(s: int, n: int) -> void:
	FX.sparks(_band_point(s), DECK_COL, n, 3.5)

## For the autoplayer: where to stand to be safe from the plates now telling (INF when nothing is coming).
func safe_x(p: Vector3) -> float:
	if boss.state != "deck" or ph not in ["tell", "zap"]: return INF
	var b := _band_of(p.x)
	if b % 2 != set_: return p.x if ph == "zap" else INF     # (zapping: stay put on the dark plate)
	var l := x0 + b * band_w - 0.9; var r := x0 + (b + 1) * band_w + 0.9
	var lok := b > 0; var rok := b < BAND_N - 1
	if lok and (not rok or absf(p.x - l) < absf(p.x - r)): return l
	return r

# ---------- the end ----------
func on_dying() -> void:
	beat(3.9, 3.4, 9.0)
	_bands_off()

func on_dead() -> void:
	if Snd.has_voice("bp_vesk_clockout"):
		get_tree().create_timer(0.9, not preload("res://scripts/level/f939/f939.gd").ON, false, true).timeout.connect(Game.say.bind("bp_vesk_clockout", true))
