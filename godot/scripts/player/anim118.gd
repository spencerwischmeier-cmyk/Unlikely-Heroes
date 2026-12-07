extends RefCounted
## anim118 (`--no-anim118` = off): Vesk's airborne pose. The old pick played the flat, face-down "fall" dive as
## soon as he was falling, even on a 1.4 m step off a ledge. Now:
## - a short drop or the downward half of a hop keeps an upright, lightly tucked "a118/soft" pose (built once from
##   the first part of his jump clip: knees bent, arms out for balance, a slow breathing sway)
## - only after a real drop (fallen more than DROP_M from the peak, or faster than DROP_V) does it ease over
##   0.45 s into the stronger "fall" dive; it stays in the dive until he lands (no flicker back)
## - the entry into the soft pose is a normal blend from whatever he was doing (run, dash, hook release)
## Visual only: never touches velocity, timers or collision. Hooked from vesk_anim.gd (`pick`), nothing else.

const DROP_M := 2.8      # fallen this far below the peak -> dive
const DROP_V := 13.0     # or falling this fast (m/s)
const SOFT := "a118/soft"
const LIB := "a118"
static var off := OS.get_cmdline_user_args().has("--no-anim118")

var p: CharacterBody3D
var anim: AnimationPlayer
var ok := false
var peak_y := 0.0
var dive := false

func setup(player: CharacterBody3D) -> void:
	if off: return
	p = player; anim = p.anim
	if not anim.has_animation("jump"): return
	var src: Animation = anim.get_animation("jump")
	var a := Animation.new()
	a.length = 1.4; a.loop_mode = Animation.LOOP_LINEAR
	# upright and tucked: the start of the jump clip, drifting to its reaching pose and back (a slow sway)
	var t0 := 0.04; var t1 := 0.2
	for i in src.get_track_count():
		var ty := src.track_get_type(i)
		if ty != Animation.TYPE_POSITION_3D and ty != Animation.TYPE_ROTATION_3D and ty != Animation.TYPE_SCALE_3D: continue
		var k := a.add_track(ty)
		a.track_set_path(k, src.track_get_path(i))
		a.track_set_interpolation_type(k, Animation.INTERPOLATION_LINEAR)
		for tt in [[0.0, t0], [0.7, t1], [1.4, t0]]:
			match ty:
				Animation.TYPE_POSITION_3D: a.position_track_insert_key(k, tt[0], src.position_track_interpolate(i, tt[1]))
				Animation.TYPE_ROTATION_3D: a.rotation_track_insert_key(k, tt[0], src.rotation_track_interpolate(i, tt[1]))
				_: a.scale_track_insert_key(k, tt[0], src.scale_track_interpolate(i, tt[1]))
	var lib := AnimationLibrary.new()
	lib.add_animation("soft", a)
	anim.add_animation_library(LIB, lib)
	peak_y = p.global_position.y
	ok = true

## every frame, before the clip pick: remembers how far he has fallen
func track() -> void:
	if not ok: return
	var y := p.global_position.y
	if p.grounded or p.riding or p.swing_hook != null or p.vault_dur > 0.0:
		peak_y = y; dive = false
	else:
		peak_y = maxf(peak_y, y)

## the clip for a falling frame (vy <= 1, not gliding): the soft pose until it has been a real drop
func pick_air(vy: float, prev_vy: float) -> void:
	if not ok:
		p._play("fall", 0.25 if prev_vy > -2.0 else 0.15)
		return
	var vv: float = p.velocity.y
	if not dive and (peak_y - p.global_position.y > DROP_M or vv < -DROP_V): dive = true
	if dive:
		p._play("fall", 0.45 if p.cur_anim == SOFT else (0.25 if prev_vy > -2.0 else 0.15))
	else:
		p._play(SOFT, 0.18)
