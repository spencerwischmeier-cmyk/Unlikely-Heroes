extends Node
## finds496 (`--no-finds496` = off): a secret spot feels found. The washers' nooks and side ledges paid out (find290, find442,
## finds495) but reaching one was no different from reaching any other floor. Nothing here pays anything: no new find, no save key.
##   LAMP    a small dark signal lamp waits at each spot. When Vesk steps in it catches light and stays lit, so the places he has
##           found can be told from the ones he has not, also from afar. A spot whose washer is in the save starts lit.
##   BREATH  the camera eases back and opens a little for two seconds, and lets go again. The player keeps full control of it.
##           Not with screen shake set to off.
##   SOUND   the lamp's catch, and one low soft chime. No music sting: that is the pickup's (find290).
##   GLANCE  Dodger looks at the lamp, then out at the view: the nearest find not yet taken with a clear line from here, which
##           glints until the player looks that way (at most GLINTS times), or else the place in VIEW.
## The lamp always lights. The rest waits for calm: no fight, bot near, cutscene or line; it is dropped if Vesk leaves first.
## Phones: the lamp glows and there is a glint, no real light. Reduced flashing: the lamp fades up, the glint is slow and soft.
## Dev: `--finds496-test`, `--finds496-fit`, `--finds496-log`.
const M := preload("res://scripts/mats.gd")
const Device := preload("res://scripts/device.gd")
const C94 := preload("res://scripts/level/card94/card94.gd")
const F290 := preload("res://scripts/level/find290/find290.gd")
const F497 := preload("res://scripts/level/finds497/finds497.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-finds496")
static var ON498: bool = not OS.get_cmdline_user_args().has("--no-finds498")      # finds498: lamps right after Continue; nearer cut-off on phones
const PHONE_FAR := 40.0         # m; past this a lamp is under two pixels on a phone

# washer id -> [the lamp's foot, radius Vesk counts as there (m, across), what to look out at when no find is in sight]
const SPOTS := {
	"w1": [Vector3(-73.5, 11.8, -16.5), 4.0, Vector3(8.0, 12.0, -55.0)],            # gull ledge -> the antenna farm
	"w2": [Vector3(76.5, 6.4, -4.87), 4.0, Vector3(88.0, 11.0, -49.5)],             # hanging container -> Grumpy Gull
	"w3": [Vector3(-17.2, 3.6, 115.6), 4.0, Vector3(83.0, 5.0, 41.0)],              # junk shelf -> Old Maggie
	"dw1": [Vector3(138.4, 5.0, 15.18), 4.5, Vector3(118.0, 2.0, 17.0)],            # Depot mezzanine -> the hall below
	"w_gd1": [Vector3(-90.73, 19.0, -43.7), 4.0, Vector3(-24.5, 11.6, -40.0)],      # tree crown -> the cableway
	"w_gd2": [Vector3(-69.21, 14.0, -67.01), 4.0, Vector3(8.0, 12.0, -55.0)],       # tall hive -> the antenna farm
	"yard_w1": [Vector3(-57.57, 4.8, -117.76), 4.0, Vector3(-24.5, 11.6, -40.0)],   # container stack -> the cableway
	"yard_w2": [Vector3(49.72, 0.2, -121.1), 2.2, Vector3.INF],                     # inside the pen cage
	"sec_flue": [Vector3(2.01, 6.3, -23.91), 4.0, Vector3(58.0, 8.0, -34.0)],       # flue roof -> the balloon barge
	"sec_sign": [Vector3(-0.73, 0.0, 62.57), 1.9, Vector3.INF],                     # under the fallen sign: only the slide counts
	"sec_twin": [Vector3(14.6, 4.05, 83.1), 4.0, Vector3(83.0, 5.0, 41.0)],         # the roost -> Old Maggie
	"sec_pop": [Vector3(-43.9, 4.82, 55.6), 4.0, Vector3(83.0, 5.0, 41.0)],         # the pop ledge -> Old Maggie
}
const UP := 1.1                 # m his feet may be off the spot's floor
const WARM := Color(1.0, 0.72, 0.34)
const SIZE := 1.4
const GLOW := 3.2
const LIGHT := 2.4
const FOV := 5.0
const BOOM := 0.55
const BREATH := 2.4             # s
const LOOK_AT := 1.5            # s after the lamp until Dodger looks out
const HOLD := 12.0           # s; later than this it is old news
const FAR := 95.0
const GLINTS := 4
const GLINT_GAP := 2.6

var phone := Device.phone()
var log_on := OS.get_cmdline_user_args().has("--finds496-log") or OS.get_cmdline_user_args().has("--finds496-test")
var spots: Array = []           # { id, pos (the washer), floor, r, lamp, mat, view, lit }
var light: OmniLight3D          # one for all lamps: it stands at the nearest lit one
var light_k := 1.0
var glint: MeshInstance3D
var glint_mat: StandardMaterial3D
var stats := { lit = 0, beat = 0, glint = 0, seen = 0 }
# the beat that is on
var cur := {}
var wait := {}                  # lamp lit, the rest waits for calm
var t := 0.0
var _looked := false
var _target := Vector3.INF
var _glints := 0
var _next := 0.0
var _cam := Vector2.ZERO        # what this adds to the camera now (fov, boom)
var _breathe := false           # nobody else is moving the camera
var _tick := 0.0
var _rq := PhysicsRayQueryParameters3D.new()

func setup(L) -> void:
	_rq.collision_mask = 1
	var metal := _metal_mesh()
	var glass := CylinderMesh.new(); glass.top_radius = 0.075; glass.bottom_radius = 0.09; glass.height = 0.17; glass.radial_segments = 10; glass.rings = 1
	var brass := M.brass()
	for s in L.pickup_spots:
		if not SPOTS.has(s.id): continue
		var d: Array = SPOTS[s.id]
		var lamp := Node3D.new(); lamp.name = "Lamp_" + str(s.id); lamp.position = d[0]; lamp.scale = Vector3.ONE * SIZE; lamp.rotation.y = float(absi(hash(s.id)) % 628) * 0.01
		L.add_child(lamp)
		var a := MeshInstance3D.new(); a.mesh = metal; a.material_override = brass; a.visibility_range_end = 60.0; lamp.add_child(a)
		var g := MeshInstance3D.new(); g.mesh = glass; g.position.y = 0.17; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.3, 0.2, 0.12); m.roughness = 0.25
		m.emission_enabled = true; m.emission = WARM; m.emission_energy_multiplier = 0.0
		g.material_override = m; lamp.add_child(g)
		if phone and ON498: a.visibility_range_end = PHONE_FAR; g.visibility_range_end = PHONE_FAR
		spots.append({ id = s.id, pos = s.pos, floor = (d[0] as Vector3).y, r = d[1], view = d[2], lamp = d[0], mat = m, lit = false })
	if not phone:
		light = OmniLight3D.new(); light.name = "LampLight"; light.omni_range = 4.5; light.light_color = WARM; light.shadow_enabled = false
		light.light_energy = LIGHT; light.visible = false
		L.add_child(light)
	glint = MeshInstance3D.new(); glint.name = "Glint"
	var q := QuadMesh.new(); q.size = Vector2.ONE; glint.mesh = q
	glint_mat = StandardMaterial3D.new(); glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; glint_mat.albedo_texture = C94.soft(); glint_mat.albedo_color = Color(0, 0, 0)
	glint_mat.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on(); glint_mat.disable_fog = true
	glint.material_override = glint_mat; glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; glint.visible = false
	L.add_child(glint)

## a squat deck lamp: foot, two posts, cap, carrying ring (one mesh for all of them)
static func _metal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(r0: float, r1: float, h: float, at: Vector3, seg: int) -> void:
		var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r0; c.height = h; c.radial_segments = seg; c.rings = 1
		st.append_from(c, 0, Transform3D(Basis(), at))
	add.call(0.15, 0.12, 0.08, Vector3(0, 0.04, 0), 12)
	add.call(0.125, 0.05, 0.08, Vector3(0, 0.295, 0), 12)
	for i in 4: add.call(0.012, 0.012, 0.18, Vector3(sin(TAU * i / 4.0) * 0.11, 0.17, cos(TAU * i / 4.0) * 0.11), 5)
	var ring := TorusMesh.new(); ring.inner_radius = 0.055; ring.outer_radius = 0.075; ring.rings = 14; ring.ring_segments = 6
	st.append_from(ring, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.39, 0)))
	return st.commit()

func _ready() -> void:
	for s in spots: if Game.is_collected("washer", s.id): _set_lit(s)

## collectibles.refresh: the save was read after the level was built (Continue), so _ready still saw a blank game (finds498)
static func save_read() -> void:
	if not ON498 or Game.level == null: return
	var me: Node = Game.level.get_node_or_null("Finds496")
	if me: for s in me.spots: if not s.lit and Game.is_collected("washer", s.id): me._set_lit(s)

func _set_lit(s: Dictionary) -> void:
	s.lit = true; (s.mat as StandardMaterial3D).emission_energy_multiplier = GLOW

func _process(dt: float) -> void:
	if not cur.is_empty(): _beat(dt)
	_tick += dt
	if _tick < 0.1: return
	_tick = 0.0
	if Game.main == null or Game.player == null: return
	var p: Vector3 = (Game.player as Node3D).global_position
	if light: _place_light(p)
	if Game.input_locked: return
	if not wait.is_empty():
		if not _at(wait, p): wait = {}
		elif cur.is_empty() and _calm(): _start(wait); wait = {}
	for s in spots:
		if s.lit or not _at(s, p) or not (Game.player as CharacterBody3D).is_on_floor(): continue
		_light_up(s)
		wait = s
		if _calm() and cur.is_empty(): _start(s); wait = {}
		return

func _at(s: Dictionary, p: Vector3) -> bool:
	return Vector2(p.x - s.pos.x, p.z - s.pos.z).length() < s.r and absf(p.y - s.floor) < UP

func _light_up(s: Dictionary) -> void:
	s.lit = true
	stats.lit += 1
	var m: StandardMaterial3D = s.mat
	var tw := create_tween()
	light_k = 0.0
	if light: light.global_position = s.lamp + Vector3(0, 0.6, 0); light.visible = true
	var put := func(k: float) -> void: m.emission_energy_multiplier = GLOW * k; light_k = k; if light: light.light_energy = LIGHT * k
	if Game.reduce_flash: tw.tween_method(put, 0.0, 1.0, 1.0)
	else:          # it catches, dips, and burns up past its level before it settles
		tw.tween_method(put, 0.0, 0.7, 0.10); tw.tween_method(put, 0.7, 0.25, 0.14)
		tw.tween_method(put, 0.25, 1.9, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE); tw.tween_method(put, 1.9, 1.0, 1.3)
	Snd.at("s83_lamp_on", s.lamp, -5.0, 0.04, 0.2)
	if log_on: print("[finds496] lit %s" % s.id)

func _place_light(p: Vector3) -> void:
	if light_k < 1.0: return      # (one is just catching)
	var best := 30.0
	var at := Vector3.INF
	for s in spots:
		if not s.lit: continue
		var d: float = p.distance_to(s.lamp)
		if d < best: best = d; at = s.lamp
	light.visible = at != Vector3.INF
	if light.visible: light.global_position = at + Vector3(0, 0.6, 0)

func _start(s: Dictionary) -> void:
	_cam_off()
	cur = s; t = 0.0; _looked = false; _target = Vector3.INF; _glints = 0; _next = 0.0
	_breathe = Game.shake_scale > 0.0 and Game.cam != null and Game.cam.extra_fov == 0.0 and Game.cam.extra_boom == 0.0   # (an area's own reveal has it)
	stats.beat += 1
	if not F497.just_took(): Snd.play("os_chime", -8.0, 0.0, 0.5, 0.72)      # (he stepped in right onto the washer: its own chime is enough)
	_look(s.lamp + Vector3(0, 0.3, 0), LOOK_AT)
	if log_on: print("[finds496] beat %s" % s.id)

func _beat(dt: float) -> void:
	t += dt
	if Game.main == null or Game.player == null: _end(); return
	if t < BREATH and _breathe: _cam_set(Vector2(FOV, BOOM) * sin(PI * t / BREATH))
	else: _cam_off()
	if Game.input_locked or not _at(cur, (Game.player as Node3D).global_position):
		if t >= BREATH: _end()
		elif _looked: glint.visible = false
		return
	if not _looked and t >= LOOK_AT:
		if not _calm():      # somebody has started to talk: he looks out after it
			if t > HOLD: _end()
			return
		_looked = true; _next = t + 0.5
		_target = _find_in_sight()
		var out: Vector3 = _target if _target != Vector3.INF else cur.view
		if out != Vector3.INF: _look(out, 2.6)
	if not _looked: return
	if _target == Vector3.INF:
		if t >= BREATH: _end()
		return
	_glint(dt)

## a find glints where it lies until the player has looked its way
var _g := -1.0
func _glint(dt: float) -> void:
	var secs := 1.6 if Game.reduce_flash else 0.9
	if _g >= 0.0:
		_g += dt / secs
		if _g >= 1.0:
			_g = -1.0; glint.visible = false
			var cam := get_viewport().get_camera_3d()
			if cam and (-cam.global_basis.z).dot((_target - cam.global_position).normalized()) > 0.94:
				stats.seen += 1
				if log_on: print("[finds496] seen from %s" % cur.id)
				_end(); return
			if _glints >= GLINTS: _end()
			return
		var lens := get_viewport().get_camera_3d()
		var k := sin(PI * _g)
		if lens: glint.global_position = _target.lerp(lens.global_position, 0.35)      # on the clear line but in front of the leaves and cloth round a find
		var d := glint.global_position.distance_to(lens.global_position) if lens else 20.0
		glint.scale = Vector3.ONE * clampf(d * 0.085, 1.0, 7.0) * (0.6 + 0.4 * k)
		glint_mat.albedo_color = Color(1.0, 0.82, 0.42) * (1.2 if Game.reduce_flash else 2.6) * k
	elif t >= _next:
		_g = 0.0; _glints += 1; _next = t + secs + GLINT_GAP
		stats.glint += 1
		glint.global_position = _target; glint.visible = true

func _end() -> void:
	_cam_off(); _g = -1.0; cur = {}
	if glint: glint.visible = false

## the nearest find not yet taken with a clear line from Vesk's head and from where the lens will be once the player looks that way
## (nearer than 9 m he is standing at it; in a tight spot, SPOTS r under 3 m, there is no looking out)
func _find_in_sight() -> Vector3:
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col == null or cur.r < 3.0: return Vector3.INF
	var head: Vector3 = (Game.player as Node3D).global_position + Vector3(0, 1.6, 0)
	var best := FAR
	var at := Vector3.INF
	for it in col.items:
		if not is_instance_valid(it.node): continue
		var p: Vector3 = (it.node as Node3D).global_position
		var d := head.distance_to(p)
		if d < 9.0 or d >= best: continue
		var back := head - p; back.y = 0.0
		if not _clear(head, p) or not _clear(head + back.normalized() * 3.8 + Vector3(0, 0.9, 0), p): continue
		best = d; at = p
	return at

func _clear(a: Vector3, b: Vector3) -> bool:
	_rq.from = a; _rq.to = b - (b - a).normalized() * 0.6
	_rq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	return (Game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(_rq).is_empty()

func _look(p: Vector3, secs: float) -> void:
	var dodger: Node = Game.main.get_node_or_null("Dodger")
	var life = dodger.get("life") if dodger else null
	if life == null or not life._ok(): return
	life.poi = p; life.poi_on = true; life.hold_t = secs
	life.react("curious")

func _cam_off() -> void:
	if _cam != Vector2.ZERO: _cam_set(Vector2.ZERO)

## added on top of what others add (crane_polish does the same). A reveal that sets these to 0 at its end took this share with it.
func _cam_set(want: Vector2) -> void:
	var cam = Game.cam
	if cam == null or not is_instance_valid(cam): _cam = Vector2.ZERO; return
	if _cam != Vector2.ZERO and cam.extra_fov == 0.0 and cam.extra_boom == 0.0: _cam = Vector2.ZERO; return
	cam.extra_fov += want.x - _cam.x; cam.extra_boom += want.y - _cam.y
	_cam = want
	if want == Vector2.ZERO and absf(cam.extra_fov) < 0.001 and absf(cam.extra_boom) < 0.001: cam.extra_fov = 0.0; cam.extra_boom = 0.0

func _calm() -> bool:
	if F290.fight() or Snd.talking() or not Snd.voice_queue.is_empty(): return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs != null and str(cs.get("playing")) != "": return false
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("dead") != true and (b as Node3D).global_position.distance_to(Game.player.global_position) < 30.0: return false
	return true

func _exit_tree() -> void:
	_cam_off()
	if log_on: print("[finds496] ", stats)
