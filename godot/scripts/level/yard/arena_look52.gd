extends RefCounted
## look52, Crane Bot arena (see look52_kit.gd). Visual only; centred on the crane bridge's final position.
##   - backdrop behind the boss's drop point: furnace glow disc, two gear halos, a proscenium arch on hazard pylons
##   - crane rigging: runway cable festoons, junction boxes with cable drops, reels/cab/pulleys on the bridge
##   - scorch scars with glowing cracks round the drop point and the cover
##   - floor markings: dashed danger ring, cover corner brackets, entry chevrons, a glowing back-edge strip
##   - a warm back-light behind the boss and a cool fill from the gate side

const Kit := preload("res://scripts/level/yard/look52_kit.gd")
const AL := preload("res://scripts/level/yard/arena_look.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")
const S554 := preload("res://scripts/level/stage554/stage554.gd")
const G783 := preload("res://scripts/level/g783/g783.gd")
const G1030 := preload("res://scripts/level/g1030/g1030.gd")
const F668 := preload("res://scripts/level/f668/f668.gd")      # the back corners

static func build(L: Node3D, host: Node3D) -> int:
	var br: Node3D = L.find_child("ArenaBridge", true, false)
	if br == null: return 0
	var c := Vector3(br.global_position.x, 0, br.global_position.z)
	var S := Kit.Batch.new(); var D := Kit.Batch.new()
	_backdrop(c, host, S, D)
	_rigging(c, br, S)
	_scars(c, D)
	_markings(c, S, D)
	var n := D.flush(host, false, 150.0) + S.flush(host, false, 160.0)
	for l in [[Vector3(0, 5.0, -22.0), Color(1, 0.5, 0.18), 2.6, 22.0], [Vector3(-17, 6.5, 2.0), Color(0.45, 0.8, 1.0), 1.1, 20.0]]:
		var o := OmniLight3D.new(); o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.omni_attenuation = 1.2
		o.shadow_enabled = false; o.light_specular = 0.5; o.position = c + l[0]
		o.light_volumetric_fog_energy = 1.5
		host.add_child(o)
	return n

static func _glow_tex() -> Texture2D:
	if Kit._cache.has("glowdisc"): return Kit._cache["glowdisc"]
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5); g.width = 128; g.height = 128
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gr.colors = PackedColorArray([Color(1, 0.62, 0.22, 1), Color(1, 0.4, 0.1, 0.7), Color(0.8, 0.2, 0.05, 0.25), Color(0.5, 0.1, 0.02, 0)])
	g.gradient = gr
	Kit._cache["glowdisc"] = g
	return g

# ------------------------------------------------------------------ backdrop
static func _backdrop(c: Vector3, host: Node3D, S, D) -> void:
	var dk := AL.steel_mat("dark", true)
	var hz := AL.steel_mat("hazard", true)
	var yl := AL.steel_mat("yellow", true)
	# furnace glow behind everything (additive, no depth write issues: it sits behind the balcony)
	D.add("disc", Kit.uquad(), Kit.decal_mat("disc", _glow_tex(), Color(1, 0.8, 0.6, 0.85), true), Kit.face_tf(c + Vector3(0, 11.5, -29.5), Vector3(0, 0, 1), 40.0, 40.0))
	# two gear halos (rings in the XY plane) with teeth, and a molten inner rim
	for hr in [[11.5, 0.5, "dark"], [14.6, 0.32, "steel"]]:
		var tm := TorusMesh.new(); tm.inner_radius = hr[0] - hr[1]; tm.outer_radius = hr[0] + hr[1]; tm.rings = 40; tm.ring_segments = 8
		var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = AL.steel_mat(hr[2], false)
		mi.rotation.x = PI / 2; mi.position = c + Vector3(0, 11.5, -28.6 - (0.0 if hr[0] < 12 else 0.5))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(mi)
	var rim := TorusMesh.new(); rim.inner_radius = 10.7; rim.outer_radius = 10.95; rim.rings = 40; rim.ring_segments = 6
	var rmi := MeshInstance3D.new(); rmi.mesh = rim; rmi.material_override = K.mat("glow_molten"); rmi.rotation.x = PI / 2
	rmi.position = c + Vector3(0, 11.5, -28.4); rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(rmi)
	for i in 28:
		var a := TAU * i / 28.0
		var p := c + Vector3(cos(a) * 12.25, 11.5 + sin(a) * 12.25, -28.6)
		S.add("tooth", Kit.ubox(), dk, Transform3D(Basis(Vector3(0, 0, 1), a) * Basis.from_scale(Vector3(1.1, 0.8, 0.9)), p))
	# the proscenium: hazard pylons at the sides and a yellow arch beam hung with chains
	for sx in [-14.5, 14.5]:
		var px := c + Vector3(sx, 0, -26.5)
		S.add("pylon", Kit.ubox(), dk, Kit.tf(px + Vector3(0, 10.0, 0), Vector3(1.8, 22.0, 1.8)))
		for k in 7: S.add("pyl_haz", Kit.ubox(), hz, Kit.tf(px + Vector3(0, 0.3 + k * 3.2, 0), Vector3(1.92, 0.7, 1.92)))
		S.add("pyl_cap", Kit.ubox(), yl, Kit.tf(px + Vector3(0, 21.2, 0), Vector3(2.3, 0.6, 2.3)))
		S.add("glow_amber", Kit.ubox(), K.mat("glow_amber"), Kit.tf(px + Vector3(-signf(sx) * 0.95, 17.0, 0), Vector3(0.06, 6.0, 0.6)))
		S.add("brace", Kit.ubox(), yl, Kit.beam_tf(px + Vector3(0, 17.0, 0), px + Vector3(-signf(sx) * 3.2, 20.5, 0), 0.25))
	S.add("arch", Kit.ubox(), yl, Kit.tf(c + Vector3(0, 20.6, -26.5), Vector3(31.0, 1.5, 1.6)))
	S.add("arch_haz", Kit.ubox(), hz, Kit.tf(c + Vector3(0, 19.7, -25.65), Vector3(31.0, 0.3, 0.12)))
	S.add("glow_amber", Kit.ubox(), K.mat("glow_amber"), Kit.tf(c + Vector3(0, 19.5, -25.5), Vector3(28.0, 0.08, 0.08)))
	var rng := RandomNumberGenerator.new(); rng.seed = 5252
	for x in [-11.0, -6.0, -1.5, 3.5, 8.0, 12.0]:
		var len_ := rng.randf_range(3.0, 6.5)
		var top := c + Vector3(x, 19.8, -26.4)
		S.add("chain", Kit.ubox(), K.mat("cable"), Kit.tf(top - Vector3(0, len_ * 0.5, 0), Vector3(0.1, len_, 0.1)))
		S.add("hook", Kit.ubox(), yl, Kit.tf(top - Vector3(0, len_ + 0.3, 0), Vector3(0.55, 0.6, 0.45)))
		S.add("hook_t", Kit.ubox(), dk, Kit.tf(top - Vector3(0, len_ + 0.75, 0), Vector3(0.22, 0.4, 0.22)))
	S554.backdrop(c, host, S, AL.steel_mat)

# ------------------------------------------------------------------ crane rigging
static func _rigging(c: Vector3, bridge: Node3D, S) -> void:
	var yl := AL.steel_mat("yellow", true)
	var hz := AL.steel_mat("hazard", true)
	for sx in [-1.0, 1.0]:
		var x: float = c.x + sx * 24.5
		for dx in [-0.5, 0.5]:
			Kit.festoon(S, Vector3(x - sx * (0.9 + dx * 0.5), 12.5, c.z - 18.0), Vector3(x - sx * (0.9 + dx * 0.5), 12.5, c.z + 18.0), 1.1, 0.07, 4.0 if dx > 0 else 0.0, 12)
		for tz in [-18.5, -7.0, 18.5]:
			var tp := Vector3(x - sx * 0.95, 0, c.z + tz)
			S.add("junction", Kit.ubox(), AL.steel_mat("dark", true), Kit.tf(tp + Vector3(0, 1.9, 0), Vector3(0.5, 1.1, 0.8)))
			S.add("junction_hz", Kit.ubox(), hz, Kit.tf(tp + Vector3(-sx * 0.0, 2.55, 0), Vector3(0.54, 0.16, 0.84)))
			S.add("glow_green", Kit.ubox(), K.mat("glow_green"), Kit.tf(tp - Vector3(sx * 0.27, -2.0, 0), Vector3(0.05, 0.14, 0.14)))
			S.add("cable", Kit.ubox(), K.mat("cable"), Kit.tf(tp + Vector3(0, 7.4, 0.15), Vector3(0.07, 9.6, 0.07)))
	var had := bridge.get_child_count()
	# on the moving bridge: cable reels, an operator cab with a lit window, pulley wheels on the trolley
	for sx in [-8.0, 8.0]:
		var reel := K.cy(bridge, Vector3(sx, 0.4, 1.5), 0.9, 0.5, "dark", Vector3(0, 0, PI / 2), 16)
		K.cy(bridge, Vector3(sx, 0.4, 1.5), 0.3, 0.7, "yellow_obj", Vector3(0, 0, PI / 2), 10)
		reel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	K.bx(bridge, Vector3(15.0, -1.6, 0.0), Vector3(2.6, 1.9, 2.2), "red")
	K.bx(bridge, Vector3(15.0, -0.5, 0.0), Vector3(2.8, 0.2, 2.4), "hazard")
	K.bx(bridge, Vector3(13.65, -1.45, 0.0), Vector3(0.06, 0.9, 1.5), "glow_amber")
	K.cy(bridge, Vector3(15.0, -2.8, 0.0), 0.05, 0.5, "cable")
	var tr: Node3D = bridge.get_node_or_null("Trolley")
	var wheels := []
	if tr:
		for sx in [-0.5, 0.5]:
			wheels.append(K.cy(tr, Vector3(sx, -0.5, 1.55), 0.42, 0.14, "dark", Vector3(0, 0, PI / 2), 14))
	S554.rigging(c, bridge.get_children().slice(had), wheels, S, AL.steel_mat)

# ------------------------------------------------------------------ scorch scars with glowing cracks
static func _scars(c: Vector3, D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 6161
	var P := c + Vector3(0, 0, -5)
	var spots := []
	for i in 5:
		var a := rng.randf() * TAU
		spots.append([P + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.5, 8.0), rng.randf_range(3.0, 5.0)])
	for q in [Vector3(-10, 0, 9), Vector3(10, 0, 8), Vector3(-9, 0, -8), Vector3(12, 0, -10), Vector3(-3, 0, 5)]:
		spots.append([c + q + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), rng.randf_range(2.5, 4.0)])
	var i := 0
	for sp in spots:
		var p: Vector3 = sp[0]; var s: float = sp[1]; var yaw := rng.randf() * TAU
		D.add("soot", Kit.uquad(), Kit.decal_mat("soot", Kit.soot_tex(), Color(1, 1, 1, 1)), Kit.floor_tf(p + Vector3(0, 0.03, 0), s * 1.3, s, yaw))
		var v := i % 3
		D.add("crack%d" % v, Kit.uquad(), Kit.decal_mat("crack%d" % v, G1030.tex("crack%d" % v) if G1030.on() else Kit.crack_tex(v), Color(1.4, 0.8, 0.5, 0.9), true), Kit.floor_tf(p + Vector3(0, 0.038, 0), s * 0.95, s * 0.95, yaw))
		i += 1

# ------------------------------------------------------------------ floor markings (flat, no colliders)
static func _markings(c: Vector3, S, D) -> void:
	var P := c + Vector3(0, 0, -5)
	D.add("dring", Kit.uquad(), Kit.decal_mat("dring", Kit.ring_tex(34, 0.04), Color(0.96, 0.78, 0.28, 0.55)), Kit.floor_tf(P + Vector3(0, 0.032, 0), 22.4, 22.4))
	D.add("rring", Kit.uquad(), Kit.decal_mat("rring", Kit.ring_tex(1, 0.035, false), Color(0.9, 0.3, 0.18, 0.45)), Kit.floor_tf(P + Vector3(0, 0.032, 0), 14.0, 14.0))
	D.add("cring", Kit.uquad(), Kit.decal_mat("cring", Kit.ring_tex(16, 0.16), Color(0.96, 0.78, 0.28, 0.4)), Kit.floor_tf(c + Vector3(0, 0.032, G1030.MARK_Z if G1030.on() else 6.0), 5.0, 5.0))
	# corner brackets round the four cover blocks
	var br_m := Kit.flat_mat("bracket", Color(0.95, 0.78, 0.25, 0.7), 0.9, 0.0, true)
	for q in [Vector2(-10, -9), Vector2(10, -9), Vector2(-10, 9), Vector2(10, 9)]:
		if G783.on(): G783.cover(D, c + Vector3(q.x, 0, q.y)); continue
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var cp := c + Vector3(q.x + sx * 2.1, 0.034, q.y + sz * 2.1)
				D.add("bracket", Kit.ubox(), br_m, Kit.tf(cp - Vector3(sx * 0.4, 0, 0), Vector3(0.9, 0.012, 0.15)))
				D.add("bracket", Kit.ubox(), br_m, Kit.tf(cp - Vector3(0, 0, sz * 0.4), Vector3(0.15, 0.012, 0.9)))
	# entry chevrons from the west gate, pointing east into the stage
	for k in 3:
		var x: float = ([-19.45, -14.2, -12.1] if Kit.G745.G814 else [-18.0, -15.6, -13.2])[k]      # g814: a grate fills -18.5 to -15.5
		D.add("chev", Kit.uquad(), Kit.decal_mat("chev", Kit.chevron_tex(), Color(0.96, 0.78, 0.28, 0.75 - k * 0.12)), Kit.floor_tf(c + Vector3(x, 0.034, 0), 1.7, 1.7, -PI / 2))
	# a glowing slag seam along the back edge of the stage
	if G1030.on():
		for x in (F668.SEAM if F668.ON else [[-20.0, 20.0]]): S.add("slag_seam", Kit.ubox(), G1030.seam(), Kit.tf(c + Vector3((x[0] + x[1]) * 0.5, 0.03, -16.45), Vector3(x[1] - x[0], 0.03, 0.18)))
	elif F668.ON:
		for x in F668.SEAM: S.add("glow_molten", Kit.ubox(), K.mat("glow_molten"), Kit.tf(c + Vector3((x[0] + x[1]) * 0.5, 0.03, -16.45), Vector3(x[1] - x[0], 0.03, 0.12)))
	else: S.add("glow_molten", Kit.ubox(), K.mat("glow_molten"), Kit.tf(c + Vector3(0, 0.03, -16.45), Vector3(40.0, 0.03, 0.12)))
