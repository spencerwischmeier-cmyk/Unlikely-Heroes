extends Node3D
## The dome-suit pilot's face (2026-12-07): 3D eyeballs, fur lids and big white brows over the painted face
## (the painted brows were removed from the texture). There is no mouth (the rebreather covers it), so all
## the acting is eyes, lids, brows, head and body. The iris colour never changes: eye colour is not used for
## emotion in this game.
##   mood       "neutral", "angry", "worried", "surprised", "happy", "hurt", "focused", "tired", "skeptical"
##   look       -1..1 (x right, y up) where the pupils point; look_at_world() sets it from a world point
##   talk       0..1 while speaking: brows bob with the voice
##   blink()    one blink now (they also blink on their own every 2-5 s)
## HeroFace.attach(model_root) adds it on the head bone; positions are model space (unscaled glb, +Z forward).
## `--no-hero-face` to compare with the painted eyes.

const EYE_SH := preload("res://scripts/chars/hero_eye.gdshader")
const LID_SH := preload("res://scripts/chars/hero_lid.gdshader")
const EYE_C := [Vector3(-0.074, 1.3775, 0.326), Vector3(0.0715, 1.3775, 0.326)]   # eyeball centres (behind the painted whites)
const EYE_R := Vector3(0.05, 0.039, 0.027)
const BROW_C := [Vector3(-0.094, 1.452, 0.376), Vector3(0.094, 1.452, 0.376)]   # in front of the fur brow ridges
const FUR := Color(0.36, 0.44, 0.53)

# per mood: brow lift (m), brow inner raise (radians, + = worried), upper lid (0 open..1 shut), lower lid (0..1),
# lid tilt (+ = angry inner-corner down), pupil size
const MOODS := {
	"neutral":   [0.0, 0.0, 0.2, 0.0, 0.0, 0.42],
	"angry":     [-0.012, -0.32, 0.38, 0.12, 0.45, 0.38],
	"focused":   [-0.006, -0.12, 0.3, 0.1, 0.18, 0.4],
	"worried":   [0.006, 0.36, 0.12, 0.0, -0.3, 0.46],
	"surprised": [0.02, 0.1, 0.0, 0.0, 0.0, 0.32],
	"happy":     [0.01, 0.06, 0.18, 0.45, 0.0, 0.46],
	"hurt":      [-0.008, 0.25, 0.62, 0.35, 0.2, 0.36],
	"tired":     [-0.004, 0.08, 0.55, 0.05, -0.1, 0.44],
	"skeptical": [0.0, 0.0, 0.32, 0.12, 0.1, 0.42],   # plus one brow up (see _process)
}

var mood := "neutral"
var look := Vector2.ZERO
var talk := 0.0
var _cur: Array = MOODS["neutral"].duplicate()
var _look := Vector2.ZERO
var _blink := 0.0
var _next_blink := 2.0
var _glance := Vector2.ZERO
var _next_glance := 1.5
var _t := 0.0
var eyes: Array[ShaderMaterial] = []
var lids: Array[ShaderMaterial] = []
var brows: Array[Node3D] = []

static func attach(model: Node3D) -> Node3D:
	if OS.get_cmdline_user_args().has("--no-hero-face"): return null
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null or sk.find_bone("head") < 0: return null
	var ba := BoneAttachment3D.new(); ba.bone_name = "head"; sk.add_child(ba)
	var f: Node3D = load("res://scripts/chars/hero_face.gd").new()
	f.name = "HeroFace"; ba.add_child(f)
	# the face node sits at the model origin in the rest pose, so its children use model-space positions
	f.transform = (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("head"))).affine_inverse() * model.global_transform
	var ws := f.global_transform.basis.get_scale(); var want := model.global_transform.basis.get_scale()
	f.scale = f.scale * Vector3(want.x / ws.x, want.y / ws.y, want.z / ws.z)
	return f

func _ready() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var e := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 32; sm.rings = 16
		e.mesh = sm; e.scale = EYE_R; e.position = EYE_C[i]
		var em := ShaderMaterial.new(); em.shader = EYE_SH; e.material_override = em; eyes.append(em)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e)
		var l := MeshInstance3D.new(); l.mesh = sm; l.scale = EYE_R * 1.07; l.position = EYE_C[i] + Vector3(0, 0, 0.001)
		var lm := ShaderMaterial.new(); lm.shader = LID_SH; lm.set_shader_parameter("side", side); lm.set_shader_parameter("fur", FUR)
		l.material_override = lm; lids.append(lm); l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(l)
		var b := Node3D.new(); b.position = BROW_C[i]; add_child(b); brows.append(b)
		var bm := MeshInstance3D.new(); bm.mesh = _brow_mesh(side); b.add_child(bm)
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.9, 0.9, 0.88); mat.roughness = 1.0
		mat.vertex_color_use_as_albedo = true
		mat.rim_enabled = true; mat.rim = 0.4; mat.rim_tint = 0.3
		bm.material_override = mat; bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A fluffy brow: a tapered tube that hugs the forehead curve, thick at the inner end, with a few tufts on top.
func _brow_mesh(side: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10; var ring := 10
	var pts: Array[Vector3] = []
	for k in n + 1:
		var u := float(k) / n            # 0 inner .. 1 outer
		var x := lerpf(-0.07, 0.072, u) * side
		var y := 0.012 * sin(u * PI) - 0.006 * u + 0.004 * sin(u * 23.0) * (1.0 - u)
		var z := -0.035 * u * u
		pts.append(Vector3(x, y, z))
	for k in n + 1:
		var u := float(k) / n
		var th := lerpf(0.027, 0.013, u) * (1.0 + 0.12 * sin(u * 31.0))
		var dp := lerpf(0.026, 0.013, u)
		for j in ring + 1:
			var a := TAU * j / ring
			var p := pts[k] + Vector3(0, sin(a) * th, cos(a) * dp)
			st.set_normal(Vector3(0, sin(a), cos(a)).normalized())
			# soft shading baked in: lit on top, shadowed underneath, tufts slightly darker toward the outer end
			var sh := 0.62 + 0.38 * (0.5 + 0.5 * sin(a)) * (0.85 + 0.15 * cos(a))
			sh *= 1.0 - 0.12 * u + 0.05 * sin(u * 40.0 + a * 3.0)
			st.set_color(Color(sh, sh, sh * 1.02))
			st.add_vertex(p)
	for k in n:
		for j in ring:
			var a := k * (ring + 1) + j; var b := a + ring + 1
			if side > 0: st.add_index(a); st.add_index(b); st.add_index(a + 1); st.add_index(a + 1); st.add_index(b); st.add_index(b + 1)
			else: st.add_index(a); st.add_index(a + 1); st.add_index(b); st.add_index(a + 1); st.add_index(b + 1); st.add_index(b)
	return st.commit()

func blink() -> void:
	_blink = 1.0

## Points the pupils at a world position (clamped), e.g. the aim point or the camera.
func look_at_world(p: Vector3) -> void:
	var c := global_transform * ((EYE_C[0] + EYE_C[1]) * 0.5)
	var d := global_transform.basis.inverse() * (p - c)
	if d.z <= 0.01: look = Vector2(signf(d.x), 0.0); return
	look = Vector2(clampf(atan2(d.x, d.z) / 0.9, -1, 1), clampf(atan2(d.y, Vector2(d.x, d.z).length()) / 0.7, -1, 1))

func _process(dt: float) -> void:
	_t += dt
	var want: Array = MOODS.get(mood, MOODS["neutral"])
	var k := 1.0 - exp(-10.0 * dt)
	for i in _cur.size(): _cur[i] = lerpf(_cur[i], want[i], k)
	# blinks and little glances keep the face alive
	_next_blink -= dt
	if _next_blink <= 0.0:
		_blink = 1.0; _next_blink = randf_range(2.0, 5.0) * (0.6 if mood == "worried" else 1.0)
	_blink = maxf(0.0, _blink - dt * 7.0)
	var bl := sin(_blink * PI) if _blink > 0.0 else 0.0
	_next_glance -= dt
	if _next_glance <= 0.0:
		_glance = Vector2(randf_range(-0.25, 0.25), randf_range(-0.12, 0.12)) if randf() < 0.6 else Vector2.ZERO
		_next_glance = randf_range(0.8, 2.6)
	_look = _look.lerp((look + _glance).clamp(Vector2(-1, -1), Vector2(1, 1)), 1.0 - exp(-18.0 * dt))
	var up: float = clampf(lerpf(_cur[2], 1.0, bl), 0.0, 1.0)
	var lo: float = _cur[3]
	for i in 2:
		eyes[i].set_shader_parameter("look", _look)
		eyes[i].set_shader_parameter("pupil", _cur[5])
		# upper edge from 0.85 (wide) to -0.12 (shut); lower edge from -0.85 to -0.1
		var tilt: float = _cur[4]
		lids[i].set_shader_parameter("up_edge", lerpf(0.85, -0.12, up) - absf(tilt) * 0.05)
		lids[i].set_shader_parameter("lo_edge", lerpf(-0.85, -0.12, lo))
		lids[i].set_shader_parameter("tilt", -tilt)
		var side := -1.0 if i == 0 else 1.0
		var b := brows[i]
		var lift: float = _cur[0] + talk * (sin(_t * 9.0) * 0.003 + sin(_t * 4.3) * 0.004) - bl * 0.003
		if mood == "skeptical" and i == 1: lift += 0.014
		b.position = BROW_C[i] + Vector3(0, lift, 0)
		# inner raise: rotate about the brow's outer end so the inner end goes up (+) or down (-)
		b.rotation = Vector3(0, 0, -side * _cur[1] * 0.55)
