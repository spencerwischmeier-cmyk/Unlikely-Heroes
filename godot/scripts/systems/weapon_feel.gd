extends Node
## Weapon feel (2026-11-29): what makes each blaster read and land differently. combat.gd calls in through
## `Game.combat.feel` (on_fire, trail, impact, hit_bot); the secondaries themselves live in combat.gd.
##   muzzle flash   one pooled flash per weapon (a glow card and two crossed streaks; a short light on PC),
##                  bigger each V-level, gold at V5, huge for the Vent Lance
##   recoil         Vesk's arm and gun kick (player.gd reads combat.fire_kick) and a camera kick, scaled by the
##                  screen-shake setting (off when shake is off)
##   trails         cached streak cones on bolts, lances, pellets and seeker drones, longer each level
##   impacts        sparks / dust / splinters, a scorch mark and a hit sound chosen by the surface that was hit
##                  (metal, stone, wood, grass/gravel: the footstep tables in audio_director.gd)
##   sound layers   each level is heard: the fire sound drops in pitch and gains layers (snap, pump rack, sub)
##   bombs          a thump-bomb's band blinks faster as its fuse runs out
##   reticle extras Vent Lance ready ring, Hive Lock brackets on locked bots and a lock count, AIRBURST and
##                  PETAL PUNCH prompts; the first time each weapon is held a toast teaches its secondary
## `--no-weapon-feel` turns all of this off (combat falls back to its plain flash and sounds).
## Nothing is built per shot: meshes and materials are made once, flashes and scorch marks are pooled.

const Device := preload("res://scripts/device.gd")
const X59 := preload("res://scripts/systems/fx59.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const M369 := preload("res://scripts/level/marker369/marker369.gd")   # marker369: lock brackets on the drawn bot (`--no-marker369`)
const I101 := preload("res://scripts/level/inter101/inter101.gd")   # inter101: flock gulls startle
const W138 := preload("res://scripts/level/weapon138/weapon138.gd")   # weapon138: gun spring, bolt head glow, impact pops
const R167 := preload("res://scripts/level/react167/react167.gd")
const I91 := preload("res://scripts/level/inter91/inter91.gd")   # inter91: shots that hit the world answer back
const G1061 := preload("res://scripts/level/g1061/g1061.gd")
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: the flash is seen at any frame rate
const A297 := preload("res://scripts/level/aim297/aim297.gd")   # aim297: the flash stays on the gun when the bolt starts elsewhere
const S218 := preload("res://scripts/level/splash218/splash218.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")   # impactfx336: impacts by what was hit (`--no-impactfx336`)
const M385 := preload("res://scripts/level/muzzle385/muzzle385.gd")   # muzzle385: firing looks right every shot (`--no-muzzle385`)
const H381 := preload("res://scripts/level/hitsurf381/hitsurf381.gd")   # hitsurf381: impacts look and sound like what they hit (`--no-hitsurf381`)

var on := not OS.get_cmdline_user_args().has("--no-weapon-feel")
var phone := Device.phone()
var lite := Device.tier() != "pc"
var combat: Node

# muzzle flashes: id -> { root, core, a, b, t, base }
var flashes := {}
var flash_light: OmniLight3D
var flash_light_t := 0.0
var _quad: QuadMesh
var _soft: GradientTexture2D
var _streak_tex: GradientTexture2D
var _trail_tex: GradientTexture2D
var _name_surface: Array = []
var _mats := {}
# trails
var _cone: CylinderMesh
# scorch marks
var marks: Array = []          # { node, t, life, size }
var mark_i := 0
var _mark_mat: StandardMaterial3D
var _surf_cache := {}
# counters for the weapon test
var flashes_shown := 0
var trails_made := 0
var impacts := {}
# overlay
var layer: CanvasLayer
var overlay: Control
var head: Font
var body_font: Font
var t := 0.0

func _ready() -> void:
	if not on: return
	combat = Game.combat
	if combat == null: on = false; return
	combat.feel = self
	_quad = QuadMesh.new(); _quad.size = Vector2.ONE
	_soft = GradientTexture2D.new(); _soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5); _soft.fill_to = Vector2(1.0, 0.5); _soft.width = 64; _soft.height = 64
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.35, Color(1, 1, 1, 0.75))
	_soft.gradient = g
	# a streak card: bright at the muzzle end (bottom of the texture), fading out along its length and to the sides
	_streak_tex = GradientTexture2D.new(); _streak_tex.width = 16; _streak_tex.height = 64
	_streak_tex.fill = GradientTexture2D.FILL_LINEAR; _streak_tex.fill_from = Vector2(0.5, 1.0); _streak_tex.fill_to = Vector2(0.5, 0.0)
	var sg := Gradient.new(); sg.set_color(0, Color(1, 1, 1, 1)); sg.set_color(1, Color(1, 1, 1, 0))
	_streak_tex.gradient = sg
	# a trail cone's side uses v 0 (head) .. 0.5 (tail) of its texture: bright at the head, gone by the tail
	_trail_tex = GradientTexture2D.new(); _trail_tex.width = 4; _trail_tex.height = 64
	_trail_tex.fill = GradientTexture2D.FILL_LINEAR; _trail_tex.fill_from = Vector2(0.5, 0.0); _trail_tex.fill_to = Vector2(0.5, 0.5)
	var tg := Gradient.new(); tg.set_color(0, Color(1, 1, 1, 0.9)); tg.set_color(1, Color(1, 1, 1, 0))
	_trail_tex.gradient = tg
	_cone = CylinderMesh.new(); _cone.top_radius = 1.0; _cone.bottom_radius = 0.0; _cone.height = 1.0
	_cone.radial_segments = 5 if lite else 6; _cone.rings = 1; _cone.cap_top = false; _cone.cap_bottom = false
	for id in combat.ORDER: _make_flash(id)
	if not phone:
		flash_light = OmniLight3D.new(); flash_light.light_energy = 0.0; flash_light.omni_range = 4.0; flash_light.visible = false
		add_child(flash_light)
	_mark_mat = StandardMaterial3D.new(); _mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mark_mat.albedo_color = Color(0.05, 0.04, 0.04, 0.7)
	_mark_mat.albedo_texture = _soft
	var holder := Node3D.new(); holder.name = "ScorchMarks"; add_child(holder)
	for i in (8 if phone else 20):
		var mi := MeshInstance3D.new(); mi.mesh = _quad; mi.material_override = _mark_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false
		holder.add_child(mi)
		marks.append({ node = mi, t = 0.0, life = 0.0, size = 0.3 })
	head = HD.head_font(); body_font = HD.body_font()
	layer = CanvasLayer.new(); layer.layer = 5; add_child(layer)
	overlay = Control.new(); overlay.set_anchors_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)
	combat.weapon_changed.connect(_on_equip)
	# the starting Arc Lancer is in hand before this connects: its trick is taught once Dodger flies
	if Teach.on() and not combat.sec_off.has("arc_lancer"):
		if Game.is_complete("dodger_launch"): _on_equip.call_deferred("arc_lancer")
		else: _lance_wait()

# ---------------------------------------------------------------- materials (built once per colour)
func _mat(c: Color, energy: float, billboard: bool, tex: Texture2D) -> StandardMaterial3D:
	var key := "%s|%.1f|%s|%d" % [c.to_html(), energy, billboard, tex.get_instance_id()]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, 1.0)
	m.albedo_texture = tex
	if billboard: m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mats[key] = m
	return m

## The flash base size per weapon (the Bloom's is a wide burst, the Lancer's a tight spit).
const FLASH := { arc_lancer = 0.55, scatter_bloom = 1.25, thump_lobber = 0.9, seeker_hive = 0.65 }

func _make_flash(id: String) -> void:
	var root := Node3D.new(); root.visible = false; add_child(root)
	var core := MeshInstance3D.new(); core.mesh = _quad
	var a := MeshInstance3D.new(); a.mesh = _quad
	var b := MeshInstance3D.new(); b.mesh = _quad
	for mi in [core, a, b]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# the two streaks lie along the shot (local -Z), crossed
	a.position = Vector3(0, 0, -0.5); a.rotation = Vector3(-PI / 2, 0, 0); a.scale = Vector3(0.35, 1.0, 1.0)
	if W138.on(): a.position = Vector3(0, 0, -0.8); a.scale = Vector3(0.3, 1.6, 1.0); core.scale = Vector3.ONE * 0.6   # weapon138: longer, thinner streaks, smaller core
	b.transform = Transform3D(Basis(Vector3.BACK, PI / 2) * a.basis, a.position)   # the same streak turned a quarter about the shot
	flashes[id] = { root = root, core = core, a = a, b = b, t = 0.0, dur = 0.06, size = 1.0, gold = -1 }

func _paint_flash(f: Dictionary, c: Color, gold: bool, vent: bool) -> void:
	var key := (2 if vent else (1 if gold else 0))
	if f.gold == key: return
	f.gold = key
	var col := Color(0.85, 1.0, 1.0) if vent else c
	f.core.material_override = _mat(col, 2.0 if W138.on() else 3.0, true, G1061.soft(_soft))
	f.a.material_override = _mat(col, 2.4, false, _streak_tex)
	f.b.material_override = f.a.material_override

# ---------------------------------------------------------------- calls from combat
## A shot went out. `kind` is "" for a normal shot, "vent" for a Vent Lance, "locked" for a Hive Lock volley.
func on_fire(id: String, muzzle: Vector3, dir: Vector3, lv: int, kind := "", proj: Node3D = null) -> void:
	if not on: return
	var bolt_start := muzzle
	if A297.ON and A297.shifted > 0.001 and A297.gun != Vector3.ZERO: muzzle = A297.gun   # aim297: flash, light and sparks on the gun
	var gold := lv >= 5
	var vent := kind == "vent"
	var c: Color = combat.weapon_color(id)
	# flash
	var f: Dictionary = flashes[id]
	_paint_flash(f, c, gold, vent)
	var size: float = FLASH[id] * (0.8 + 0.1 * lv + (0.2 if gold else 0.0)) * (2.4 if vent else (1.4 if kind == "locked" else 1.0))
	size *= W138.flash_var(id, kind)
	f.size = size; f.t = 0.0; f.dur = 0.11 if vent else (0.08 if id == "scatter_bloom" else 0.055)
	var r: Node3D = f.root
	r.visible = true
	r.global_position = muzzle
	if dir.length() > 0.01:
		r.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD) * Basis(Vector3.FORWARD, randf() * TAU)
	r.scale = Vector3.ONE * size
	flashes_shown += 1
	if flash_light:
		flash_light.visible = true; flash_light.light_color = c if not vent else Color(0.7, 1, 1)
		flash_light.global_position = muzzle + dir * 0.3
		flash_light.light_energy = preload("res://scripts/level/a11y495/a11y495.gd").muzzle_lamp((3.0 if vent else 1.6) * (0.8 + 0.1 * lv)); flash_light.omni_range = 3.0 + size * 2.0
		flash_light_t = 0.07
	M385.fired(self, id, muzzle, dir)   # muzzle385: the flash rides the drawn gun, wall check, colour held
	preload("res://scripts/level/a11y495/a11y495.gd").muzzle(f)   # a11y495: reduced flashing dims it
	# trail on the projectile
	if proj:
		trail(proj, "lance" if vent else "bolt", lv)
		if bolt_start.distance_to(muzzle) > 0.5 and proj.get_child_count() > 0:   # aim297: the trail grows in from the bolt's start
			var tr: Node3D = proj.get_child(0) as Node3D
			if tr:
				var sc := tr.scale; var ps := tr.position
				tr.scale = Vector3(sc.x, sc.y * 0.05, sc.z); tr.position = ps * 0.05
				var tw := tr.create_tween().set_parallel(true)
				tw.tween_property(tr, "scale", sc, 0.08); tw.tween_property(tr, "position", ps, 0.08)
	# recoil: the camera kicks (the arm reads combat.fire_kick itself)
	var cam = Game.player.get("cam") if Game.player else null
	if cam and "kick" in cam:
		var k: float = combat.fire_kick * float(Game.shake_scale)
		cam.kick = maxf(float(cam.kick), k * (0.6 if id == "arc_lancer" and not vent else 1.0))
	_fire_sound(id, lv, kind)
	W138.fire(id, muzzle, dir, lv, kind)
	X59.muzzle(id, muzzle, dir, lv, kind)   # fx59: spark fan / back-blast

## Each level is heard: a lower, heavier fire sound and extra layers as the gun grows.
func _fire_sound(id: String, lv: int, kind: String) -> void:
	var down := 1.0 - 0.025 * (lv - 1)
	match id:
		"arc_lancer":
			if kind == "vent":
				Snd.play("lance_vent" if Snd.has_sound("lance_vent") else "blaster_snap", -1, 0.04, 0.0)
				Snd.play("blaster", -5, 0.0, 0.0, 0.72)
				return
			Snd.play("blaster", -9, 0.05, 0.0, down)
			if lv >= 3: Snd.play("blaster_snap", -19 + lv, 0.08, 0.05, 1.1)
		"scatter_bloom":
			Snd.play("scatter_fire", -4, 0.05, 0.0, down)
			if lv >= 4: Snd.play("explode_sub", -15, 0.05, 0.1)
			if Snd.has_sound("scatter_rack"):
				get_tree().create_timer(0.3 - 0.015 * lv, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): Snd.play("scatter_rack", -10 + lv, 0.05, 0.1))
		"thump_lobber":
			Snd.play("lobber_fire", -3, 0.06, 0.0, down)
			if lv >= 3: Snd.play("explode_sub", -17 + lv, 0.05, 0.1)
		"seeker_hive":
			if kind == "locked":
				Snd.play("seeker_fire", -1, 0.04, 0.0, 0.92)
				Snd.play("seeker_whir", -6, 0.05, 0.0, 1.2)
			else:
				Snd.play("seeker_fire", -5, 0.08, 0.0, 1.0 + 0.03 * (lv - 1))

## A streak behind a projectile (its local +Y is the way it flies). Pellets skip it on phones.
const TRAIL := { bolt = [1.1, 0.05], lance = [5.0, 0.13], pellet = [0.55, 0.045], seeker = [0.8, 0.045] }
func trail(proj: Node3D, kind: String, lv: int) -> void:
	if not on or not TRAIL.has(kind): return
	if phone and kind == "pellet": return
	var len_w: float = TRAIL[kind][0] * (1.0 + 0.12 * (lv - 1))
	var rad: float = TRAIL[kind][1] * (1.0 + 0.08 * (lv - 1))
	var wpn := "arc_lancer" if kind in ["bolt", "lance"] else ("scatter_bloom" if kind == "pellet" else "seeker_hive")
	var c: Color = Color(0.8, 1.0, 1.0) if kind == "lance" else combat.weapon_color(wpn)
	var mi := MeshInstance3D.new(); mi.mesh = _cone
	mi.material_override = _mat(c, 2.0 if kind != "lance" else 3.0, false, _trail_tex)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ps := proj.scale
	mi.scale = Vector3(rad / maxf(ps.x, 0.01), len_w / maxf(ps.y, 0.01), rad / maxf(ps.z, 0.01))
	mi.position = Vector3(0, -0.5 * len_w / maxf(ps.y, 0.01), 0)
	proj.add_child(mi)
	if kind == "bolt": W138.bolt_head(proj, c, lv)
	trails_made += 1

## A projectile hit the world: sparks / dust / splinters, a sound and a scorch mark for that surface.
func impact(pos: Vector3, normal: Vector3, collider: Object, wpn: String, kind: String, lv: int) -> void:
	if not on: return
	if H381.wrap(self, pos, normal, collider, wpn, kind, lv): return   # hitsurf381: the impact logger
	I101.shot_at(pos)
	R167.shot_at(pos)   # react167: street lamps stutter
	preload("res://scripts/level/birds377/birds377.gd").shot_at(pos)   # birds377: birds near the hit take off
	preload("res://scripts/level/react496/react496_rec.gd").shot_at(pos, normal)   # react496: pipes hiss, shutters bang, the tower bell rings
	preload("res://scripts/level/i656/i656_rec.gd").shot_at(pos, normal)   # i656: lamps swing, sacks thump, wires twang
	S218.shot(pos, normal)   # splash218: the plaza fountain pool splashes
	I91.shot(pos)   # inter91: trees shed leaves, hanging things swing, machines ding
	var s := I336.resolve(collider, pos)      # impactfx336: what was hit (the mesh seen there, its own look and names), not its area's floor
	if s == "": s = _surface(collider)
	s = H381.surf(collider, pos, s, normal)   # hitsurf381: glass, plain boxes by their look
	impacts[s] = int(impacts.get(s, 0)) + 1
	var n := normal if normal.length() > 0.1 else Vector3.UP
	var big := kind in ["bomb", "lance"]
	if I336.water(pos, n): return      # impactfx336: into the fountain pool: splash218's splash only
	if not H381.play(pos, n, s, kind) and not I336.play(pos, n, s, kind):   # hitsurf381 first      # impactfx336: foliage, cloth, scrap, rubber, lawn / soil dust in its own colour
		match s:
			"wood":
				FX.hit_sparks(pos, -n, Color(0.75, 0.55, 0.3), 3 if kind == "pellet" else 6)
				Snd.at("impact_wood", pos, -8 if kind == "pellet" else -4, 0.12, 0.06)
			"stone":
				if kind != "pellet": FX.puff(pos + n * 0.1, Color(0.7, 0.68, 0.64))
				FX.hit_sparks(pos, -n, Color(0.8, 0.78, 0.72), 3 if kind == "pellet" else 5)
				Snd.at("impact_stone", pos, -8 if kind == "pellet" else -4, 0.12, 0.06)
			"grass", "gravel":
				if kind != "pellet": FX.dust(pos + n * 0.05, 4, 0.5 if not big else 1.2)
				Snd.at("impact_stone", pos, -11, 0.15, 0.08)
			_:
				FX.hit_sparks(pos, -n, Color(1.0, 0.85, 0.5), 3 if kind == "pellet" else 7)
				Snd.at("impact_metal", pos, -8 if kind == "pellet" else -4, 0.12, 0.06)
	var size := { bolt = 0.32, lance = 0.75, pellet = 0.18, seeker = 0.35, bomb = 1.8 }.get(kind, 0.3) as float
	W138.impact(pos, n, s, kind, combat.weapon_color(wpn))
	var msz := size * (1.0 + 0.05 * (lv - 1))
	if I336.ON:      # impactfx336: no mark on leaves / cloth / moving things; shrink or drop one that would hang over an edge
		msz = I336.fit(get_viewport().world_3d.direct_space_state, pos, n, msz) if I336.markable(collider, s) else 0.0
	msz = H381.mark(collider, pos, n, s, msz, get_viewport().world_3d.direct_space_state)   # hitsurf381: not on glow, signs, glass, curves, movers
	if msz > 0.0: _mark(pos, n, msz, 6.0 if not phone else 3.5)

## A projectile hit a bot: the Vent Lance and Hive drones get their own crunch on top of combat's sparks.
func hit_bot(pos: Vector3, dir: Vector3, wpn: String, kind: String, kill: bool) -> void:
	if not on: return
	match kind:
		"lance":
			FX.hit_sparks(pos, dir, Color(0.75, 1.0, 1.0), 12)
			Snd.at("bolt_hit", pos, -1, 0.05, 0.0)
			if kill: FX.stop(0.04)
		"seeker":
			Snd.at("seeker_hit", pos, -6, 0.12, 0.05)

func _mark(pos: Vector3, n: Vector3, size: float, life: float) -> void:
	var m: Dictionary = marks[mark_i]
	mark_i = (mark_i + 1) % marks.size()
	var mi: MeshInstance3D = m.node
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	mi.global_transform = Transform3D(Basis.looking_at(-n, up) * Basis(Vector3.BACK, randf() * TAU), pos + n * 0.025)
	mi.scale = Vector3.ONE * size
	mi.visible = true
	m.t = 0.0; m.life = life; m.size = size

## The surface under a hit: the floor material table / node names audio_director.gd uses for footsteps.
func _surface(col: Object) -> String:
	if col == null or not (col is Node): return "metal"
	var id := col.get_instance_id()
	if _surf_cache.has(id): return _surf_cache[id]
	var s := "metal"
	var d = Snd.director if "director" in Snd else null
	var n: Node = col
	var found := false
	if d and is_instance_valid(d) and "ground_mat" in d:
		if d.has_method("_ground_mats"): d._ground_mats()
		var m: Node = n
		for i in 3:
			if m == null or m == Game.level: break
			if m is GeometryInstance3D and (m as GeometryInstance3D).material_override != null and d.ground_mat.has((m as GeometryInstance3D).material_override):
				s = d.ground_mat[(m as GeometryInstance3D).material_override]; found = true; break
			for ch in m.get_children():
				if ch is GeometryInstance3D and (ch as GeometryInstance3D).material_override != null and d.ground_mat.has((ch as GeometryInstance3D).material_override):
					s = d.ground_mat[(ch as GeometryInstance3D).material_override]; found = true; break
			if found: break
			m = m.get_parent()
	if not found and d and is_instance_valid(d):
		if _name_surface.is_empty() and d.get_script(): _name_surface = d.get_script().get_script_constant_map().get("NAME_SURFACE", [])
		for i in 4:
			if n == null or n == Game.level: break
			var nm := String(n.name).to_lower()
			if not nm.begins_with("@"):
				for k in _name_surface:
					if nm.contains(k[0]): s = k[1]; found = true; break
			if found: break
			n = n.get_parent()
	if s in ["tile", "concrete"]: s = "stone"
	if _surf_cache.size() > 512: _surf_cache.clear()
	_surf_cache[id] = s
	return s

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if not on: return
	t += dt
	for id in flashes:
		var f: Dictionary = flashes[id]
		if not f.root.visible: continue
		f.t += F887.first(f.t, dt)
		var k: float = clampf(f.t / f.dur, 0.0, 1.0)
		if k >= 1.0: f.root.visible = false; continue
		f.root.scale = Vector3.ONE * f.size * (1.0 + 0.4 * k) * (1.0 - k * k)
	if flash_light and flash_light.visible:
		var ldt: float = F887.first(0.07 - flash_light_t, dt)
		flash_light_t -= ldt
		flash_light.light_energy *= preload("res://scripts/level/fps338/fps338.gd").decay(0.6, ldt)   # fps338: the same fade at any frame rate
		if flash_light_t <= 0.0: flash_light.visible = false
	for m in marks:
		if not m.node.visible: continue
		m.t += dt
		if m.t >= m.life: m.node.visible = false
		elif m.t > m.life - 0.6: m.node.scale = Vector3.ONE * m.size * maxf(0.02, (m.life - m.t) / 0.6)
	# thump-bomb fuse: the band blinks faster as the fuse runs down
	for b in combat.bolts:
		if b.kind != "bomb" or not is_instance_valid(b.node) or b.node.get_child_count() == 0: continue
		var left := clampf(float(b.life) / (0.9 if b.small else 1.6), 0.0, 1.0)
		var rate := lerpf(16.0, 4.0, left)
		(b.node.get_child(0) as Node3D).visible = preload("res://scripts/level/a11y495/a11y495.gd").blink(fmod(t * rate, 1.0) < 0.6)   # a11y495: reduced flashing keeps the band lit
	# the Vent Lance's ready tick: heard the moment the heat is high enough to let go
	var vr: bool = combat.current == "arc_lancer" and not combat.sec_off.has("arc_lancer") and not combat.overheated \
		and combat.heat >= combat.VENT_MIN and combat.fire_held >= combat.VENT_HOLD
	if vr and not _vent_was: Snd.play("lance_ready" if Snd.has_sound("lance_ready") else "ui_move", -7, 0.0, 0.2)
	_vent_was = vr
	_update_overlay()

# ---------------------------------------------------------------- teaching and reticle extras
func _on_equip(id: String) -> void:
	if Game.hud == null or not Game.hud.has_method("toast") or combat.sec_off.has(id): return
	var seen = Game.data.get("sec_hints", {})
	if not (seen is Dictionary): seen = {}
	if seen.get(id, false) or Teach.seen("trick_" + id): return
	# taught in the next calm moment after the weapon is first in hand (bought at Gizmart: right after the
	# shop closes). The starting Arc Lancer waits until Dodger is flying: the junkyard teaches the basics.
	if Teach.on() and id == "arc_lancer" and not Game.is_complete("dodger_launch"):
		_lance_wait()
		return
	var show := func():
		var s2 = Game.data.get("sec_hints", {})
		if not (s2 is Dictionary): s2 = {}
		s2[id] = true; Game.data["sec_hints"] = s2
		var sec: Dictionary = combat.SECONDARY[id]
		var how: String = sec.how
		if Device.touch(): how = how.replace("Press fire", "Tap FIRE").replace("fire", "FIRE")   # the on-screen button's name
		Game.hud.toast("TRICK: " + sec.name, how + ".", combat.weapon_color(id), 4.5, HD.weapon_icon(id))
		return 5.0
	Teach.request("trick_" + id, show, { prio = 1, dur = 5.0 })

func _lance_wait() -> void:
	if not Game.zone_cleared.is_connected(_lance_later): Game.zone_cleared.connect(_lance_later)

func _lance_later(z: String) -> void:
	if z != "dodger_launch": return
	Game.zone_cleared.disconnect(_lance_later)
	_on_equip("arc_lancer")

var _ov_on := false
var _vent_was := false
func _update_overlay() -> void:
	var show := false
	if Game.player and not Game.input_locked and not combat.wheel_open and combat.has_method("secondary_state"):
		var st: Dictionary = combat.secondary_state()
		show = st.on and (st.ready or st.count > 0 or (combat.current == "arc_lancer" and float(combat.heat) > 0.25) \
			or (combat.current == "seeker_hive" and combat.hive_hold >= combat.LOCK_START))
	overlay.visible = show
	if show or _ov_on: overlay.queue_redraw()
	_ov_on = show

func _draw_overlay() -> void:
	var st: Dictionary = combat.secondary_state()
	var vp := overlay.get_viewport_rect().size
	var c := vp * 0.5
	var col: Color = combat.weapon_color(combat.current)
	var hint := ""
	match combat.current:
		"arc_lancer":
			# a ring that closes as the heat reaches vent level, then pulses
			var f: float = st.frac
			var rc := Color(0.75, 1.0, 1.0) if st.ready else Color(0.45, 0.95, 1.0, 0.5)
			overlay.draw_arc(c, 52, -PI / 2, -PI / 2 + TAU * f, 40, Color(HD.INK, 0.6), 6.0, true)
			overlay.draw_arc(c, 52, -PI / 2, -PI / 2 + TAU * f, 40, rc, 3.0 if not st.ready else 3.0 + 1.5 * sin(t * 14.0), true)
			if st.ready: hint = "LET GO: VENT LANCE"
		"scatter_bloom":
			if st.ready:
				for i in 6:
					var a := -PI / 2 + TAU * i / 6.0 + t * 1.5
					overlay.draw_circle(c + Vector2(cos(a), sin(a)) * (48.0 + 3.0 * sin(t * 10.0)), 4.0, col.lightened(0.3), true, -1, true)
				hint = "POINT BLANK: PETAL PUNCH"
		"thump_lobber":
			if st.ready: hint = "TAP FIRE: AIRBURST" if Device.touch() else "FIRE AGAIN: AIRBURST"
		"seeker_hive":
			var cam := overlay.get_viewport().get_camera_3d()
			if cam:
				var counts := {}
				for tg in combat.locks:
					if not is_instance_valid(tg): continue
					counts[tg] = int(counts.get(tg, 0)) + 1
				for tg in counts:
					var wp: Vector3 = M369.at(tg, tg.center())   # marker369: on the bot as drawn, not its last tick
					if cam.is_position_behind(wp): continue
					var sp := cam.unproject_position(wp)
					if M369.ON and not overlay.get_viewport_rect().grow(300.0).has_point(sp): continue   # marker369: far off the side (huge coordinates)
					var s := 22.0 + 6.0 * sin(t * 9.0)
					for q in 4:
						var dx := 1.0 if q % 2 == 0 else -1.0
						var dy := 1.0 if q < 2 else -1.0
						var corner := sp + Vector2(dx, dy) * s
						var pts := PackedVector2Array([corner - Vector2(dx * 9, 0), corner, corner - Vector2(0, dy * 9)])
						overlay.draw_polyline(pts, Color(HD.INK, 0.8), 6.0, true)
						overlay.draw_polyline(pts, col, 3.0, true)
					if counts[tg] > 1: HD.text(overlay, head, sp + Vector2(s + 6, -s + 4), "x2", 16, col, 0, 4)
			# painting: a ring shrinking onto the reticle, and the lock pips
			if combat.hive_hold >= combat.LOCK_START:
				var ph := fposmod(t * 3.0, 1.0)
				overlay.draw_arc(c, lerpf(70.0, 40.0, ph), 0, TAU, 40, Color(col, 0.5 * (1.0 - ph)), 2.0, true)
			if st.max > 0:
				for i in st.max:
					var pc := c + Vector2((i - (st.max - 1) * 0.5) * 16.0, 58.0)
					overlay.draw_circle(pc, 6.0, Color(HD.INK, 0.8), true, -1, true)
					overlay.draw_circle(pc, 4.0, col if i < st.count else HD.SLOT, true, -1, true)
			if st.count > 0: hint = "LET GO: SEND %d" % st.count
	if hint != "":
		HD.text(overlay, head, c + Vector2(0, preload("res://scripts/level/chief423/chief423.gd").hint_y(112.0, c)), hint, 18, col.lightened(0.35), 1, 5, 0.75 + 0.25 * sin(t * 8.0))   # chief423: below a press-to-use prompt
