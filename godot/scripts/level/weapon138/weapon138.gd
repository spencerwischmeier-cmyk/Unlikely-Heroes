extends Node
## weapon138 (2026-12-08): feedback-only blaster feel, built on top of systems/weapon_feel.gd. No damage, rate, spread or aim changes.
##   gun spring    each shot kicks the held gun back, up and a little sideways on a damped spring, so it overshoots and
##                 settles instead of a straight ease (player.gd asks `gun()` for the weapon's transform and `arm_pitch()`
##                 for the forearm, so it is only a layer on the weapon / arm attach, not the skeleton)
##   muzzle        each flash is a little different in size, and the gun breathes a thin vapour wisp every few shots
##                 (every shot when the coils are hot)
##   bolt head     a small soft glow at the front of every Arc Lancer bolt so it reads against bright walls
##   impacts       a quick bright pop where a bolt lands on a wall (and a puff of smoke on metal); one pooled set of quads
##   hit tick      a tiny high tick when a bolt hits a bot, a lower thud on top when it scraps one (sounds that already exist)
## Camera kick stays with weapon_feel (scaled by the shake setting); the gun spring is also scaled down by the
## shake setting (to 35 % when shake is off) and the pops skip under reduced flashing.
## `--no-weapon138` turns all of it off. Nothing is built per shot except one glow quad on a bolt (cached mesh and material).

static var I: Node = null
static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-weapon138")

const Device := preload("res://scripts/device.gd")
var lite := Device.tier() != "pc"
# gun spring state: back (m), pitch (rad), roll (rad), yaw (rad), each with a velocity
var s := [0.0, 0.0, 0.0, 0.0]
var v := [0.0, 0.0, 0.0, 0.0]
var shots := 0
var _quad: QuadMesh
var _soft: GradientTexture2D
var _mats := {}
var pops: Array = []
var pop_i := 0
var _tick_ms := -1000
var combat: Node

func _ready() -> void:
	I = self
	_quad = QuadMesh.new(); _quad.size = Vector2.ONE
	_soft = GradientTexture2D.new(); _soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5); _soft.fill_to = Vector2(1.0, 0.5); _soft.width = 64; _soft.height = 64
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.3, Color(1, 1, 1, 0.8))
	_soft.gradient = g
	for i in (4 if lite else 8):
		var mi := MeshInstance3D.new(); mi.mesh = _quad; mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		pops.append({ node = mi, t = 0.0, life = 0.1, size = 0.5 })

func _exit_tree() -> void:
	if I == self: I = null

func _glow(c: Color, e: float) -> StandardMaterial3D:
	var key := "%s|%.1f" % [c.to_html(), e]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(c.r * e, c.g * e, c.b * e, 1.0); m.albedo_texture = preload("res://scripts/level/g1061/g1061.gd").soft(_soft)
	_mats[key] = m
	return m

# ---------------------------------------------------------------- calls from weapon_feel / combat / player
## A shot went out (weapon_feel.on_fire).
static func fire(id: String, muzzle: Vector3, dir: Vector3, lv: int, kind: String) -> void:
	if I != null: I._fire(id, muzzle, dir, lv, kind)

## Size wobble for the muzzle flash. fix142: the plain Arc Lancer flash is 40 % smaller (the bloom was bigger than the forearm);
## `--no-fix142-muzzle` gives the old size back.
static func flash_var(id := "", kind := "") -> float:
	if I == null: return 1.0
	var k := 0.6 if id == "arc_lancer" and kind == "" and not OS.get_cmdline_user_args().has("--no-fix142-muzzle") else 1.0
	return randf_range(0.9, 1.15) * k

## The weapon's transform with the spring layered on. `b` is its basis (x right, y up, z forward along the barrel).
static func gun(b: Basis, origin: Vector3, right: Vector3, f: Vector3) -> Transform3D:
	if I == null: return Transform3D(b, origin)
	var sp: Array = I.s
	b = b.rotated(right, -float(sp[1])).rotated(f, float(sp[2])).rotated(Vector3.UP, float(sp[3]))
	return Transform3D(b, origin - f * float(sp[0]))

## Extra forearm pitch (radians) for player._pose_gun_arm.
static func arm_pitch() -> float:
	return float(I.s[1]) * 0.5 + float(I.s[0]) * 1.5 if I != null else 0.0

## A glow at the head of a bolt (weapon_feel.trail, bolts only).
static func bolt_head(proj: Node3D, c: Color, lv: int) -> void:
	if I != null: I._bolt_head(proj, c, lv)

## A bolt landed on the world (weapon_feel.impact).
static func impact(pos: Vector3, n: Vector3, surf: String, kind: String, c: Color) -> void:
	if I != null: I._impact(pos, n, surf, kind, c)

# ---------------------------------------------------------------- internals
func _fire(id: String, muzzle: Vector3, dir: Vector3, lv: int, kind: String) -> void:
	shots += 1
	if combat == null: return
	var kk: float = clampf(float(combat.fire_kick) / 0.6, 0.6, 3.0)
	var sh: float = lerpf(0.35, 1.0, clampf(float(Game.shake_scale), 0.0, 1.0))
	var m := kk * sh
	v[0] += 1.8 * m; v[1] += 3.0 * m; v[2] += randf_range(-1.6, 1.6) * m; v[3] += randf_range(-1.0, 1.0) * m
	# vapour: a pale, thin curl from the muzzle every few shots, every shot when the coils are hot
	if id == "arc_lancer" and kind == "" and not Game.calm() and not lite:
		var hot: bool = float(combat.heat) > 0.5
		if hot or shots % 4 == 0:
			FX._emit(muzzle + dir * 0.2, FX._smoke_mesh, FX._bill(Color(0.85, 0.95, 1.0), 0.8, false, true, 0.22), 1, 0.5, Vector2(0.3, 0.8), Vector3(0, 1.2, 0), Vector2(0.12, 0.3) if not hot else Vector2(0.16, 0.4), 30, dir)

func _bolt_head(proj: Node3D, c: Color, lv: int) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _quad
	mi.material_override = _glow(c, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ps := proj.scale
	var w := 0.26 + 0.02 * lv
	mi.scale = Vector3(w / maxf(ps.x, 0.01), w / maxf(ps.x, 0.01), 1.0)
	proj.add_child(mi)

func _impact(pos: Vector3, n: Vector3, surf: String, kind: String, c: Color) -> void:
	if not Game.calm() or kind == "bomb": _pop(pos + n * 0.08, c.lightened(0.5), 0.75 if kind == "bolt" else (1.4 if kind in ["lance", "bomb"] else 0.4), 0.09)
	if kind == "bolt" and surf in ["metal", "stone"] and not lite and not preload("res://scripts/level/fx496/fx496.gd").ON:   # fx496 throws its own dust
		FX.puff(pos + n * 0.12, Color(0.55, 0.57, 0.6) if surf == "metal" else Color(0.7, 0.68, 0.64))

func _pop(pos: Vector3, c: Color, size: float, life: float) -> void:
	var p: Dictionary = pops[pop_i]; pop_i = (pop_i + 1) % pops.size()
	var mi: MeshInstance3D = p.node
	mi.material_override = _glow(c, 2.4)
	mi.global_position = preload("res://scripts/level/g1061/g1061.gd").off_wall(self, pos); mi.scale = Vector3.ONE * size; mi.visible = true
	p.t = 0.0; p.life = life; p.size = size

func _on_hit(kill: bool) -> void:
	var now := Time.get_ticks_msec()
	if now - _tick_ms < 45: return
	_tick_ms = now
	if Snd.has_sound("blaster_snap"): Snd.play("blaster_snap", -18, 0.05, 0.0, 1.9)
	if kill and Snd.has_sound("explode_sub"): Snd.play("explode_sub", -16, 0.04, 0.0, 1.3)

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if combat == null and Game.combat != null:
		combat = Game.combat; combat.hit_marker.connect(_on_hit)
	for i in 4:
		var k := 300.0 if i != 0 else 380.0
		var c := 16.0 if i != 0 else 20.0
		v[i] += (-k * s[i] - c * v[i]) * dt
		s[i] += v[i] * dt
	for p in pops:
		if not p.node.visible: continue
		p.t += preload("res://scripts/level/f887/f887.gd").first(p.t, dt)
		var k: float = p.t / p.life
		if k >= 1.0: p.node.visible = false
		else: p.node.scale = Vector3.ONE * p.size * (1.0 + 0.6 * k) * (1.0 - k * k)
