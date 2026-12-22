extends RefCounted
## trav153 swing shot (`--no-trav153` or `--no-trav153-hook` = the old rules). Why the swing shot "doesn't work all the time":
##  1. a press only counted on the frame it was made: with no hook locked on that frame (the camera a moment late,
##     a hook just outside the cone, one frame of flicker between two hooks) the press was simply lost;
##  2. the hook had to lie in the CAMERA'S forward half (dot >= 0.2, +-78 deg): running at a hook while the camera was
##     still swinging round, or sliding sideways past it, found nothing;
##  3. at most 15 m, at least 4 m away and at least 1.5 m above the feet: a hook just inside the dead zone, or a
##     hair beyond reach on the approach, found nothing, with no word of why;
##  4. the nearest-best choice flipped between two hooks of similar score from frame to frame, so the SWING prompt
##     flickered and a press landed on whichever won that frame.
## Now: a press is kept for 0.25 s and fires the moment a hook is in reach; the hook may lie within +-100 deg of the camera,
## of the run direction or of the way Vesk faces (best of the three); reach 17.5 m, from 3 m, 1.2 m above the feet; the
## current hook is held while it stays a fair choice; the targeted ring swells; and a press that finds nothing gives a dull
## rope whiff, a spark and (the first few times) a card saying what is needed. A hook that was freed is skipped.
const Device := preload("res://scripts/device.gd")
const S232 := preload("res://scripts/level/swing232/swing232.gd")
const RANGE := 17.5
const MIN_D := 3.0
const MIN_UP := 1.2
const MIN_FACING := -0.17
const KEEP := 0.8
const BUF := 0.25

static func on() -> bool:
	return _on
static var _on := not OS.get_cmdline_user_args().has("--no-trav153") and not OS.get_cmdline_user_args().has("--no-trav153-hook")      # (o637: read once)

static var buf := 0.0
static var _armed := false
static var _last: Node3D = null
static var _toast_t := -99.0
static var _toasts := 0

## the hook the swing key would use now (player.gd `_find_hook` hands over to this)
static func find(p: CharacterBody3D, level) -> Node3D:
	var look: Vector3 = p.cam.aim_dir(); look.y = 0.0
	look = look.normalized() if look.length() > 0.01 else Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
	var dirs: Array[Vector3] = [look, Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)) ]
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	if hv.length() > 3.0: dirs.append(hv.normalized())
	var best: Node3D = null
	var bs := INF
	var here: Vector3 = p.global_position
	for h in level.hooks:
		if not is_instance_valid(h): continue
		var d: Vector3 = (h as Node3D).global_position - here
		var dist := d.length()
		if dist > RANGE or dist < MIN_D or d.y < MIN_UP or preload("res://scripts/level/s661/s661.gd").too_low(d.y): continue   # s661
		var flat := Vector3(d.x, 0, d.z)
		var facing := -1.0
		if flat.length() < 0.5: facing = 1.0
		else:
			flat = flat.normalized()
			for v in dirs: facing = maxf(facing, flat.dot(v))
		if facing < MIN_FACING or S232.skip(p, level, h): continue
		if not preload("res://scripts/level/prompt291/prompt291.gd").hook_ok(p, h): continue     # prompt291: no ring through a wall or a floor
		var s := dist * (1.7 - facing)
		if h == _last: s *= KEEP
		if s < bs: bs = s; best = h
	best = S232.grace(p, level, best)   # swing232
	_mark(best)
	return best

## the targeted hook's ring swells a little so it reads as "this one"
static func _mark(h: Node3D) -> void:
	if h == _last: return
	if is_instance_valid(_last) and _last.has_meta("ring"):
		var r = _last.get_meta("ring")
		if is_instance_valid(r): (r as Node3D).scale = Vector3.ONE
	_last = h
	if h != null and h.has_meta("ring"):
		var r2 = h.get_meta("ring")
		if is_instance_valid(r2): (r2 as Node3D).scale = Vector3(1.35, 1.35, 1.35)

## true on the frame a (possibly earlier) swing press can be used; player.gd calls it every frame
static func press(p: CharacterBody3D, dt: float) -> bool:
	var pressed := preload("res://scripts/level/input292/input292.gd").pressed("hook")
	if not on(): return pressed
	if pressed:
		S232.press_f = Engine.get_physics_frames()
		buf = BUF if p.swing_hook == null else S232.swing_buf(0.18); _armed = true
	else:
		buf -= dt
	if buf > 0.0 and p.hook_target != null and p.swing_hook == null and S232.fire_ok(p):
		buf = 0.0; _armed = false
		return true
	if _armed and buf <= 0.0:
		_armed = false
		if p.swing_hook == null: miss(p)
	return false

## a press that found no hook within a quarter second
static func miss(p: CharacterBody3D) -> void:
	if Game.input_locked: return
	Snd.play("hook_fire", -13, 0.1, 0.0, 0.55)
	FX.sparks(p.global_position + Vector3(0, 1.3, 0) + Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)) * 0.5, Color(1, 0.8, 0.4), 5, 2.0)
	var now := Time.get_ticks_msec() / 1000.0
	if _toasts < 4 and now - _toast_t > 6.0 and Game.hud != null and Game.hud.has_method("toast"):
		_toast_t = now; _toasts += 1
		var hi: Array = preload("res://scripts/level/i676/i676.gd").too_high(p, p.level, RANGE)   # i676: a ring right over him, but too high to swing on (s661)
		if not hi.is_empty(): Game.hud.toast(hi[0], preload("res://scripts/level/pad498/pad498.gd").words(hi[1] % preload("res://scripts/level/prompt291/prompt291.gd").miss_key(p.using_pad), [preload("res://scripts/level/pad498/pad498.gd").hook_key]), Color(1.0, 0.8, 0.35), 3.0, "up"); return
		Game.hud.toast("NO HOOK IN REACH", preload("res://scripts/level/pad498/pad498.gd").words("Face a glowing hook ring above you, up to %d m away, and press %s." % [int(RANGE) - 2, preload("res://scripts/level/prompt291/prompt291.gd").miss_key(p.using_pad)], [preload("res://scripts/level/pad498/pad498.gd").hook_key]), Color(1.0, 0.8, 0.35), 3.0, "up")
