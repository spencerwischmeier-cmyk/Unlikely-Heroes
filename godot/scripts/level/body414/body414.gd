extends Node
## body414: Vesk's own body in the over-the-shoulder view (PC; phone keeps the old behaviour). `--no-body414` turns it off.
##  1. Close-lens fade: when a wall or a stack pushes the lens in close behind him (lens to chest under FADE_FROM m), the
##     near dither fade player.gd already puts on his materials (_near_fade: 0.45..1.15 m) reaches further out, so his back
##     and jets turn to a soft see-through dither instead of filling the picture (beta 55, the boss at "Jump the jib").
##     Same dither, same materials: no rim, grade or shadow change (it fades by distance from the lens; the sun's shadow
##     view is far off, so his shadow stays, see pop222).
##  2. Gadget lock padlocks (the sky vault's, by the Savings & Loan door) are cam187 camera units: the lens could sit
##     inside the padlock (it has no collider), which filled the picture with a big flat board for a few frames (beta 55).
## Measured and dropped: a shoulder slide while a target sat behind him (covers last ~0.2 s; the slide couldn't arrive in
## time and didn't lower them). See /mnt/project-files/manager/body414/report.md.

static var ON := not OS.get_cmdline_user_args().has("--no-body414")
const Device := preload("res://scripts/device.gd")

const FADE_FROM := 2.1           # lens to chest (m) where the fade starts to reach out
const FADE_FULL := 1.4           # ... and where it reaches furthest (min d - 1.0, max d + 0.5)

var pc := true
var fade_k := 0.0
var _sk: Skeleton3D = null
var _chest := 0
var _mats: Array = []
var _fade_ok := true
var _fmin := 0.45
var _fmax := 1.15
var cost_us := 0
var cost_sum := 0
var cost_frames := 0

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
		var nm := "lock414:" + str(lock.get("id", ""))
		out.append({ ms = ms, box = AABB(), name = nm, key = hash(nm) })
	return out

func _ready() -> void:
	pc = not Device.phone()
	_fade_ok = not OS.get_cmdline_user_args().has("--no-near-fade")

func state() -> String:
	return "f=%.2f" % fade_k

func _process(dt: float) -> void:
	if not pc or not _fade_ok: return
	var pl = Game.player
	var cam := get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null: return
	var c0 := Time.get_ticks_usec()
	if _sk == null or not is_instance_valid(_sk) or not _sk.is_inside_tree(): _bind(pl)
	if _sk == null or _mats.is_empty(): return
	var cw := _sk.global_transform * _sk.get_bone_global_pose(_chest).origin
	var d := cam.global_position.distance_to(cw)
	var k := clampf((FADE_FROM - d) / (FADE_FROM - FADE_FULL), 0.0, 1.0)
	fade_k = lerpf(fade_k, k, 1.0 - exp(-(10.0 if k > fade_k else 4.0) * dt))
	var mn := maxf(0.45, lerpf(0.45, d - 1.0, fade_k))
	var mx := maxf(1.15, lerpf(1.15, d + 0.5, fade_k))
	if absf(mn - _fmin) >= 0.01 or absf(mx - _fmax) >= 0.01:
		_fmin = mn; _fmax = mx
		for m in _mats:
			if is_instance_valid(m):
				(m as StandardMaterial3D).distance_fade_min_distance = mn
				(m as StandardMaterial3D).distance_fade_max_distance = mx
	cost_us = Time.get_ticks_usec() - c0
	cost_sum += cost_us; cost_frames += 1

## his materials that player.gd's _near_fade set to the pixel dither
func _bind(pl: Node) -> void:
	_mats = []
	_sk = pl.find_child("Skeleton3D", true, false) as Skeleton3D
	if _sk == null: return
	_chest = maxi(_sk.find_bone("chest"), 0)
	for mi: MeshInstance3D in _sk.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				_mats.append(m)
