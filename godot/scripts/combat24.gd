extends RefCounted
## combat24 (2026-12-04): reasons to mix the wrench, the blasters and their secondaries instead of holding fire,
## and smoother target picks on touch and pad. Measured with systems/zz_combat_probe.gd (`--combat-probe`, and the
## `--et-style=` autoplayer in zz_enemy_test.gd). `--no-combat24` turns all of it off; each part has its own flag:
##   --no-rattle       a wrench hit (swing, finisher, slam, stomp) that doesn't scrap a bot RATTLES it: little
##                     stars spin over its head for 1.5 s (2 s after a finisher or slam) and blaster hits on it land
##                     x1.5 (x1.25 on the Crew Chief). The wrench opens, the blaster cashes in
##   --no-coil-quench  a wrench swing that connects knocks the Arc Lancer's coils cool (-0.3 heat; ends an overheat
##                     once the heat is back under the restart line), so a wrench swing mid-burst keeps it firing
##   --no-quick-draw   each weapon keeps its own refire timer: swapping to another weapon has it ready in 0.12 s
##                     (the swap used to carry the last weapon's long reload over, up to 0.85 s after a lob)
##   --no-wrench-aim   the wrench lunge picks the bot the stick points at (the crosshair while shooting or with the
##                     stick idle), not simply the nearest one (which could be behind Vesk); a combo stays on its bot
##   --no-assist-break touch and pad aim assist: no pull toward a bot behind a wall (touch), nearer bots weigh
##                     more (touch, like the pad), and a drag or stick push away from the assisted bot lets go of
##                     it at once (no pull, no slow-down for 0.3 s) instead of fighting the thumb
##   --no-swing-cancel a dash or jump during a wrench recovery ends it: the next swing is ready 0.1 s later
##                     (a finisher used to lock the wrench for 0.6 s whatever Vesk did)
## No per-frame meshes or materials and no instance uniforms: the rattle stars are one shared quad and material,
## one MeshInstance3D per bot, made the first time that bot is rattled.

const Teach := preload("res://scripts/systems/teach.gd")
const F1162 := preload("res://scripts/level/f1162/f1162.gd")
const M330 := preload("res://scripts/level/melee330/melee330.gd")   # melee330 (`--no-melee330`)
const A35 := preload("res://scripts/audio35.gd")   # audio35: the sounds below (`--no-audio35`: as before)

static var _args := OS.get_cmdline_user_args()
static var off: bool = _args.has("--no-combat24")
static var rattle: bool = not off and not _args.has("--no-rattle")
static var quench: bool = not off and not _args.has("--no-coil-quench")
static var quick_draw: bool = not off and not _args.has("--no-quick-draw")
static var wrench_aim: bool = not off and not _args.has("--no-wrench-aim")
static var assist_break: bool = not off and not _args.has("--no-assist-break")
static var swing_cancel: bool = not off and not _args.has("--no-swing-cancel")

const RATTLE_T := 1.5
const RATTLE_T_BIG := 2.0
const RATTLE_MULT := 1.5
const QUENCH := 0.3

## counters the combat probe prints
static var stats := { rattles = 0, cashed = 0, bonus = 0.0, quenches = 0, unjammed = 0, swaps = 0, cancels = 0 }
static var _rattled: Array = []          # bots with a live rattle (ticked by combat)
static var clock := 0.0                  # game seconds (combat's physics steps), so hit-stop and slow frames don't eat a rattle
static var _star_mesh: QuadMesh
static var _star_mat: StandardMaterial3D
static var _text_ms := -10000
static var _cash_fx_ms := -10000

# ---------------------------------------------------------------- rattle
## A wrench hit landed on `t` and didn't scrap it.
static func on_wrench_hit(t: Node, big: bool) -> void:
	if not rattle or t == null or not is_instance_valid(t) or t.get("dead") or not t.is_in_group("bots") or t.is_in_group("boss"): return
	var until := clock + (RATTLE_T_BIG if big else RATTLE_T)
	t.set_meta("c24_rattle", maxf(float(t.get_meta("c24_rattle", 0.0)), until))
	if not _rattled.has(t): _rattled.append(t)
	stats.rattles += 1
	A35.rattle((t.center() as Vector3) + Vector3(0, 0.8, 0))
	var now := Time.get_ticks_msec()
	if now - _text_ms > 1800 and Game.combat:
		_text_ms = now
		Game.combat.float_text((t.center() as Vector3) + Vector3(0, 0.9, 0), "RATTLED!", Color(1.0, 0.86, 0.35), 34)
	_teach()

static func rattled(t: Node) -> bool:
	return rattle and is_instance_valid(t) and float(t.get_meta("c24_rattle", 0.0)) > clock

## The damage a blaster hit does to `t` (x1.5 while it is rattled). `fam` is the source family.
static func cash_in(t: Node, dmg: float, gun: bool) -> float:
	if not gun or not rattled(t) or t.get("dead"): return dmg
	var m := RATTLE_MULT if float(t.get("react_mass") if t.get("react_mass") != null else 1.0) < 2.0 else 1.25
	var out := snappedf(dmg * m, 0.1)
	stats.cashed += 1; stats.bonus += out - dmg
	var now := Time.get_ticks_msec()
	if now - _cash_fx_ms > 140:
		_cash_fx_ms = now
		var c: Vector3 = t.center()
		FX.sparks(c, Color(1.0, 0.85, 0.35), 6, 5.0)
		if not A35.cash(c): Snd.at("blaster_snap", c, -12, 0.08, 0.06)
	return out

static func tick(dt: float) -> void:
	clock += dt
	if _rattled.is_empty(): return
	var tt := clock
	for i in range(_rattled.size() - 1, -1, -1):
		var b = _rattled[i]  # untyped: a typed assign of a freed bot errors
		if not is_instance_valid(b):
			_rattled.remove_at(i); continue
		var st = b.get_meta("c24_stars") if b.has_meta("c24_stars") else null
		var live: bool = not b.get("dead") and float(b.get_meta("c24_rattle", 0.0)) > clock
		if not live:
			if is_instance_valid(st): st.visible = false
			_rattled.remove_at(i); continue
		if st == null or not is_instance_valid(st):
			st = _make_stars(b); b.set_meta("c24_stars", st)
		st.visible = true
		var left := float(b.get_meta("c24_rattle", 0.0)) - clock
		# three little stars circling the bot's head (a cartoon daze), shrinking away in the last 0.3 s
		st.global_position = (b.center() as Vector3) + Vector3(0, 0.85 * float(b.get("model_scale") if b.get("model_scale") != null else 1.0), 0)
		st.rotation = Vector3(0, tt * 7.0 + float(b.get_instance_id() % 7), 0)
		var k := clampf(left / 0.3, 0.0, 1.0)
		for j in st.get_child_count():
			var c: Node3D = st.get_child(j)
			c.position.y = 0.06 * sin(tt * 9.0 + j * 2.1)
			c.scale = Vector3.ONE * (0.11 + 0.02 * sin(tt * 12.0 + j)) * k

static func _make_stars(b: Node) -> Node3D:
	if _star_mat == null:
		_star_mesh = QuadMesh.new(); _star_mesh.size = Vector2.ONE
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.albedo_color = Color(1.0, 0.86, 0.3)
		m.albedo_texture = _star5()
		m.render_priority = 2
		_star_mat = m
	var ring := Node3D.new(); ring.top_level = true
	for j in 3:
		var mi := MeshInstance3D.new(); mi.mesh = _star_mesh; mi.material_override = _star_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * j / 3.0
		mi.position = Vector3(cos(a) * 0.32, 0, sin(a) * 0.32)
		ring.add_child(mi)
	b.add_child(ring)
	return ring

## A solid five-point cartoon star with a soft edge, 32x32, made once (not the foes21 four-point glint, which
## means "a rivet is coming").
static func _star5() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var pts := PackedVector2Array()
	for i in 10:
		var r := 15.0 if i % 2 == 0 else 6.5
		var a := -PI / 2 + PI * i / 5.0
		pts.append(Vector2(15.5, 16.5) + Vector2(cos(a), sin(a)) * r)
	for y in 32:
		for x in 32:
			var cov := 0.0
			for sy in 2:
				for sx in 2:
					if Geometry2D.is_point_in_polygon(Vector2(x + 0.25 + sx * 0.5, y + 0.25 + sy * 0.5), pts): cov += 0.25
			img.set_pixel(x, y, Color(1, 1, 1, cov))
	return ImageTexture.create_from_image(img)

static func _teach() -> void:
	if Game.hud == null or not Game.hud.has_method("toast"): return
	var key := "c24_rattle"
	if Teach.seen(key): return
	var how := "Wrench a bot, then blast it while the stars spin: blaster hits land harder"
	var show := func():
		Game.hud.toast("WRENCH, THEN BLAST", how + ".", Color(1.0, 0.86, 0.35), 4.5)
		A35.hint_card()
		return 5.0
	if Teach.on(): Teach.request(key, show, { prio = 1, dur = 5.0, fight_ok = true })
	else:
		Teach.mark(key); show.call()

# ---------------------------------------------------------------- the Arc Lancer's coils
## A wrench swing connected: cool the coils.
static func on_swing_connect(combat: Node) -> void:
	if not quench or combat.heat <= 0.05: return
	combat.heat = maxf(0.0, combat.heat - QUENCH)
	stats.quenches += 1
	if combat.overheated and combat.heat <= 0.45:
		combat.overheated = false; stats.unjammed += 1
	var p: Node3D = combat.player
	if p and p.has_method("_muzzle"): FX.puff(p._muzzle(), Color(0.85, 0.95, 1.0))
	if A35.has("a35_quench"): Snd.play("a35_quench", -4, 0.06, 0.25)
	else: Snd.play("lance_ready" if Snd.has_sound("lance_ready") else "ui_move", -12, 0.05, 0.1, 0.8)

# ---------------------------------------------------------------- wrench target pick
## The bot the wrench lunge turns to: the nearest within `reach`, but weighted toward where the stick points
## (or the camera faces with the stick idle); the bot the combo is already on is kept while it is in reach.
static func melee_pick(p: Node3D, combat: Node, reach: float, wish: Vector3, last: Node3D) -> Node3D:
	var origin := p.global_position
	var want := Vector3(wish.x, 0, wish.z)
	# strafing while shooting, the stick says where to step, not what to hit: go by the crosshair then
	if want.length() < 0.2 or float(p.get("aim_hold")) > 0.0:
		var cam = Game.cam
		want = cam.forward() if cam and cam.has_method("forward") else Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
		want.y = 0
	want = want.normalized() if want.length() > 0.01 else Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
	var best: Node3D = null
	var bs := INF
	for t in combat.get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate"): continue
		var c: Vector3 = t.center()
		var d := Vector2(c.x - origin.x, c.z - origin.z)
		var dist := d.length()
		if dist >= reach or absf(c.y - origin.y - 0.8) >= 2.0: continue
		if M330.ON and not M330.clear(p, t, c): continue   # melee330: no lunge toward a bot behind a wall
		var dot := Vector2(want.x, want.z).dot(d / maxf(dist, 0.01)) if dist > 0.3 else 1.0
		# behind the stick: counts as 2.5 m further; to the side: up to 1.2 m further
		var s := dist + (1.0 - dot) * 0.6 + (2.5 if dot < -0.2 else 0.0)
		if t == last: s -= 0.8
		s += F1162.late(p, t, c - origin, reach, dot, last)   # f1162: a still thing the swing cannot hit
		if s < bs: bs = s; best = t
	return best
