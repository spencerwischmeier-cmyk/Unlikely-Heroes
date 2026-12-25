extends Node3D
## Vesk for cutscenes: models/vesk.glb with its gameplay clips (idle, run, jump, land...) plus the
## cutscene acting clips merged in by art/meshy/build_vesk.py (cs_sit, cs_sit_drink, cs_sit_stand,
## cs_sit_arms, cs_talk, cs_talk2, cs_talk_angry, cs_shrug, cs_facepalm, cs_scratch, cs_wave,
## cs_beckon, cs_listen, cs_stomp, cs_drink, cs_nod, cs_look_around) and (act43, models/vesk_cs_extra.res) cs_talk3, cs_talk_hip,
## cs_talk_raised, cs_hip, cs_no, cs_startle, cs_point, cs_rub, cs_sit_no, cs_chat, cs_wave_big, cs_gesture_gun, cs_sit_lean, cs_sit_answer.
##   play(name)      loop / hold a clip
##   gesture(name)   a one-shot clip, then back to the base clip (falls back quietly if missing)
##   look_target     head and neck turn smoothly toward a node (clamped), head_turn adds a fixed offset
##   talk            0..1 while he speaks: small head nods
##   hold_at         >= 0 freezes the running one-shot clip at that time (set -1 and call play() to let go)
## A procedural sitting pose (`sit` 0..1) is used when the cs_sit clips are missing.

const M := preload("res://scripts/mats.gd")
const Acting := preload("res://scripts/cutscene/acting.gd")   # act43
const HeroPick := preload("res://scripts/hero_pick.gd")
static var CS_ANIMS: String = HeroPick.cs_anims()
static var cs_lib: AnimationLibrary
const CS_EXTRA := "res://models/vesk_cs_extra.res"   # act43: more acting clips (art/act/README in the commit), same cs_ naming
const LOOPS := ["cs_talk3", "cs_talk_hip", "cs_talk_raised", "cs_chat", "idle", "run", "fall", "dash", "glide", "grind", "swing", "cs_sit", "cs_sit_drink", "cs_sit_arms", "cs_listen", "cs_talk", "cs_talk2"]

var ap: AnimationPlayer
var sk: Skeleton3D
var cur := ""
var base := "idle"
var one_shot := false
var sit := 0.0           # 0 standing, 1 seated (procedural fallback)
var slump := 0.0         # lean back in the chair
var head_turn := 0.0     # radians, + looks to his left
var look_target: Node3D
var look_point := Vector3.INF
var talk := 0.0
var mug: Node3D
var hold_at := -1.0      # >= 0: a one-shot clip stops and holds at this time (e.g. a hand raised to look at something)
var t := 0.0
var _yaw := 0.0
var _pitch := 0.0
var act: Acting.VeskLayer   # act43: always-on acting layer (acting.gd); null with --no-act43
var _want_y := 0.0
var _want_p := 0.0
# --- face43 (scripts/cutscene/face_rig.gd): lip sync, blinks, expressions; scenes set `vesk.expression = "deadpan"`
# Vesk model only (its jaw/lip/brow bones); the dome-suit hero uses hface below and gets `expression` as its mood.
var face: FaceRig
var expression := "neutral":
	set(v):
		expression = v
		if face: face.expression = v
		if HeroPick.dome(): mood = EXPR_MOOD.get(v, v)
const EXPR_MOOD := {"neutral": "", "deadpan": "skeptical", "grumpy": "angry", "annoyed": "angry", "smug": "happy"}
# --- /face43
## dome-suit hero only (chars/hero_face.gd): eyes and brows. `mood` sticks once a scene sets it ("" = follow the
## clip: stomp/angry talk = angry, facepalm = tired, shrug = skeptical, scratch/look around = worried,
## wave/nod/drink = happy). Eyes look where the head looks.
var hface: Node3D
var mood := ""
const CLIP_MOOD := {"cs_stomp": "angry", "cs_talk_angry": "angry", "cs_facepalm": "tired", "cs_shrug": "skeptical",
	"cs_scratch": "worried", "cs_look_around": "surprised", "cs_wave": "happy", "cs_nod": "happy", "cs_drink": "happy",
	"cs_sit_drink": "happy", "hurt": "hurt", "melee": "angry"}

func _ready() -> void:
	var m: Node3D = load(HeroPick.model()).instantiate()
	add_child(m)
	_shadows(m)
	if HeroPick.dome():
		(func():
			preload("res://scripts/chars/hero_dome_fx.gd").attach(m)
			hface = preload("res://scripts/chars/hero_face.gd").attach(m)).call_deferred()
	ap = m.find_child("AnimationPlayer", true, false)
	sk = m.find_child("Skeleton3D", true, false)
	if ap:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_add_cs_clips()
		for n in LOOPS:
			if has(n): ap.get_animation(_res(n)).loop_mode = Animation.LOOP_LINEAR
		play("idle")
	if Acting.enabled and sk: act = Acting.VeskLayer.new(self)   # act43
	# --- face43
	if sk and FaceRig.ENABLED and not HeroPick.dome():
		face = FaceRig.new(); add_child(face)
		if not face.setup(sk): face.queue_free(); face = null
		else: face.expression = expression
	# --- /face43

## The acting clips live in their own animation-only GLB (same armature and bone names as vesk.glb).
func _add_cs_clips() -> void:
	clips()
	if cs_lib and not ap.has_animation_library("cs"): ap.add_animation_library("cs", cs_lib)

## o1121: static, so that they can be made before the first Vesk of a scene is; true once all are there. `us`: go on in a
## later call once that long has passed (0 = all at once)
static var _made: AnimationLibrary
static var _to_copy: Array = []      # [name, clip]
static func clips(us := 0) -> bool:
	if cs_lib != null or not ResourceLoader.exists(CS_ANIMS): return true
	var t0 := Time.get_ticks_usec()
	if _made == null:
		_made = AnimationLibrary.new(); _to_copy.clear()
		var s: Node = load(CS_ANIMS).instantiate()
		var src := s.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if src:
			for n in src.get_animation_list(): _to_copy.append([n, src.get_animation(n)])
		if src and ResourceLoader.exists(CS_EXTRA):   # act43
			var ex := load(CS_EXTRA) as AnimationLibrary
			for n in ex.get_animation_list(): _to_copy.append([n, ex.get_animation(n)])
		var none := src == null
		s.free()     # (a freed src would equal null from here on)
		if none: _made = null; return true
	while not _to_copy.is_empty():
		if us > 0 and Time.get_ticks_usec() - t0 > us: return false
		var c: Array = _to_copy.pop_front()
		_made.add_animation(c[0], (c[1] as Animation).duplicate())
	cs_lib = _made; _made = null
	return true

func _res(n: String) -> String:
	if ap.has_animation(n): return n
	return "cs/" + n

func _shadows(n: Node) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children(): _shadows(c)

func has(n: String) -> bool:
	return ap != null and (ap.has_animation(n) or ap.has_animation("cs/" + n))

## Seated with real clips when they exist (no procedural fold needed).
func can_sit() -> bool:
	return has("cs_sit")

func play(n: String, blend := 0.2, spd := 1.0) -> void:
	if not has(n): return
	if act: act.on_clip(n)   # act43
	ap.speed_scale = spd
	base = n; one_shot = false
	if n != cur:
		cur = n; ap.play(_res(n), blend)

## One-shot acting clip; returns its length (0 if missing). `then` sets the clip to return to.
func gesture(n: String, blend := 0.25, then := "", spd := 1.0) -> float:
	if not has(n): return 0.0
	if then != "": base = then
	ap.speed_scale = spd
	cur = n; one_shot = true
	ap.play(_res(n), blend)
	ap.seek(0.0, false)
	return ap.get_animation(_res(n)).length / spd

## act43: a wind-up before a big move (lean + crouch for `dur` s, then released); call it, wait `dur`, then play the move.
func anticipate(dur := 0.25, amp := 1.0) -> void:
	if act: act.anticipate(dur, amp)

## act43: a landing / startle (damped dip and heavier breathing).
func impact(amp := 0.5) -> void:
	if act: act.impact(amp)

## A coffee mug in his hands (on the blaster grip bone).
func hold_mug(on: bool) -> void:
	if on and mug == null and sk:
		var ba := BoneAttachment3D.new(); ba.bone_name = "gun"; sk.add_child(ba)
		mug = Node3D.new(); ba.add_child(mug)
		var ks: float = sk.global_transform.basis.get_scale().x
		if ks > 0.0 and ks < 0.5: mug.scale = Vector3.ONE * (global_transform.basis.get_scale().x / ks)   # cm-scale rigs (dome hero)
		var c := CylinderMesh.new(); c.top_radius = 0.06; c.bottom_radius = 0.055; c.height = 0.12
		var mi := MeshInstance3D.new(); mi.mesh = c; mi.material_override = M.std(Color(0.95, 0.55, 0.2), 0.0, 0.4); mug.add_child(mi)
		var h := TorusMesh.new(); h.inner_radius = 0.025; h.outer_radius = 0.045
		var hi := MeshInstance3D.new(); hi.mesh = h; hi.rotation.z = PI / 2; hi.position = Vector3(0.065, 0, 0)
		hi.material_override = mi.material_override; mug.add_child(hi)
		var top := CylinderMesh.new(); top.top_radius = 0.052; top.bottom_radius = 0.052; top.height = 0.005
		var ti := MeshInstance3D.new(); ti.mesh = top; ti.position.y = 0.05; ti.material_override = M.std(Color(0.22, 0.12, 0.06), 0.0, 0.2); mug.add_child(ti)
		mug.position = Vector3(0, 0.02, 0.02)
	if mug: mug.get_parent().visible = on

func _process(dt: float) -> void:
	t += dt
	if ap:
		if one_shot and ap.current_animation == _res(cur) and ap.current_animation_position >= ap.current_animation_length - 0.3:
			one_shot = false; cur = base; ap.speed_scale = 1.0; ap.play(_res(base), 0.3)
		# every procedural offset below (sit fold, head look, act43 body layer, face43) is applied on top of the clip's
		# pose; bones a clip doesn't key would otherwise keep last frame's offsets and they'd pile up every frame
		# (Vesk slowly twisting round in his chair). Back to rest first, then the clip poses what it keys.
		if sk: sk.reset_bone_poses()
		ap.advance(dt)
		if hold_at >= 0.0 and one_shot and ap.current_animation_position > hold_at: ap.seek(hold_at, true)
	if sk == null: return
	if sit > 0.001: _sit_pose()
	if act: act.body(dt)   # act43: breathing, weight shifts, beats on stressed words (before the head look)
	# head look (neck 40%, head 60%), plus talking nods
	var want_y := 0.0
	var want_p := 0.0
	var tp := look_point
	if is_instance_valid(look_target): tp = look_target.global_position
	var hb := sk.find_bone("head")
	if tp != Vector3.INF and hb >= 0:
		var hp := sk.global_transform * sk.get_bone_global_pose(hb).origin
		var d := sk.global_transform.basis.inverse() * (tp - hp)
		want_y = clampf(atan2(d.x, d.z), -1.15, 1.15)
		want_p = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.45)
	_want_y = want_y; _want_p = want_p   # act43
	var k := 1.0 - exp(-6.0 * dt)
	_yaw = lerpf(_yaw, want_y + head_turn, k)
	_pitch = lerpf(_pitch, want_p, k)
	var nod := talk * (sin(t * 6.5) * 0.045 + sin(t * 2.7) * 0.03) * (0.35 if act else 1.0)
	if hface:
		hface.set("talk", talk)
		hface.set("mood", mood if mood != "" else CLIP_MOOD.get(cur, "neutral"))
		hface.set("look", Vector2(clampf((want_y - _yaw) * 1.5, -1, 1), clampf((want_p - _pitch) * 1.5, -1, 1)))
	if absf(_yaw) > 0.001 or absf(_pitch) > 0.001 or absf(nod) > 0.001:
		_rot_global("neck", Vector3.UP, _yaw * 0.4)
		_rot_global("head", Vector3.UP, _yaw * 0.6)
		_rot_global("neck", Vector3.RIGHT, -_pitch * 0.4)
		_rot_global("head", Vector3.RIGHT, -_pitch * 0.6 + nod)
	if act: act.head(dt, _want_y, _want_p)   # act43: lead + overshoot, nods, tilts, drift (on top of the look above)
	if face: face.update(dt)   # face43

## Rotate a bone about a model-space axis through its head (after the animation has posed it).
func _rot_global(bone: String, axis: Vector3, ang: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0: return
	var p := sk.get_bone_parent(i)
	var pg: Basis = sk.get_bone_global_pose(p).basis if p >= 0 else Basis()
	var l := Basis(sk.get_bone_pose_rotation(i))
	sk.set_bone_pose_rotation(i, (pg.inverse() * Basis(axis, ang) * pg * l).get_rotation_quaternion())

func _sit_pose() -> void:
	var pel := sk.find_bone("pelvis")
	if pel < 0: return
	var pg: Basis = sk.get_bone_global_pose(pel).basis
	for side in [".L", ".R"]:
		var th := sk.find_bone("thigh" + side)
		var sh := sk.find_bone("shin" + side)
		if th < 0 or sh < 0: continue
		var spread := 0.12 * sit * (1.0 if side == ".L" else -1.0)
		var rt := Basis(Vector3.UP, spread) * Basis(Vector3.RIGHT, -1.5 * sit)
		var lt := Basis(sk.get_bone_pose_rotation(th))
		sk.set_bone_pose_rotation(th, (pg.inverse() * rt * pg * lt).get_rotation_quaternion())
		var tg := rt * pg * lt
		var rs := Basis(Vector3.RIGHT, 1.45 * sit)
		var ls := Basis(sk.get_bone_pose_rotation(sh))
		sk.set_bone_pose_rotation(sh, (tg.inverse() * rs * tg * ls).get_rotation_quaternion())
	if slump > 0.001: _rot_global("spine", Vector3.RIGHT, -0.22 * slump)
