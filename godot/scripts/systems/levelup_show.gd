extends Node
## The weapon level-up moment (2026-12-09, Spencer asked for "a special animation that's played for each level up").
## Our own take on the classic "the gun rebuilds itself in your hands" beat: the fight keeps going (no cutscene,
## no lost control), but for about a second and a half the world slows and the held gun is visibly rebuilt.
##   0.00 s  time drops to 35% (V5: 25%), a soft shake; scrap bits (bolts, washers, gear teeth) in the gun's
##           colour appear in a ring around the hero and spiral in on the gun ("lvup_gather")
##   0.55 s  they slam home: a white flash and a ring at the gun, sparks, the gun model pops to 140% and
##           settles back with a wobble, the new look (glow, V5 gold) is already on it ("lvup_build")
##   0.60 s  a "V3!" stamp bounces up over the hero's head in the gun's colour, with "MOD SLOT OPEN" under it
##           when the new level opens a Tune-Up Bench slot (systems/tuneup.gd); the HUD's level-up card runs as before
## V5 (evolution) goes bigger: gold, twice the scrap, a second ring, a light burst, the evolved name on the stamp
## and its own sound ("lvup_v5"). The timeline runs on real time, so the slow-mo doesn't stretch it.
## Skipped during cutscenes or while the game is paused or input is locked (it then just plays the sound).
## Flags: `--no-lvup-show` (off: the old sound only), `--lvup-demo=<weapon>:<level>` (plays it 2 s after the
## start and every 4 s after, for screenshots; with --shot or a capture tool), `--lvup-hold=<s>` (with the demo: play
## once at 0.3 s and freeze at that second of the moment, e.g. 0.3 gathering, 0.75 the stamp).
## Cheap: ~16 to 32 tiny meshes with one shared unshaded material for ~0.6 s, two labels, no lights on phones.

const Tune := preload("res://scripts/systems/tuneup.gd")
const GOLD := Color(1.0, 0.82, 0.3)

var off := OS.get_cmdline_user_args().has("--no-lvup-show")
var shows: Array = []          # { t0, id, lv, color, bits: Array, stamp: Label3D, sub: Label3D, popped, base_scale, model }
var bit_meshes: Array = []
var mats := {}
var _lite: bool = preload("res://scripts/device.gd").tier() == "phone"
var played := 0                # shows played (tests read it)
const CUT := preload("res://scripts/ui/upgrade_cutaway.gd")
var cut = null                 # the cutaway on screen, if any
var quick := false             # `--lvup-quick`: in-world burst only, no cutaway
var cut_hold := -1.0           # `--cut-hold=<s>`: freeze the cutaway at that second (screenshots)
var hold := -1.0               # `--lvup-hold=<s>`: freeze the timeline at that second (screenshots)

static func is_off() -> bool:
	return OS.get_cmdline_user_args().has("--no-lvup-show")

func _ready() -> void:
	if off: set_process(false); return
	_connect.call_deferred()
	preload("res://scripts/level/a799/a799.gd").attach_card(self)   # f1062: subtitles over the level-up card
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lvup-demo="): _demo.call_deferred(a.substr(12))
		elif a.begins_with("--lvup-hold="): hold = float(a.substr(12))
		elif a.begins_with("--cut-hold="): cut_hold = float(a.substr(11))
		elif a == "--lvup-quick": quick = true

func _connect() -> void:
	if Game.combat and Game.combat.has_signal("weapon_level_up"):
		Game.combat.weapon_level_up.connect(play)

func _demo(spec: String) -> void:
	var p := spec.split(":")
	var id := p[0] if p.size() > 0 else "arc_lancer"
	var lv := int(p[1]) if p.size() > 1 else 3
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0 if hold < 0.0 else 0.3): return
	while is_inside_tree():
		if Game.combat and Game.combat.wdata.has(id):
			Game.combat.wdata[id].xp = 0 if lv <= 1 else int(Game.combat.XP_STEPS[lv - 2])
			if Game.combat.current != id: Game.combat.equip(id)
		play(id, lv)
		if hold >= 0.0: return
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

## The gun's world position: the held gun model, else the Arc Lancer's skinned glow parts, else the hand.
func _gun(id: String) -> Dictionary:
	var pl = Game.player
	if pl == null: return {}
	var wm = pl.get("weapon_models")
	if wm is Dictionary and wm.has(id) and is_instance_valid(wm[id]) and (wm[id] as Node3D).visible:
		return { pos = (wm[id] as Node3D).global_position, model = wm[id] }
	var lf = pl.get("lancer_fx")
	if is_instance_valid(lf) and lf is Node3D and lf.is_inside_tree():
		return { pos = (lf as Node3D).global_position, model = null }
	var yaw: float = pl.get("face_yaw") if pl.get("face_yaw") != null else 0.0
	return { pos = pl.global_position + Vector3(0, 1.15, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.45, model = null }

func play(id: String, lv: int) -> void:
	var v5 := lv >= 5
	var quiet := Game.input_locked or get_tree().paused or Game.player == null or preload("res://scripts/level/f1041/f1041.gd").down()     # f1041: not over a knockout
	if quiet:
		Snd.play("lvup_v5" if v5 else "lvup_build", -2, 0.0, 0.0)
		return
	played += 1
	if _cutaway_ok():
		_cutaway(id, lv)
		return
	_world(id, lv, false)

## The full-screen cutaway (scripts/ui/upgrade_cutaway.gd) unless `--lvup-quick`, a cutscene is running or one is
## already up. The fight is paused underneath, then the in-world burst plays straight from the slam.
func _cutaway_ok() -> bool:
	if quick or is_instance_valid(cut): return false
	var cs = get_node_or_null("../Cutscenes")
	if cs and String(cs.get("playing")) != "": return false
	return true

func _cutaway(id: String, lv: int) -> void:
	var col: Color = Game.combat.weapon_color(id) if Game.combat else Color.WHITE
	cut = CUT.new()
	cut.setup(id, lv, col)
	cut.hold = cut_hold
	var was_paused := get_tree().paused
	preload("res://scripts/level/menu500/menu500.gd").pause(get_tree())   # menu500: no freeze
	add_child(cut)
	await cut.done
	if is_instance_valid(cut): cut.queue_free()
	cut = null
	if not was_paused: get_tree().paused = false
	if Game.player: _world(id, lv, true)

func _world(id: String, lv: int, after_cut: bool) -> void:
	var v5 := lv >= 5
	var col: Color = GOLD if v5 else (Game.combat.weapon_color(id) if Game.combat else Color.WHITE)
	var g := _gun(id)
	var c: Vector3 = g.get("pos", Game.player.global_position + Vector3(0, 1.2, 0))
	# the scrap ring
	_ensure_meshes()
	var mat := _mat(col)
	var bits: Array = []
	var n := 30 if v5 else 16
	if _lite: n = int(n * 0.6)
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = bit_meshes[i % bit_meshes.size()]
		mi.material_override = preload("res://scripts/level/cele533/cele533.gd").mat(mat, col)   # cele533
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var host: Node = Game.main if Game.main else self
		host.add_child(mi)
		var a := TAU * i / n + randf() * 0.3
		var r := randf_range(1.5, 2.3) * (1.25 if v5 else 1.0)
		var h := randf_range(-0.6, 1.1)
		mi.global_position = c + Vector3(cos(a) * r, h, sin(a) * r)
		mi.scale = Vector3.ONE * 0.01
		bits.append({ node = mi, a = a, r = r, h = h, spin = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)),
			delay = randf() * 0.12 })
	# the stamp over the hero's head
	var stamp := _label("EVOLVED!" if v5 else "V%d!" % lv, col, 120 if v5 else 140)
	var sub_text := ""
	if v5 and Game.combat and "WEAPONS" in Game.combat: sub_text = String(Game.combat.WEAPONS[id].get("v5", ""))
	if _slot_opened(id, lv): sub_text = (sub_text + "\n" if sub_text != "" else "") + ("PICK A PATH" if lv == 3 and Tune.path_of(id) == 0 else "UPGRADE READY")
	var sub: Label3D = _label(sub_text, Color(0.85, 0.93, 1.0) if not v5 else GOLD.lightened(0.3), 60) if sub_text != "" else null
	# a glowing core at the gun that swells while the scrap gathers
	var core := MeshInstance3D.new()
	var csm := SphereMesh.new(); csm.radius = 0.2; csm.height = 0.4; csm.radial_segments = 12; csm.rings = 6
	core.mesh = csm; core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.transparency = 0.35
	preload("res://scripts/level/cele533/cele533.gd").glow(core, col, false)   # cele533
	(Game.main if Game.main else self).add_child(core)
	core.global_position = c; core.scale = Vector3.ONE * 0.01
	if not after_cut:
		Snd.play("lvup_gather", -3, 0.0, 0.0)
		FX.slow(0.25 if v5 else 0.35, 0.75 if v5 else 0.5)
		FX.shake(0.15)
	shows.append({ t0 = _now() - (0.55 if after_cut else 0.0), id = id, lv = lv, v5 = v5, color = col, bits = bits, stamp = stamp, sub = sub, popped = false, core = core,
		model = g.get("model"), base_scale = -1.0 })

func _slot_opened(id: String, lv: int) -> bool:
	if Tune.is_off(): return false
	return Tune.slot_text(id, lv) != ""

func _label(text: String, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text; l.font_size = size; l.pixel_size = 0.0028
	var f = load("res://scripts/ui/hud_draw.gd").head_font()
	if f: l.font = f
	l.modulate = col.lightened(0.15); l.outline_size = 22; l.outline_modulate = Color(0.04, 0.05, 0.08, 0.95)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false
	l.shaded = false; l.render_priority = 10; l.outline_render_priority = 9
	l.set_meta("sign_skip", true)
	l.scale = Vector3.ONE * 0.01
	var host: Node = Game.main if Game.main else self
	host.add_child(l)
	return l

func _ensure_meshes() -> void:
	if not bit_meshes.is_empty(): return
	var bx := BoxMesh.new(); bx.size = Vector3(0.16, 0.09, 0.24)
	var tor := TorusMesh.new(); tor.inner_radius = 0.06; tor.outer_radius = 0.13; tor.rings = 8; tor.ring_segments = 6
	var cy := CylinderMesh.new(); cy.top_radius = 0.05; cy.bottom_radius = 0.05; cy.height = 0.28; cy.radial_segments = 6
	var pr := PrismMesh.new(); pr.size = Vector3(0.18, 0.18, 0.1)
	bit_meshes = preload("res://scripts/level/cele533/cele533.gd").bits([bx, tor, cy, pr])   # cele533

func _mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if mats.has(k): return mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.35)
	mats[k] = m
	return m

func _process(dt: float) -> void:
	if shows.is_empty(): return
	var now := _now()
	for k in range(shows.size() - 1, -1, -1):
		var s: Dictionary = shows[k]
		var el: float = now - float(s.t0)
		if hold >= 0.0: el = minf(el, hold)
		var g := _gun(s.id)
		var c: Vector3 = g.get("pos", Vector3.ZERO)
		# 1) gather: bits spiral in on the gun over 0.55 s
		var gather := 0.55
		for b in s.bits:
			if not is_instance_valid(b.node): continue
			var q := clampf((el - b.delay) / (gather - b.delay), 0.0, 1.0)
			if q >= 1.0: b.node.visible = false; continue
			var e := q * q * (3.0 - 2.0 * q)
			var a: float = b.a + e * PI * 1.6
			var r: float = lerpf(b.r, 0.05, e * e)
			var pos := c + Vector3(cos(a) * r, lerpf(b.h, 0.0, e), sin(a) * r)
			b.node.global_position = pos
			b.node.rotation += b.spin * dt
			b.node.scale = Vector3.ONE * clampf(q * 6.0, 0.0, 1.0) * (1.0 - 0.4 * e)
		var cr = s.core
		if is_instance_valid(cr):
			if el < gather:
				cr.global_position = c
				var qq := el / gather
				cr.scale = Vector3.ONE * maxf(0.01, qq * qq * (1.6 if s.v5 else 1.1) * (1.0 + 0.12 * sin(el * 40.0)))
			else: cr.queue_free()
		# 2) the slam home
		if not s.popped and el >= gather:
			s.popped = true
			_slam(s, c)
		# 3) the gun model wobbles back from 140%
		var m = s.model
		if m != null and is_instance_valid(m) and s.popped:
			if float(s.base_scale) < 0.0: s.base_scale = float(m.get_meta("scale", 1.0))
			var t2 := clampf((el - gather) / 0.5, 0.0, 1.0)
			var pop := 1.0 + 0.4 * exp(-5.0 * t2) * cos(t2 * 14.0) if t2 < 1.0 else 1.0
			m.set_meta("scale", float(s.base_scale) * pop)
		# 4) the stamp: bounce in over the head, hang, rise and fade
		var head: Vector3 = Game.player.global_position + Vector3(0, 2.55, 0) if Game.player else c + Vector3(0, 1.4, 0)
		var st = s.stamp
		if is_instance_valid(st):
			var t3 := el - gather
			var life := 1.7 if s.v5 else 1.3
			if t3 < 0.0: st.visible = false
			else:
				st.visible = true
				var inn := clampf(t3 / 0.28, 0.0, 1.0)
				var sc := (1.0 + 0.35 * sin(inn * PI)) * inn
				var out := clampf((t3 - life) / 0.35, 0.0, 1.0)
				st.scale = Vector3.ONE * maxf(0.01, sc)
				st.global_position = head + Vector3(0, out * 0.6, 0)
				st.modulate.a = 1.0 - out; st.outline_modulate.a = 0.95 * (1.0 - out)
				var sb = s.sub
				if is_instance_valid(sb):
					var inn2 := clampf((t3 - 0.18) / 0.25, 0.0, 1.0)
					sb.scale = Vector3.ONE * maxf(0.01, inn2)
					sb.global_position = head + Vector3(0, (-0.42 if sb.text.contains("\n") else -0.3) + out * 0.6, 0)
					sb.modulate.a = 1.0 - out; sb.outline_modulate.a = 0.95 * (1.0 - out)
		if el > gather + (2.2 if s.v5 else 1.8):
			_finish(s); shows.remove_at(k)

func _slam(s: Dictionary, c: Vector3) -> void:
	var col: Color = s.color
	Snd.play("lvup_v5" if s.v5 else "lvup_build", -1, 0.0, 0.0)
	FX.sparks(c, Color(1, 1, 1), 16, 6.0)
	FX.sparks(c, col, 22 if s.v5 else 12, 7.0)
	FX.ring(c - Vector3(0, 0.9, 0), col, 1.1 if s.v5 else 0.7)
	if s.v5:
		FX.ring(c - Vector3(0, 0.9, 0), Color(1, 1, 1), 1.6)
		FX.shake(0.45)
		if not _lite: _flash_light(c, col, 9.0, 6.0)
	else:
		FX.shake(0.25)
		if not _lite: _flash_light(c, col, 5.0, 4.0)
	# a white flash sphere at the gun
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.25; sm.height = 0.5; sm.radial_segments = 12; sm.rings = 6
	fl.mesh = sm; fl.material_override = _mat(Color(1, 1, 1))
	preload("res://scripts/level/cele533/cele533.gd").glow(fl, Color(1, 1, 1), true)   # cele533
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var host: Node = Game.main if Game.main else self
	host.add_child(fl); fl.global_position = c
	var tw := fl.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(fl, "scale", Vector3.ONE * (3.2 if s.v5 else 2.2), 0.16)
	tw.parallel().tween_property(fl, "transparency", 1.0, 0.16)
	tw.tween_callback(fl.queue_free)

func _flash_light(c: Vector3, col: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r
	var host: Node = Game.main if Game.main else self
	host.add_child(l); l.global_position = c
	var tw := l.create_tween(); tw.set_ignore_time_scale(true)
	tw.tween_property(l, "light_energy", 0.0, 0.35); tw.tween_callback(l.queue_free)

func _finish(s: Dictionary) -> void:
	for b in s.bits: if is_instance_valid(b.node): b.node.queue_free()
	if is_instance_valid(s.core): s.core.queue_free()
	if is_instance_valid(s.stamp): s.stamp.queue_free()
	if is_instance_valid(s.sub): s.sub.queue_free()
	var m = s.model
	if m != null and is_instance_valid(m) and float(s.base_scale) > 0.0: m.set_meta("scale", float(s.base_scale))
