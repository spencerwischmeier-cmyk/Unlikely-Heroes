extends Node
## body414: Vesk's own body never hides what the player is aiming at, or the bot about to shoot him (PC; phone keeps
## the old behaviour). `--no-body414` turns it off.
##  1. Shoulder nudge: while the target near the crosshair, or a bot winding up a shot, sits behind Vesk's body on
##     screen, the over-the-shoulder offset slides up to NUDGE m (away from the covered side), holds HOLD s after it is
##     clear, then eases back. camera_rig reads it through to() (one line, where it eases `shoulder`).
##  2. Close-camera fade: when a wall or stack pushes the lens in close behind him (lens to chest under FADE_FROM m),
##     the near dither fade player.gd already puts on his materials (_near_fade, 0.45..1.15 m) reaches further out, so
##     his back turns to a soft see-through dither instead of filling the frame. Same dither, same materials: no rim,
##     grade or shadow change (a fade-in by distance from the lens; the sun's shadow view is far, so it keeps his
##     shadow, see pop222).
##  3. Gadget lock padlocks (the sky vault's, by the Savings & Loan door) are cam187 camera units: the rig's lens could
##     sit inside the padlock (no collider), which filled the picture with a big flat board for a few frames (beta 55).
## His body on screen is a few discs on his bones (pelvis, spine, chest + pack, dome, arms, gun, legs), 10 times a second.

static var ON := not OS.get_cmdline_user_args().has("--no-body414")
static var nudge := 0.0          # extra shoulder offset (m), + = Vesk further right of the crosshair
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const Device := preload("res://scripts/device.gd")

const NUDGE := 0.35
const HOLD := 0.8
const NEAR := 2.5                # targets nearer him than this are beside him, not behind him
const COVER := 4                 # of 9 sample points on the target behind his body
const AIM_DEG := 8.0             # "the target": the bot nearest the crosshair within this
const FADE_NO_NUDGE := 0.3       # lens pushed in close: the fade shows the target, no slide
const FADE_FROM := 2.1           # lens to chest (m) where the fade starts to reach out
const FADE_FULL := 1.4
const SHOULDER_MIN := 0.6        # never slide him onto the crosshair
const SHOULDER_MAX := 1.35

# bone -> disc radius (in the rig's own units: the skeleton is in cm, the radius scales with it)
const DISCS := {"pelvis": 26.0, "spine": 30.0, "chest": 36.0, "head": 33.0, "mixamorig_LeftArm": 13.0,
	"mixamorig_RightArm": 13.0, "mixamorig_LeftForeArm": 11.0, "mixamorig_RightForeArm": 11.0,
	"mixamorig_LeftHand": 10.0, "mixamorig_RightHand": 10.0, "gun": 13.0, "thigh.L": 14.0, "thigh.R": 14.0,
	"shin.L": 12.0, "shin.R": 12.0, "foot.L": 10.0, "foot.R": 10.0}

var pc := true
var tick := 0.0
var want := 0.0                  # the nudge being eased to
var held := 0.0
var covered := false
var fade_k := 0.0
var _sk: Skeleton3D = null
var _bones: PackedInt32Array = []
var _rad: PackedFloat32Array = []
var _head_end := -1
var _head := -1
var _chest := -1
var _mats: Array = []
var _hero: Node = null
var _fade_ok := true
var _fmin := 0.45
var _fmax := 1.15
var cost_us := 0
var cost_sum := 0
var cost_frames := 0

## camera_rig: the shoulder offset to ease toward, given its own (0.95 aiming / 0.55 not)
static func to(base: float) -> float:
	if nudge == 0.0: return base
	return clampf(base + nudge, minf(base, SHOULDER_MIN), maxf(base, SHOULDER_MAX))

## cam187._refresh adds these: each gadget lock's padlock as a unit it can hide while the lens is in or right at it
static func units(L: Node) -> Array:
	if not ON or L == null: return []
	var out: Array = []
	for lock in preload("res://scripts/level/gadget_locks.gd").list(L):
		var pad = lock.get("pad")
		if pad == null or not is_instance_valid(pad) or not (pad as Node).is_inside_tree(): continue
		var ms: Array = []
		if pad is MeshInstance3D: ms.append(pad)
		for m in (pad as Node).find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null: ms.append(m)
		if ms.is_empty(): continue
		out.append({ ms = ms, box = AABB(), name = "lock414:" + str(lock.get("id", "")), key = hash("lock414:" + str(lock.get("id", ""))) })
	return out

func _ready() -> void:
	process_priority = -5          # before the camera rig eases toward to()
	pc = not Device.phone()
	_fade_ok = not OS.get_cmdline_user_args().has("--no-near-fade")
	nudge = 0.0

func _exit_tree() -> void:
	nudge = 0.0

func state() -> String:
	return "n=%+.2f%s f=%.2f" % [nudge, "*" if covered else "", fade_k]

func _process(dt: float) -> void:
	if not pc: return
	var pl = Game.player
	var cam := get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null:
		nudge = 0.0; return
	var c0 := Time.get_ticks_usec()
	if _sk == null or not is_instance_valid(_sk) or not _sk.is_inside_tree(): _bind(pl)
	if _sk == null: return
	tick += dt
	if tick >= 0.1:
		tick = 0.0
		covered = not Game.input_locked and fade_k < FADE_NO_NUDGE and V176.fight_on() and _covered(pl, cam)
	if covered: held = HOLD
	else:
		held = maxf(held - dt, 0.0)
		if held <= 0.0: want = 0.0
	nudge = lerpf(nudge, want, 1.0 - exp(-4.0 * dt))
	if absf(nudge) < 0.002 and want == 0.0: nudge = 0.0
	_fade(cam)
	cost_us = Time.get_ticks_usec() - c0
	cost_sum += cost_us; cost_frames += 1

func bind(pl: Node) -> void: _bind(pl)
func _bind(pl: Node) -> void:
	_sk = pl.find_child("Skeleton3D", true, false) as Skeleton3D
	_bones = []; _rad = []; _mats = []
	if _sk == null: return
	for n in DISCS:
		var i := _sk.find_bone(n)
		if i >= 0: _bones.append(i); _rad.append(DISCS[n])
	_head_end = _sk.find_bone("head_end")
	_head = _sk.find_bone("head"); _chest = _sk.find_bone("chest")
	_hero = pl
	for mi: MeshInstance3D in _sk.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				_mats.append(m)

## Is the target near the crosshair, or a bot winding up a shot, behind his body on screen?
var _discs: Array[Vector4] = []   # his body on screen: x, y, radius px, depth
var _mid_x := 0.0
var _vf := 1.0
var _ci := Basis()
var _co := Vector3.ZERO
const VS := Vector2(1600, 900)    # a 16:9 screen (headless windows are square)

## Put his discs on screen for this camera.
func discs_now(cam: Camera3D) -> void:
	_vf = VS.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	_ci = cam.global_transform.basis.orthonormalized().transposed()
	_co = cam.global_position
	_discs.clear()
	var base := _sk.global_transform
	var sc := base.basis.get_scale().x
	for j in _bones.size():
		var b := _bones[j]
		var w := base * _sk.get_bone_global_pose(b).origin
		if b == _head and _head_end >= 0:
			w = w.lerp(base * _sk.get_bone_global_pose(_head_end).origin, 0.5)
		var l := _ci * (w - _co)
		var z := -l.z
		if z <= 0.05: continue
		if w.distance_to(_co) < (_fmin + _fmax) * 0.5: continue   # see-through in the near dither
		_discs.append(Vector4(VS.x * 0.5 + l.x / z * _vf, VS.y * 0.5 - l.y / z * _vf, _rad[j] * sc / z * _vf, z))
		if b == _chest: _mid_x = VS.x * 0.5 + l.x / z * _vf

## How many of 9 points spread over bot b's drawn middle sit behind his body (-1: behind the lens)
func count(b: Node3D) -> int:
	var bc: Vector3 = b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.6, 0)
	var l := _ci * (bc - _co)
	var z := -l.z
	if z <= 0.1: return -1
	var p := Vector2(VS.x * 0.5 + l.x / z * _vf, VS.y * 0.5 - l.y / z * _vf)
	_last_x = p.x
	var r := _size(b) / z * _vf
	var n := 0
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var s := p + Vector2(dx, dy) * r * 0.6
			for d in _discs:
				if d.w < z and Vector2(d.x, d.y).distance_to(s) < d.z: n += 1; break
	return n
var _last_x := 0.0

## Is the target near the crosshair, or a bot winding up a shot, behind his body on screen?
func _covered(pl, cam: Camera3D) -> bool:
	discs_now(cam)
	if _discs.is_empty(): return false
	var fwd := -cam.global_transform.basis.z
	var combat = Game.combat
	var tgt: Node3D = null; var tbest := deg_to_rad(AIM_DEG)
	var hits := []
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") == true or not b.is_inside_tree(): continue
		var bc: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var to := bc - _co
		if to.length() > 45.0: continue
		var a := fwd.angle_to(to)
		var aiming: bool = combat != null and is_instance_valid(combat) and combat.has_method("is_aiming") and combat.is_aiming(b)
		if a < tbest: tbest = a; tgt = b
		if aiming and a < deg_to_rad(40.0): hits.append(b)
	if tgt and not hits.has(tgt): hits.append(tgt)
	for b in hits:
		if (b as Node3D).global_position.distance_to(pl.global_position) < NEAR: continue   # at his feet: no slide shows it
		if count(b) >= COVER:
			# slide him away from the side the target is on (behind his left half: further right; right half: back
			# toward the middle, never past SHOULDER_MIN)
			want = NUDGE if _last_x <= _mid_x else -NUDGE
			return true
	return false

var _sizes := {}
## a bot's drawn half-size (m), from its meshes' boxes the first time it is seen
func _size(b: Node) -> float:
	var id := b.get_instance_id()
	if _sizes.has(id): return _sizes[id]
	var bb := AABB(); var any := false
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree(): continue
		var g := m.global_transform * m.get_aabb()
		bb = g if not any else bb.merge(g); any = true
	var r := clampf(maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) * 0.5, 0.3, 1.5) if any else 0.5
	if _sizes.size() > 200: _sizes.clear()
	_sizes[id] = r
	return r

## The near dither reaches out while the lens is pushed in close behind him.
func _fade(cam: Camera3D) -> void:
	if not _fade_ok or _mats.is_empty(): return
	var ch := _sk.find_bone("chest")
	var cw := _sk.global_transform * _sk.get_bone_global_pose(maxi(ch, 0)).origin
	var d := cam.global_position.distance_to(cw)
	var k := clampf((FADE_FROM - d) / (FADE_FROM - FADE_FULL), 0.0, 1.0)
	fade_k = lerpf(fade_k, k, 1.0 - exp(-(10.0 if k > fade_k else 4.0) * get_process_delta_time()))
	var mn := maxf(0.45, lerpf(0.45, d - 1.0, fade_k))
	var mx := maxf(1.15, lerpf(1.15, d + 0.5, fade_k))
	if absf(mn - _fmin) < 0.01 and absf(mx - _fmax) < 0.01: return
	_fmin = mn; _fmax = mx
	for m in _mats:
		if is_instance_valid(m):
			(m as StandardMaterial3D).distance_fade_min_distance = mn
			(m as StandardMaterial3D).distance_fade_max_distance = mx
