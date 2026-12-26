extends CharacterBody3D
const VI441 := preload("res://scripts/level/vidle441/vidle441.gd")
const F1157 := preload("res://scripts/level/f1157/f1157.gd")
const F1160 := preload("res://scripts/level/f1160/f1160.gd")
const S497 := preload("res://scripts/level/sound497/sound497.gd")   # sound497 (`--no-sound497`)
const VH448 := preload("res://scripts/level/vhit448/vhit448.gd")
const WrenchKit := preload("res://scripts/player/wrench_kit.gd")
const M330 := preload("res://scripts/level/melee330/melee330.gd")   # melee330 (`--no-melee330`)
const Fix65 := preload("res://scripts/level/areas/zz_fix65.gd")
## Vesk: runs, jumps (hold for height), double-jumps with the jetpack, glides, dashes, long-jumps out
## of a dash, grinds rails, swings from hooks and bounces on pads, steps up low lips and wrench-vaults
## waist-high crates and railings out of a dash (`--no-step-up`, `--no-vault`; flow tuning `--no-move-flow`,
## measured by scripts/systems/zz_move_probe.gd). Faces where he runs and only strafes while shooting.

const Teach := preload("res://scripts/systems/teach.gd")
const A297 := preload("res://scripts/level/aim297/aim297.gd")
const C24 := preload("res://scripts/combat24.gd")
const I292 := preload("res://scripts/level/input292/input292.gd")   # input292 (`--no-input292`): presses latched between ticks, landing jump kept
const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: his own scripts' cost (`--no-o637`)
const P498 := preload("res://scripts/level/phys498/phys498.gd")   # phys498: rails and checkpoints out of reach are skipped (`--no-phys498`)
const H153 := preload("res://scripts/level/trav153/trav153_hook.gd")   # trav153 (`--no-trav153`): swing shot targeting, input buffer, no-hook feedback
const S661 := preload("res://scripts/level/s661/s661.gd")   # s661 (`--no-s661`): swings that start too low to reach the next platform
const S232 := preload("res://scripts/level/swing232/swing232.gd")   # swing232 (`--no-swing232`): next-hook grace after a release, hook 5 not offered from the station
const S495 := preload("res://scripts/level/stuck495/stuck495.gd")   # stuck495 (`--no-stuck495`): knee-high edges
const D387 := preload("res://scripts/level/dash387/dash387.gd")   # dash387 (`--no-dash387`): same dash for the same input (landing carry, stairs)
const S380 := preload("res://scripts/level/swing380/swing380.gd")   # swing380 (`--no-swing380`): body rides the launch deck early in the arc; rope from the drawn hand
const S463 := preload("res://scripts/level/swing463/swing463.gd")   # swing463 (`--no-swing463`): a route's last hook swings high enough to reach its landing
const H81 := preload("res://scripts/hook81.gd")   # hook81 (`--no-hook81`): forgiving hook / zipline landings
const A35 := preload("res://scripts/audio35.gd")   # audio35 (`--no-audio35`)
const W138 := preload("res://scripts/level/weapon138/weapon138.gd")   # weapon138 (`--no-weapon138`): gun spring layer
var m495 := preload("res://scripts/level/move495/move495.gd").new()   # move495 (`--no-move495`): feet grip the ground, stride matches the speed
var m496 := preload("res://scripts/level/move496/move496.gd").new()   # move496 (`--no-move496`): hands on ledges and walls, no jerk on a step-up
const GRAV := 28.0
const RUN := 8.4
const JUMP := 9.4
const BOOST := 8.2
const LONG_SPEED := 15.5
const LONG_UP := 8.0
const HOOK_RANGE := 15.0
const SWING_T := 1.05
const RELEASE := 0.8

var cam: Node3D
var combat: Node3D
var melee_cd := 0.0
var melee_nope := 0.0        # melee202: > 0 just after a press that the cool-down swallowed
var melee_cd_max := 0.0      # melee202: the cool-down the last swing started (the HUD draws melee_cd / this)
var melee_hit := 0.0
var combo := 0               # wrench combo step: 1, 2, then 3 is a spinning finisher
var combo_window := 0.0      # time left to chain the next swing
var spin_t := 0.0            # finisher spin (adds a full turn to the model's facing)
var slam := 0                # wrench slam from the air: 1 = wind-up hang, 2 = plunging (see _slam_land)
var slam_t := 0.0
var slam_target: Node3D = null   # a ground bot the plunge drifts onto (a small assist)
var flip_t := 0.0           # forward flip on the double jump
var twist_shown := 0.0
var twist := 0.0             # swing wind-up: the first swing comes from the right, the second backhands from the left
var aim_point := Vector3.ZERO
var level: Node3D
var respawn_pos := Vector3.ZERO
var respawn_yaw := NAN          # camera yaw to face after a respawn (NAN: keep the current one)
var model: Node3D
var body: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var bones := {}
var cur_anim := "idle"
var melee_t := 0.0
var melee_buf := 0.0
var melee_last: Node3D = null    # combat24: the bot the wrench combo is on
var land_play := 0.0
var jets: Array = []
# weapons in hand (the Arc Lancer is part of the hero mesh; the others are attached at the "gun" bone)
var gun_bone := -1
var gun_up_axis := Vector3(0, 0, -1)   # which gun-bone axis points up on the model
var weapon_models := {}                # id -> Node3D (top-level, follows the gun bone)
var held_weapon := "arc_lancer"
var lancer_fx: Node3D
var weapon_kick := 0.0
# jetpack flames
var chest_bone := -1
var jet_offsets: Array = []            # nozzle transforms relative to the chest bone
var flames: Array = []                 # { pivot: Node3D, core: MeshInstance3D, outer: MeshInstance3D, sparks: CPUParticles3D }
var flame_mat_core: StandardMaterial3D
var flame_mat_outer: StandardMaterial3D
var jet_power := 0.0
var jet_burst := 0.0
var jet_tilt := 0.0
var _prev_jumps := 0
var _prev_dash := 0.0
var _prev_long := false
var force_jets := -1.0               # debug: hold the flames at this power (--jets=0.8)

var grounded := false
var jumps := 0
var coyote := 0.0
var jump_buf := 0.0
var jump_age := 0.0
var jump_cut := false
var long_jump := false
var dash_t := 0.0
var dash_cd := 0.0
var dash_buf := 0.0
var since_dash := 9.0
var dash_cool := 0.6           # dash recharge; the Spring Coil upgrade shortens it (systems/upgrades.gd)
var glide_fall := 3.0          # glide sink speed; the Glide Fins upgrade lowers it
var jet_t := 0.0
var land_t := 0.0
var step_t := 0.0
var face_yaw := PI
var turn_rate := 0.0
var aim_hold := 0.0
var using_pad := false
var ledge_used := false      # one ledge assist per time in the air
var ledge_t := 0.0           # > 0 while popping up onto a ledge (keeps the forward push going)
var ledge_dir := Vector3.ZERO
var _no_ledge := OS.get_cmdline_user_args().has("--no-ledge")
const LEDGE_MAX := 0.85      # highest lip (above Vesk's feet) a missed jump still pulls him onto

# rails and hooks
var riding := false
var rail: Dictionary
var rail_off := 0.0
var rail_dir := 1.0
var rail_speed := 0.0
var rail_cool := 0.0
var last_rail = null   # the rail just left: not re-caught for a moment (stops riding back up from the end)
var last_rail_t := 0.0
var swing_hook: Node3D = null
var swing_t := 0.0
var swing_t0 := 0.0          # where on the arc the swing started (> 0 when a run carries into it)
var swing_L := 0.0
var swing_A := 0.0
var swing_dirv := Vector3.ZERO
var hook_target: Node3D = null
var s232 := {}              # swing232: {last: hook just swung from, f: physics frame of the release}
var h81 := {}                # hook81: landing-assist state after a hook release / rail end
var rope: MeshInstance3D

# animation
var phase := 0.0
var lean := 0.0
var pitch_s := 0.0
const HERO_SCALE := 0.9
const HeroPick := preload("res://scripts/hero_pick.gd")
var arm_hold := 1.0          # 0..1: how much the right arm is posed to hold the blaster forward
var arm_bones := []          # [upper, fore, hand] bone ids (right arm)
var anim_t := 0.0
var hurt_t := 0.0            # flinch + red flash when hit
var face: Node3D             # the dome-suit pilot's eyes and brows (chars/hero_face.gd), null for Vesk
# animation polish (scripts/vesk_anim.gd): walk/run blending, extra clips, look-at, flourishes. `--no-anim-polish`
const A108 := preload("res://scripts/player/anim108.gd")
var apol: RefCounted = null
var v130: RefCounted = null   # scripts/player/vesk130.gd: fluid ground movement (`--no-vesk130`)
var a55: RefCounted = null   # scripts/player/anim55.gd: secondary motion, landing feel (`--no-anim55`)
var fur_mats: Array = []
# movement feel (all visual: none of these change where Vesk goes)
var _args := OS.get_cmdline_user_args()
var _no_move_fx := _args.has("--no-move-fx")          # landing / skid / run-start dust
var _no_body_lean := _args.has("--no-body-lean")      # lean into speeding up, rock back when stopping, skid lean
var _no_snap_smooth := _args.has("--no-snap-smooth")  # rail catches ease the body onto the rail; the hook rope shoots out
var _no_swing_carry := _args.has("--no-swing-carry")
# traversal moves (2026-11-28 push): each has its own flag
var _no_wall_kick := _args.has("--no-wall-kick")        # jump off a wall once the double jump is spent
var _no_perfect_land := _args.has("--no-perfect-landing")  # jump the moment you land: keep (and add to) the run speed
var _no_rail_tricks := _args.has("--no-rail-tricks")    # steer while jumping off a rail to hop sideways; jump at a rail's end to pop
var _no_move_hints := _args.has("--no-move-hints")      # one-time HUD hints for the moves above
var wall_t := 0.0            # > 0 for a moment after touching a wall in the air
var wall_n := Vector3.ZERO
var kick_n := Vector3.ZERO   # the wall last kicked off (no kicking the same wall twice in a row)
var land_age := 9.0          # time on the ground since the last landing
var air_hs := 0.0            # horizontal speed while airborne
var land_hs := 0.0           # speed he came down with on the last real landing (what a perfect landing keeps)
var perfect_n := 0           # perfect landings so far (Dodger cheers each one: systems/dodger_life.gd polls it)
const PERFECT_WIN := 0.12
const PERFECT_CAP := 13.0
# slide: keep holding dash at the end of a ground dash to drop into a slide (low enough for gaps, keeps
# momentum and picks up speed down ramps). `--no-slide`
var _no_slide := _args.has("--no-slide")
var sliding := false
var low := false             # the short capsule is on (sliding, or still under something after a slide)
var slide_vis := 0.0
var slide_puff := 0.0
var slide_rel := 0.0           # time since dash was let go mid-slide (a short grace so a thumb can move to JUMP)
const SLIDE_GRACE := 0.12
var cam_hold := 0.0           # > 0 just after a wall kick or rail hop: the camera does not swing after the flip
var body_shape: CollisionShape3D
var body_cap: CapsuleShape3D
const SLIDE_MAX := 20.0
# movement flow (2026-12-04, measured with --move-probe): a little more coyote time, a jump pressed just
# before touchdown after the jetpack jump is kept for the landing instead of turning into a glide, speed
# from a long jump / big drop carries a moment after landing when the stick still points that way, and
# leaving a rail at speed doesn't brake in mid-air when the stick is let go. `--no-move-flow`
var _no_flow := _args.has("--no-move-flow")
var carry_t := 0.0           # > 0 just after leaving a rail: momentum carries even with the stick at rest
# step up: running into a lip up to STEP_MAX high (kerbs, low planters, pallets) climbs it instead of
# stopping dead. `--no-step-up`
var _no_step := _args.has("--no-step-up")
const STEP_MAX := 0.42
# wrench vault: dash (or slide) into a waist-high crate or railing with floor on the far side and Vesk
# plants his wrench on top and vaults it in one hop, keeping his speed. Never needed: a jump clears the
# same things. One-time hint card. `--no-vault`
var _no_vault := _args.has("--no-vault")
var vault_t := 0.0           # time into the vault (vaulting while vault_dur > 0)
var vault_dur := 0.0
var vault_from := Vector3.ZERO
var vault_to := Vector3.ZERO
var vault_top := 0.0         # height the feet clear at the top of the arc
var vault_speed := 0.0
var vault_n := 0             # vaults so far (tests, Dodger)
var _vault_nag := 0.0        # cool-down for the "you could vault that" hint check
const VAULT_MIN := 0.45      # obstacle top above the feet: lower is a step, higher is a wall
const VAULT_MAX := 1.25
const VAULT_DEPTH := 1.7     # thickest thing he vaults (deeper is a platform: jump onto it)
var vis_off := Vector3.ZERO  # body offset that eases to zero (hides the snap when a rail catches him)
var rail_fresh := false
var skid_t := 0.0            # > 0 while skidding through a sharp reversal
var skid_puff := 0.0
var acc_lean := 0.0          # forward/back tilt from speeding up / slowing down
var _prev_hv := Vector2.ZERO
var _start_cd := 0.0
# feel pass 18 (2026-12-04, measured with --feel-probe): letting go of fire while running stops the strafe
# within ~0.3 s instead of a full second; a wrench swing that turns him toward a bot behind him turns the
# body over a few frames instead of in one; a big landing's crouch gives way as soon as he runs on; a
# wrench press during a slam's recovery is kept for when it ends. `--no-feel18`
var _feel := not _args.has("--no-feel18")
var yaw_pop := 0.0           # body turn still to show after face_yaw was set outright (decays to zero)
var _lite_jets: bool = preload("res://scripts/device.gd").lite() and not OS.get_cmdline_user_args().has("--no-lite-extra")

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.38; cap.height = 1.7
	cs.shape = cap; cs.position.y = 0.85
	add_child(cs)
	body_shape = cs; body_cap = cap
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	floor_stop_on_slope = true
	floor_constant_speed = true
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	model = Node3D.new(); add_child(model)
	body = Node3D.new(); model.add_child(body)
	var hero: Node3D = load(HeroPick.model()).instantiate()
	hero.scale = Vector3.ONE * HERO_SCALE
	body.add_child(hero)
	_shadows(hero)
	if not HeroPick.dome(): _fur(hero)
	else:
		_hurt_flash(hero)
		(func():
			preload("res://scripts/chars/hero_dome_fx.gd").attach(hero)
			face = preload("res://scripts/chars/hero_face.gd").attach(hero)).call_deferred()
	_near_fade(hero)
	skel = hero.find_child("Skeleton3D", true, false)
	anim = hero.find_child("AnimationPlayer", true, false)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	F1157.loops(anim)   # f1157: repeating clips end where they begin
	for n in ["idle", "run", "fall", "dash", "glide", "grind", "swing"]:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.play("idle")
	for b in ["pelvis", "spine", "chest", "neck", "head"]: bones[b] = skel.find_bone(b)
	if not OS.get_cmdline_user_args().has("--no-anim-polish"):
		apol = preload("res://scripts/vesk_anim.gd").new()
		apol.setup(self)
	if not OS.get_cmdline_user_args().has("--no-anim55"):
		a55 = preload("res://scripts/player/anim55.gd").new()
		a55.setup(self)
	v130 = preload("res://scripts/player/vesk130.gd").new(); v130.setup(self)
	m495.setup(self)
	m496.setup(self)
	for b in ["RightArm", "RightForeArm", "RightHand"]: arm_bones.append(maxi(skel.find_bone("mixamorig_" + b), skel.find_bone("mixamorig:" + b)))
	for sx in [-1, 1]:
		var l := OmniLight3D.new(); l.light_color = Color(0.3, 0.9, 1); l.light_energy = 0.0; l.omni_range = 2.5
		var nz := HeroPick.nozzle(); l.position = Vector3(nz.x * sx, nz.y - 0.02, nz.z)
		body.add_child(l); jets.append(l)
	_build_weapons()
	_build_flames()
	JF425.setup(self)   # jetfx425: flames fade near the lens
	rope = MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 0.035; rm.bottom_radius = 0.035; rm.height = 1.0
	rope.mesh = rm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color.BLACK; gm.emission_enabled = true; gm.emission = Color(1, 0.8, 0.35); gm.emission_energy_multiplier = 3
	rope.material_override = gm
	rope.top_level = true; rope.visible = false
	add_child(rope)
	level = get_parent().get_node_or_null("Level") if get_parent() else null
	Game.player_hurt.connect(func(_h): hurt_t = 0.35)
	VH448.setup(self)

## Vesk's fur: a soft rim sheen and a touch of subsurface so he doesn't read as plastic (--no-fur to compare)
func _fur(n: Node) -> void:
	if OS.get_cmdline_user_args().has("--no-fur"): return
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D:
				var f := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				f.rim_enabled = true; f.rim = 0.55; f.rim_tint = 0.55
				f.subsurf_scatter_enabled = true; f.subsurf_scatter_strength = 0.12
				f.roughness = maxf(f.roughness, 0.55)
				# the hurt flash (_animate) drives these; fur_mats was never filled, so hits showed no flash
				if not f.emission_enabled:
					f.emission_enabled = true; f.emission = preload("res://scripts/level/flash503/flash503.gd").vesk_color(Color(1.0, 0.18, 0.12)); f.emission_energy_multiplier = 0.0
					fur_mats.append(f)
				mi.set_surface_override_material(i, f)

## When a wall pushes the camera right up behind Vesk, he dithers out instead of filling the screen
## (pixel dither stays opaque, so it is cheap on every renderer). `--no-near-fade` to compare.
func _near_fade(n: Node) -> void:
	if OS.get_cmdline_user_args().has("--no-near-fade"): return
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			if m == null:
				var am := mi.get_active_material(i)
				if not (am is StandardMaterial3D): continue
				m = (am as StandardMaterial3D).duplicate()
				mi.set_surface_override_material(i, m)
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				sm.distance_fade_min_distance = 0.45
				sm.distance_fade_max_distance = 1.15

## The pilot's face in play: eyes follow the aim point (or drift ahead), moods from what is going on.
func _pilot_face(aiming: bool) -> void:
	var m := "neutral"
	var hull: int = combat.get("hull") if combat and "hull" in combat else 8
	var mx: int = combat.get("max_hull") if combat and "max_hull" in combat else 8
	if hurt_t > 0.0: m = "hurt"
	elif aiming: m = "angry" if hull <= 2 else "focused"
	elif hull <= 2: m = "worried"
	elif dash_t > 0.0: m = "surprised"
	elif hull >= mx and Vector2(velocity.x, velocity.z).length() < 0.5: m = "neutral"
	face.set("mood", m)
	if aiming and aim_point != Vector3.ZERO: face.call("look_at_world", aim_point)
	elif VI441.eyes() != Vector3.INF: face.call("look_at_world", VI441.eyes())   # vidle441: the eyes lead the idle head look
	else: face.set("look", Vector2.ZERO)

## The dome-suit hero is painted metal, not fur: only add the emission channel the hurt flash drives.
func _hurt_flash(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D and not (m as StandardMaterial3D).emission_enabled:
				var f := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				f.emission_enabled = true; f.emission = preload("res://scripts/level/flash503/flash503.gd").vesk_color(Color(1.0, 0.18, 0.12)); f.emission_energy_multiplier = 0.0
				fur_mats.append(f)
				mi.set_surface_override_material(i, f)

func _shadows(n: Node) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children(): _shadows(c)

func _input(e: InputEvent) -> void:
	if preload("res://scripts/level/pad498/pad498.gd").ON: preload("res://scripts/level/pad498/pad498.gd").feed(e); return   # pad498: one answer to what is in hand
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.3): using_pad = true
	elif e is InputEventKey or e is InputEventMouseButton or preload("res://scripts/level/mouse266/mouse266.gd").mouse_moved(e): using_pad = false   # mouse266: a mouse move too

func wish_dir() -> Vector3:
	var v := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var yaw: float = cam.yaw
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	return (fwd * v.y + right * v.x).limit_length(1.0) * RUN

## o637: is any hook, rail, checkpoint or bounce pad within reach of the next two metres? Asked again once he has moved that far, four
## times a second, or when a pad comes or goes; while a kind is out of reach its loop is left out of the tick.
var _r637_at := Vector3.INF
var _r637_f := -99
var _r637_pads := -1
var _r_hooks := true
var _r_rails := true
var _r_cps := true
var _r_pads := true
var _loop_g := true               # the grind / glide loops were on last tick
var _loop_l := true
var _aim_f := -1                  # drawn frame the aim point was last worked out in
const R637 := 2.0
func _reach637() -> void:
	var here := global_position
	if here.distance_squared_to(_r637_at) < R637 * R637 and Engine.get_physics_frames() - _r637_f < 30 and level.bouncers.size() == _r637_pads: return
	_r637_at = here; _r637_f = Engine.get_physics_frames(); _r637_pads = level.bouncers.size()
	_r_rails = not P498.ON or not P498.rails(level.rails, here).is_empty()
	var was := _r_hooks
	_r_hooks = not H153.on() or level.hooks.any(func(h): return is_instance_valid(h) and here.distance_to((h as Node3D).global_position) < H153.RANGE + R637 + 0.5)
	if was and not _r_hooks: H153.find(self, level)      # (takes the last ring's highlight off)
	_r_cps = level.checkpoints.any(func(c): return Vector2(here.x - c.pos.x, here.z - c.pos.z).length() < c.r + R637 + 0.5)
	_r_pads = level.bouncers.any(func(b): return Vector2(here.x - b.pos.x, here.z - b.pos.z).length() < 1.15 + R637 + 0.5)

func _physics_process(dt: float) -> void:
	if level == null: level = get_parent().level
	if O637.ON and level: _reach637()
	var wish := wish_dir()
	var jump_held := Input.is_action_pressed("jump")
	var jp := I292.pressed("jump")
	if jp: jump_buf = 0.14
	if vault_dur <= 0.0 or preload("res://scripts/level/jump333/jump333.gd").off: jump_buf -= dt   # jump333: a press during a vault is kept for its landing
	if not I292.off:
		dash_buf -= dt
		if I292.pressed("dash"): dash_buf = 0.15
	if Input.is_action_pressed("fire") or (InputMap.has_action("aim") and Input.is_action_pressed("aim")): aim_hold = 0.9   # pad48: L2 aims
	# feel18: running with the stick after letting go of fire, the strafe hold runs out three times faster
	elif _feel and wish.length() > 4.0 and Vector2(velocity.x, velocity.z).length() > 3.0: aim_hold -= dt * 3.0
	else: aim_hold -= dt
	_combat(dt, wish)
	land_t = maxf(0.0, land_t - dt * 4.0)

	# --- swing hooks ---
	hook_target = _find_hook()
	if H153.press(self, dt) and hook_target and swing_hook == null:
		riding = false
		_start_swing(hook_target); Snd.play("hook_fire", -3); Snd.play("hook_latch", -2)
	if swing_hook:
		var released := _step_swing(dt, jp)
		jumps = 1; jump_cut = true; grounded = false
		if released:
			long_jump = true; Snd.play("double_jump", -3); S497.unhook(); H81.begin(self); S232.released(self)
		else:
			_post(dt); return

	if vault_dur > 0.0:
		_step_vault(dt)
		_post(dt); return

	# --- grind rails ---
	rail_cool -= dt; last_rail_t -= dt; cam_hold -= dt; carry_t -= dt; _vault_nag -= dt
	if riding:
		if jump_buf > 0.0:
			jump_buf = 0.0; riding = false; rail_cool = 0.45
			velocity.y = maxf(velocity.y, 0.0) + JUMP; jumps = 1; jump_cut = true; long_jump = false
			J436.rail_jump(self)   # jet436: this jump puffs the jets even off a climbing rail
			carry_t = 0.0 if _no_flow else 0.7
			Snd.play("jump", -4); S497.rail_off(true)
			if not _no_rail_tricks: _rail_trick(wish)
		else:
			# dash on a rail: a burst of speed (it eases back to the rail's normal top speed)
			dash_cd -= dt
			if (dash_buf > 0.0 if not I292.off else Input.is_action_just_pressed("dash")) and dash_cd <= 0.0:
				dash_buf = 0.0
				rail_speed = minf(rail_speed + 7.0, 29.0); dash_cd = 0.6; jet_burst = 1.0
				Snd.play("dash", -4); FX.sparks(global_position, Color(1, 0.8, 0.4), 10, 4.0)
			_step_rail(dt)
			_post(dt); return
	elif rail_cool <= 0.0 and level:
		_try_rail()
		if riding: Snd.play("grind_start", -3); _post(dt); return

	# --- dash ---
	dash_cd -= dt; since_dash += dt
	if I292.off:
		dash_buf -= dt
		if Input.is_action_just_pressed("dash"): dash_buf = 0.15
	if dash_buf > 0.0 and dash_cd <= 0.0:
		dash_buf = 0.0
		var dir := wish.normalized() if wish.length() > 0.8 else Vector3(sin(face_yaw), 0, cos(face_yaw))
		velocity.x = dir.x * 18.0; velocity.z = dir.z * 18.0
		dash_t = 0.16; dash_cd = dash_cool; since_dash = 0.0; Snd.play("dash", -3); S497.dash(self)
		_swing_cancel()
		if combat: combat.invuln = maxf(combat.invuln, 0.25)   # a dash slips through shots and blasts

	var hs := Vector2(velocity.x, velocity.z).length()
	if dash_t > 0.0:
		dash_t -= dt
		if dash_t <= 0.0 and grounded and not _no_slide:
			if Input.is_action_pressed("dash") and hs > 8.0: _slide_start()
			elif hs > 8.0: _hint("slide", "SLIDE", "Keep holding %s at the end of a dash to slide under gaps." % _btn("dash"))
	elif sliding and grounded:
		_slide_step(dt, wish)
	elif grounded:
		# turn the run direction smoothly instead of sliding through a stop; get up to speed fast
		var want := Vector2(wish.x, wish.z).length()
		if want > 0.3:
			var cur := atan2(velocity.x, velocity.z) if hs > 0.5 else atan2(wish.x, wish.z)
			var tgt := atan2(wish.x, wish.z)
			var diff := angle_difference(cur, tgt)
			var turned := cur + clampf(diff, -16.0 * dt, 16.0 * dt)
			var speed := hs * exp(-14.0 * dt) if absf(diff) > 2.3 else hs
			if absf(diff) > 2.0 and hs > 5.0 and skid_t <= 0.0:
				skid_t = 0.28
				if not _no_move_fx: preload("res://scripts/level/foley353/foley353.gd").skid(self)   # foley353: the floor's own set
			# run start from a standstill: a small kick of dust behind the feet
			elif hs < 1.0 and want > 6.0 and not _no_move_fx and since_dash > 0.3 and _start_cd <= 0.0:
				_start_cd = 0.4
				FX.dust(global_position - Vector3(wish.x, 0, wish.z).normalized() * 0.3, 3, 0.6, -Vector3(wish.x, 0, wish.z).normalized() + Vector3.UP, 50.0)
			# speed above a run from a long jump or a big drop carries a moment after landing (stick still that way)
			var bleed := 7.0
			if not _no_flow and speed > RUN and land_age < 0.8 and since_dash > 0.35 and absf(diff) < 0.5 and D387.keep(self): bleed = 2.6
			speed = minf(want, speed + 55.0 * dt) if speed < want else lerpf(speed, want, 1.0 - exp(-bleed * dt))
			velocity.x = sin(turned) * speed; velocity.z = cos(turned) * speed
		else:
			var k := exp(-16.0 * dt); velocity.x *= k; velocity.z *= k
	else:
		velocity -= preload("res://scripts/level/ride276/ride276.gd").carry(self); hs = Vector2(velocity.x, velocity.z).length()   # ride276: air control in the frame of the deck he jumped from
		var cap := maxf(RUN, hs)
		var ac := 0.4 if long_jump else 1.0
		velocity.x += wish.x * 2.2 * dt * ac; velocity.z += wish.z * 2.2 * dt * ac
		if not long_jump:
			# just off a rail with the stick at rest: keep the ride's momentum (only a light drag)
			var drag := 0.35 if carry_t > 0.0 and wish.length() < 2.0 else 2.5
			velocity.x = lerpf(velocity.x, clampf(wish.x, -cap, cap), 1.0 - exp(-drag * dt))
			velocity.z = lerpf(velocity.z, clampf(wish.z, -cap, cap), 1.0 - exp(-drag * dt))
		var nh := Vector2(velocity.x, velocity.z).length()
		if nh > cap: velocity.x *= cap / nh; velocity.z *= cap / nh
		velocity += preload("res://scripts/level/ride276/ride276.gd").carry(self)   # ride276

	# --- jumping ---
	coyote -= dt
	if jump_buf > 0.0:
		if grounded or coyote > 0.0:
			J436.coyote_jump(self)   # jet436: the coyote jump just after riding off a rail's end puffs the jets
			jump_buf = 0.0; grounded = false; coyote = 0.0; jumps = 1; jump_cut = false; jump_age = 0.0
			sliding = false
			_swing_cancel()
			if since_dash < 0.28 and hs > 9.0:
				var d := Vector3(velocity.x, 0, velocity.z).normalized()
				velocity.x = d.x * LONG_SPEED; velocity.z = d.z * LONG_SPEED; velocity.y = LONG_UP
				long_jump = true; dash_t = 0.0; Snd.play("double_jump", -2)
			else:
				velocity.y = JUMP; long_jump = false; Snd.play("jump", -4)
				if not _no_perfect_land and grounded_jump_ok(): _perfect_landing()
		elif jumps < 2 and not preload("res://scripts/level/jump333/jump333.gd").land_soon(self):   # jump333: (input292's, plus a landing inside the jump buffer)
			jump_buf = 0.0; velocity.y = BOOST; jumps = 2; jet_t = 0.35; jump_cut = true; long_jump = false
			if Vector2(velocity.x, velocity.z).length() > 3.0 and aim_hold <= 0.0: flip_t = 0.42
			Snd.play("double_jump", -3)
		elif preload("res://scripts/level/s709/s709.gd").keep(self): pass   # s709: pressed during a ledge pull: kept for the landing on top, not a kick off it
		elif not _no_wall_kick and wall_t > 0.0 and slam == 0:
			_wall_kick()
	jump_age += dt
	if not jump_held and not jump_cut and jump_age > preload("res://scripts/level/jump333/jump333.gd").cut_age() and not grounded and velocity.y > 0.0 and jumps == 1 and not long_jump:
		velocity.y *= 0.55; jump_cut = true
	jet_t -= dt
	if not O637.ON or not (grounded or riding): preload("res://scripts/level/hints215/hints215.gd").air(self)   # hints215: first-time double jump / glide cards
	var gliding := not grounded and velocity.y < 0.0 and jump_held and jumps == 2
	# a fresh press just above the floor is a jump for the landing (buffered), not the start of a glide
	if gliding and jump_buf > 0.0 and not _no_flow and _air_height() < -velocity.y * 0.15 + 0.45: gliding = false
	if gliding and preload("res://scripts/level/f853/f853.gd").no_glide(self): gliding = false   # f853: down onto the ledge first
	var g := 0.35 if gliding else (0.7 if absf(velocity.y) < 2.5 else (1.25 if velocity.y < 0.0 else 1.0))
	velocity.y -= GRAV * dt * g
	if gliding: velocity.y = maxf(velocity.y, -glide_fall)
	velocity.y = maxf(velocity.y, -30.0)

	if ledge_t > 0.0:
		ledge_t -= dt
		velocity.x = ledge_dir.x * 3.2; velocity.z = ledge_dir.z * 3.2
	if slam > 0: _slam_step(dt)
	if not h81.is_empty(): H81.step(self, dt)
	preload("res://scripts/level/f1078/f1078.gd").hold(self)   # f1078: not over and past a narrow top he was pulled onto
	var vy_before := velocity.y
	var was_grounded := grounded
	var hv_before := Vector3(velocity.x, 0, velocity.z)
	var at498 := global_position
	preload("res://scripts/level/s1049/s1049.gd").before_move(self)   # s1049: stuck497's gap fillers only stop him on the ground
	move_and_slide()
	grounded = is_on_floor()
	if not O637.ON or (was_grounded and not grounded): grounded = D387.step_down(self, grounded, was_grounded, vy_before)   # dash387: down a step on the ground, not over the stairs
	preload("res://scripts/level/ride276/ride276.gd").after_move(self, was_grounded)   # ride276: the deck's speed at take-off / off again on landing
	if not O637.ON or is_on_wall(): preload("res://scripts/level/snag320/snag320.gd").after_slide(self, hv_before, wish, was_grounded)   # snag320: glide along what he grazes
	if not O637.ON or (is_on_wall() and not grounded): preload("res://scripts/level/swing496/swing496.gd").funnel(self, hv_before, was_grounded)   # swing496: just off a hook, a railing's end beside a gap is round: he slides into the gap
	preload("res://scripts/level/s663/s663.gd").after_slide(self, hv_before, wish)   # s663: a gap filler never carries him sideways in a jump
	preload("res://scripts/level/move498/move498.gd").after_slide(self, at498)   # move498: out of a wedge-shaped gap, not hung in it
	if is_on_wall() and hv_before.length() > 2.0:
		if not _no_vault and (dash_t > 0.0 or sliding or since_dash < 0.2) and _try_vault(hv_before, wish):
			_post(dt); return
		if not _no_step and was_grounded and wish.length() > 2.0: _step_up(hv_before); S495.knee(self, hv_before)   # stuck495: knee-high edges the step-up is a hair short for
		elif not _no_vault and grounded and hv_before.length() > 6.0 and _vault_nag <= 0.0 and not Teach.seen("vault"):
			_vault_nag = 1.0
			if _vault_spot(hv_before, wish) != Vector3.INF: _vault_hint()
	if not grounded and not _no_ledge: _ledge_assist(wish)
	else: ledge_used = false
	if grounded: _edge_slip(dt, wish)
	if not grounded and vy_before < -2.0: _stomp()
	if grounded and slam == 2: _slam_land()
	if low and not sliding: _try_stand()
	if sliding and not grounded: sliding = false
	land_age += dt
	if not grounded:
		air_hs = Vector2(velocity.x, velocity.z).length()
		wall_t -= dt
		if is_on_wall() and jumps >= 2 and not riding and swing_hook == null:
			var wn := get_wall_normal()
			if absf(wn.y) < 0.3 and (kick_n == Vector3.ZERO or Vector3(wn.x, 0, wn.z).normalized().dot(kick_n) < 0.5):
				wall_t = 0.14; wall_n = Vector3(wn.x, 0, wn.z).normalized()
				if not _no_wall_kick: _hint("wall_kick", "WALL KICK", "Out of jumps against a wall? Press %s again to kick off it." % _btn("jump"))
	else:
		wall_t = 0.0; kick_n = Vector3.ZERO
	if grounded:
		if not was_grounded:
			land_age = 0.0
			land_hs = air_hs if vy_before < -3.0 else 0.0   # only a real drop counts (not being placed or stepping down)
			if vy_before < -6.0: land_t = clampf(-vy_before / 20.0, 0.3, 1.0)
			if vy_before < -7.0 and not _no_move_fx:
				var imp := clampf(-vy_before / 20.0, 0.4, 1.0)
				FX.dust(global_position, int(5 + imp * 7), 0.7 + imp * 0.6)
			if vy_before < -3.0: Snd.play("land", lerpf(-10.0, 0.0, clampf(-vy_before / 20.0, 0, 1)))
			elif coyote < -0.3: S497.touch()   # sound497: down out of a glide
			long_jump = false
		jumps = 0; coyote = (0.12 if _no_flow else 0.15) + preload("res://scripts/level/f887/f887.gd").late(self)
		carry_t = 0.0
	elif was_grounded and velocity.y <= 0.0:
		jumps = 1   # walked off a ledge (coyote time still allows a jump)

	# --- bounce pads ---
	if grounded and level and (_r_pads or not O637.ON):
		for b in level.bouncers:
			if Vector2(global_position.x - b.pos.x, global_position.z - b.pos.z).length() < 1.15 and absf(global_position.y - b.pos.y) < 0.6:
				velocity.y = b.power; grounded = false; jumps = 1; jump_cut = true; long_jump = false; coyote = 0.0
				b.squash = 1.0; Snd.play(Snd.alt(b.get("snd", "bounce_pad"), "bounce_pad"), -1); slam = 0

	# --- fell off ---
	if global_position.y < -25.0:
		respawn()
		Game.player_fell.emit()
		if combat: combat.hurt_player(1, null, true)
	if grounded and level and (_r_cps or not O637.ON):
		for c in P498.checkpoints(level.checkpoints, global_position):     # phys498: the near ones
			if Vector2(global_position.x - c.pos.x, global_position.z - c.pos.z).length() < c.r and absf(global_position.y - c.pos.y) < 0.7:
				if respawn_pos.distance_to(c.pos) > 0.5: Snd.play("checkpoint", preload("res://scripts/level/cpfeel404/cpfeel404.gd").cue_db(c)); Game.checkpoint_reached.emit(c.pos)   # cpfeel404: quiet on a repeat, down under a voice line
				respawn_pos = c.pos; Fix65.cp_yaw(self, c)
	# footsteps and held loops
	var hs2 := Vector2(velocity.x, velocity.z).length()
	if grounded and not riding and hs2 > 2.0 and dash_t <= 0.0:
		step_t -= dt * hs2 / 8.4
		if step_t <= 0.0: step_t = 0.3; Snd.play("step_metal", -12, 0.12)
	_post(dt)

## Wall kick: with the double jump spent and a wall at his side, a jump kicks Vesk up and away from it.
## Kicks can zig-zag between two walls but never off the same wall twice running.
func _wall_kick() -> void:
	jump_buf = 0.0; wall_t = 0.0; kick_n = wall_n; cam_hold = 0.6
	velocity.x = wall_n.x * 7.5; velocity.z = wall_n.z * 7.5
	velocity.y = 9.0
	jump_cut = true; long_jump = false; ledge_used = false
	var _was_yaw := face_yaw
	face_yaw = atan2(wall_n.x, wall_n.z)
	if not A108.off: yaw_pop = clampf(yaw_pop + angle_difference(face_yaw, _was_yaw), -PI, PI)   # anim108: turn through, not a snap
	jet_burst = 0.8; flip_t = 0.0
	preload("res://scripts/level/pad495/pad495.gd").tick(0.35, 0.15, 0.1)   # pad495
	FX.dust(global_position + Vector3(0, 0.9, 0) - wall_n * 0.35, 5, 0.6, wall_n + Vector3.UP * 0.3, 40.0)
	Snd.play("double_jump", -4, 0.1); Snd.play("move_wall_kick" if Snd.has_sound("move_wall_kick") else "land", -6 if Snd.has_sound("move_wall_kick") else -10, 0.08)
	if OS.get_cmdline_user_args().has("--trace"): print("   WALL KICK n=%s at %s" % [wall_n, global_position])

## true when this ground jump comes right on a landing (within PERFECT_WIN) after real air time
func grounded_jump_ok() -> bool:
	return land_age <= PERFECT_WIN and land_hs > 6.0 and wish_dir().length() > 4.0

## Perfect landing: jumping the moment Vesk lands keeps the speed he came down with, plus a touch more
## (up to PERFECT_CAP), so a run of well-timed hops carries momentum instead of stalling on each landing.
func _perfect_landing() -> void:
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() < 0.5: return
	var keep := minf(maxf(land_hs, hv.length()) * 1.04 + 0.3, PERFECT_CAP)
	if keep <= hv.length(): return
	hv = hv.normalized() * keep
	velocity.x = hv.x; velocity.z = hv.y
	perfect_n += 1
	preload("res://scripts/level/pad495/pad495.gd").tick(0.3, 0.0, 0.08)   # pad495
	FX.dust(global_position, 4, 0.6)
	if Snd.has_sound("move_perfect_land"): Snd.play("move_perfect_land", -8, 0.03, 0.0)
	else: Snd.play("dash", -12, 0.05, 0.0, 1.3)
	_hint("perfect", "PERFECT LANDING", "Press %s right as you land to keep your speed." % _btn("jump"))
	if OS.get_cmdline_user_args().has("--trace"): print("   PERFECT LANDING %.1f m/s at %s" % [keep, global_position])
	land_age = 9.0; land_hs = 0.0

## Jumping off a rail: steering sideways hops toward a rail beside this one (a short window to catch it),
## and a jump in the last few metres of a rail pops Vesk off with extra speed.
func _rail_trick(wish: Vector3) -> void:
	var tan := _rail_tangent()
	var th := Vector3(tan.x, 0, tan.z).normalized()
	var side := wish - th * wish.dot(th)
	side.y = 0
	var left: float = rail.length - rail_off if rail_dir > 0.0 else rail_off
	if OS.get_cmdline_user_args().has("--trace"): print("   RAIL TRICK side=%.1f left=%.1f" % [side.length(), left])
	if side.length() > 3.0:
		velocity += side.normalized() * 6.5
		last_rail = rail; last_rail_t = 0.8; rail_cool = 0.1; cam_hold = 0.5
		Snd.play("move_rail_hop" if Snd.has_sound("move_rail_hop") else "rail_spark", -6, 0.08, 0.1)
		_hint("rail_switch", "RAIL HOP", preload("res://scripts/level/hints215/hints215.gd").rail_hop(self, "%s sideways and press %s on a rail to hop onto the next one." % [_btn("stick"), _btn("jump")]))
	elif left < 3.5:
		var hv := Vector2(velocity.x, velocity.z) * 1.15
		velocity.x = hv.x; velocity.z = hv.y; velocity.y += 2.0
		jet_burst = 1.0
		FX.sparks(global_position, Color(1, 0.8, 0.4), 12, 5.0)
		Snd.play("move_rail_pop" if Snd.has_sound("move_rail_pop") else "dash", -4 if Snd.has_sound("move_rail_pop") else -6)
		_hint("rail_pop", "RAIL POP", "Press %s right at the end of a rail for a burst of speed." % _btn("jump"))
	elif preload("res://scripts/level/grind315/grind315.gd").tip_ok(rail):   # grind315: the hop tip only where there is a line to hop to
		_hint("rail_switch", "RAIL HOP", preload("res://scripts/level/hints215/hints215.gd").rail_hop(self, "%s sideways and press %s on a rail to hop onto the next one." % [_btn("stick"), _btn("jump")]))

func _slide_start() -> void:
	sliding = true; _set_low(true); slide_rel = 0.0
	if not S497.slide(): Snd.play("land", -8, 0.1)
	_hint("slide", "SLIDE", "Hold %s after a dash to slide: under gaps, faster down ramps. Press %s mid-slide to jump out with the speed." % [_btn("dash"), _btn("jump")])

## Sliding: little friction, gravity pulls him faster down a slope, the stick steers gently. Lets go when
## dash is released or he slows down (he stands back up once there is headroom).
func _slide_step(dt: float, wish: Vector3) -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	var n := get_floor_normal()
	var down := Vector3(0, -GRAV, 0)
	var along := down - n * n.dot(down)          # gravity along the floor
	v += Vector3(along.x, 0, along.z) * dt * 0.9
	v *= exp(-0.8 * dt)
	if wish.length() > 1.0 and v.length() > 0.5:
		var cur := atan2(v.x, v.z)
		var turned := cur + clampf(angle_difference(cur, atan2(wish.x, wish.z)), -2.2 * dt, 2.2 * dt)
		v = Vector3(sin(turned), 0, cos(turned)) * v.length()
	v = v.limit_length(SLIDE_MAX)
	velocity.x = v.x; velocity.z = v.z
	slide_rel = 0.0 if Input.is_action_pressed("dash") else slide_rel + dt
	if slide_rel > SLIDE_GRACE or v.length() < 4.0:
		sliding = false
	slide_puff -= dt
	if slide_puff <= 0.0 and not _no_move_fx:
		slide_puff = 0.08
		FX.dust(global_position, 2, 0.5, Vector3.UP, 60.0)

func _set_low(on: bool) -> void:
	low = on
	if body_cap == null: return
	body_cap.height = 1.0 if on else 1.7
	body_shape.position.y = 0.5 if on else 0.85

## stand back up once nothing is overhead
func _try_stand() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 1.8, 0))
	q.collision_mask = 1; q.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): _set_low(false)

## A small one-time HUD hint for a move (remembered in the save).
func _hint(key: String, title: String, sub: String) -> void:
	if _no_move_hints or Game.hud == null or not Game.hud.has_method("toast"): return
	if Teach.seen(key) or preload("res://scripts/level/open495/open495.gd").hint_early(key): return   # open495: no wall kick card before the plaza is won
	# through the teaching director: shown in a calm moment soon after the move, or again next time
	sub = preload("res://scripts/level/pad498/pad498.gd").move_words(self, sub)   # pad498: follows a swap of device while it waits or shows
	Teach.request(key, func(): Game.hud.toast(title, sub, Color(0.55, 0.9, 1.0), 3.2, "up"), { prio = 2, ttl = 8.0, dur = 3.9, talk_ok = true })

## The button for an action as the player sees it right now: the on-screen button on touch, the pad
## button with a controller (Xbox letters), the key on keyboard.
func _btn(a: String) -> String:
	if preload("res://scripts/device.gd").touch():
		return { jump = "JUMP", dash = "DASH", stick = "Push the stick" }.get(a, a.to_upper())
	if using_pad:
		if a == "stick": return "Push the stick"
		return preload("res://scripts/pad.gd").text(a)   # pad48: the button it is on now, in the pad's own names
	var T302 := preload("res://scripts/level/truth302/truth302.gd")   # truth302: the keys as the player bound them
	if a == "stick": return "Hold %s or %s" % [T302.key("move_left", "A"), T302.key("move_right", "D")]
	return T302.key(a, { jump = "Space", dash = "Shift" }.get(a, a.to_upper()))

## A jump that comes up just short of a ledge (double jump already spent, Vesk pressed against its face
## and heading for it, the lip within LEDGE_MAX of his feet) pops him up onto it instead of sliding down.
func _ledge_assist(wish: Vector3) -> void:
	var h81_live := H81.live(self)   # hook81: just off a hook / rail end, the catch also works with a jump left and the stick at rest
	if ledge_used or (jumps < 2 and not h81_live) or riding or swing_hook or velocity.y > 0.5 or not is_on_wall() or level == null: return
	var n := get_wall_normal(); n.y = 0.0
	if n.length() < 0.5 or (wish.length() < 2.0 and not h81_live): return
	var into := -n.normalized()
	if wish.length() >= 2.0 or not h81_live:
		if wish.normalized().dot(into) < 0.55: return
	elif Vector3(velocity.x, 0, velocity.z).normalized().dot(into) < 0.4: return
	var space := get_world_3d().direct_space_state
	# only when he'd otherwise drop: with floor just below his feet he is simply walking into a step
	var q0 := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.1, 0), global_position - Vector3(0, 1.4, 0)); q0.collision_mask = 1; q0.exclude = [get_rid()]
	if not space.intersect_ray(q0).is_empty(): return
	var top := global_position + into * 0.62 + Vector3(0, LEDGE_MAX + 0.15, 0)
	var q := PhysicsRayQueryParameters3D.create(top, top - Vector3(0, LEDGE_MAX + 0.1, 0)); q.collision_mask = 1; q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.75: return
	var h: float = hit.position.y - global_position.y
	if h < 0.2 or h > LEDGE_MAX: return
	# room to stand: nothing in the way from the lip up to head height, and nothing above Vesk's own head
	var q2 := PhysicsRayQueryParameters3D.create(hit.position + Vector3(0, 0.05, 0), hit.position + Vector3(0, 1.8, 0)); q2.collision_mask = 1; q2.exclude = [get_rid()]
	if not space.intersect_ray(q2).is_empty(): return
	var q3 := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.6, 0), global_position + Vector3(0, 1.75 + h, 0)); q3.collision_mask = 1; q3.exclude = [get_rid()]
	if not space.intersect_ray(q3).is_empty(): return
	var x252 := preload("res://scripts/level/ledge252/ledge252.gd").lip(self, into, hit.position)   # ledge252: face goes on / guard curb
	if x252 < 0.0: return
	if preload("res://scripts/level/ledge359/ledge359.gd").deny(self, into, hit): return   # ledge359: only lips that look climbable
	ledge_used = true; ledge_t = 0.16; ledge_dir = into; preload("res://scripts/level/f853/f853.gd").caught(hit.position.y, hit.collider)   # f853
	preload("res://scripts/level/f1078/f1078.gd").caught(self, into, hit.position, hit.collider)
	if OS.get_cmdline_user_args().has("--trace"): print("   LEDGE h=%.2f at %s vy=%.2f jumps=%d" % [h, global_position, velocity.y, jumps])
	velocity.y = sqrt(2.0 * GRAV * (h + 0.3 + x252)); jump_cut = true; long_jump = false
	land_t = 0.25
	if not S497.ledge(hit.position): Snd.play("land", -10)

var _no_slam := OS.get_cmdline_user_args().has("--no-slam")

## Height above whatever is below (INF over the void).
func _air_height() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.1, 0), global_position - Vector3(0, 40, 0))
	q.collision_mask = 1; q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - h.position.y if h else INF

## A slam needs real floor 2.2 m or more below (never over the void) and nothing to swing at up here.
func _slam_ok() -> bool:
	var h := _air_height()
	return h > 2.2 and h < 39.0 and not _air_target_near()

## The nearest ground bot below within 6 m (sideways) for the plunge to drift onto.
func _slam_pick() -> Node3D:
	var best: Node3D = null
	var bd := 6.0
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("dead") or not b.has_method("center") or b.get("collision_mask") == 0: continue
		var c: Vector3 = b.center()
		if c.y > global_position.y - 0.5: continue
		var d := Vector2(c.x - global_position.x, c.z - global_position.z).length()
		if d < bd: bd = d; best = b
	return best

## Something to swing at up here (a hornet at this height): then an air press stays a swing.
func _air_target_near() -> bool:
	if F1160.ON and combat: return F1160.near(self, 3.4)      # f1160: a still thing the swing cannot reach is nothing to swing at
	var nt: Node3D = combat.nearest_target(global_position, 3.4) if combat else null
	return nt != null

func _slam_step(dt: float) -> void:
	if riding or swing_hook or grounded and slam == 1: slam = 0; return
	if combat: combat.invuln = maxf(combat.invuln, 0.1)
	if slam == 1:
		velocity = velocity * exp(-18.0 * dt)
		slam_t -= dt
		if slam_t <= 0.0: slam = 2
	else:
		velocity.y = -28.0
		if slam_target and is_instance_valid(slam_target) and not slam_target.get("dead"):
			# drift onto the target so it lands in the shockwave (arrives as Vesk does)
			var to: Vector3 = slam_target.center() - global_position
			var fall_t := maxf((global_position.y - slam_target.center().y) / 28.0, 0.05)
			var want := Vector3(to.x, 0, to.z) / fall_t
			if want.length() > 12.0: want = want.normalized() * 12.0
			velocity.x = lerpf(velocity.x, want.x, 1.0 - exp(-12.0 * dt)); velocity.z = lerpf(velocity.z, want.z, 1.0 - exp(-12.0 * dt))
		else:
			velocity.x *= exp(-6.0 * dt); velocity.z *= exp(-6.0 * dt)

## The slam hits the ground: a shockwave knocks back and hurts ground bots around Vesk.
func _slam_land() -> void:
	slam = 0; slam_target = null
	land_t = 0.9; jumps = 0
	if combat: combat.slam_wave(global_position)
	# melee202: the slam spends the wrench like a finisher does (the old wrench was ready again in 0.3 s)
	melee_cd = maxf(0.3, WrenchKit.stats().fin_cool * 0.7); melee_cd_max = melee_cd

## Coming down on top of a ground bot bounces Vesk off its head (and gives him his double jump back).
func _stomp() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("dead") or not b.has_method("center") or b.get("state") == "drop": continue
		if b.is_class("Node3D") and b.get("collision_mask") == 0: continue   # fliers
		var c: Vector3 = b.center()
		var dy: float = global_position.y - c.y
		if dy < 0.2 or dy > 1.0: continue
		if Vector2(global_position.x - c.x, global_position.z - c.z).length() > 0.95: continue
		if slam == 2: _slam_land()
		if combat: combat.src = "stomp"
		b.damage(1.5, c + Vector3(0, 0.4, 0), Vector3.DOWN)
		if combat: combat.src = ""
		if not b.get("dead"): preload("res://scripts/combat24.gd").on_wrench_hit(b, false)
		if OS.get_cmdline_user_args().has("--et-stomp"): print("[enemy-test] stomp! hp now ", b.get("hp"))
		if combat: combat.damage_number(c, 1.5, b.dead)
		velocity.y = JUMP * 0.95; jumps = 1; jump_cut = true; long_jump = false; grounded = false
		land_t = 0.5; FX.puff(c + Vector3(0, 0.5, 0), Color(1, 0.85, 0.6)); FX.shake(0.35)
		Snd.play("bounce_pad", -6, 0.1, 0.0); Snd.play("melee_hit", -8)
		return

## Perched on a lip by the round bottom of his capsule (nothing under his middle): instead of hovering
## there, step him off it if he is heading out, otherwise settle him back onto the ledge (forgiving landings).
func _edge_slip(dt: float, wish: Vector3) -> void:
	var n := get_floor_normal()
	if n.y > 0.985 or riding: return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.3, 0)); q.collision_mask = 1; q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return
	var nh := Vector3(n.x, 0, n.z)
	if nh.length() < 0.05: return
	nh = nh.normalized()
	if wish.length() > 1.0 and wish.normalized().dot(nh) > 0.3: global_position += nh * 3.5 * dt
	else: move_and_collide(-nh * 2.5 * dt)

## Step up: running into a low lip (kerb, pallet, planter edge) up to STEP_MAX high lifts Vesk onto it and
## keeps his run instead of stopping him dead against it. The body eases up over the step (no pop).
func _step_up(hv: Vector3) -> void:
	var n := get_wall_normal(); n.y = 0.0
	if n.length() < 0.3: return
	var dir := hv.normalized()
	if dir.dot(-n.normalized()) < 0.55: return
	# only a low contact: pressing along a tall wall costs nothing here
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < 0.5 and c.get_position().y - global_position.y > STEP_MAX + 0.1: return
	var up := Vector3(0, STEP_MAX, 0)
	var t0 := global_transform
	if test_move(t0, up): return
	var t1 := t0.translated(up)
	var fwd := dir * 0.3
	if test_move(t1, fwd): return
	var t2 := D387.step(self, t1, dir, t1.translated(fwd))   # dash387: just past the riser, not 0.3 m past it
	var col := KinematicCollision3D.new()
	if not test_move(t2, -up - Vector3(0, 0.05, 0), col): return
	if col.get_normal().y < 0.5: return
	var rise := STEP_MAX - col.get_travel().length()
	if rise < 0.04: return
	var at496 := global_position; m496.steps += 1
	global_position = t2.origin + col.get_travel()
	velocity.x = hv.x * 0.97; velocity.z = hv.z * 0.97
	if velocity.y < 0.0: velocity.y = 0.0
	if not _no_snap_smooth: vis_off = (vis_off - (m496.stepped(at496, hv, get_physics_process_delta_time()) if m496.ON else Vector3(0, rise, 0) + dir * 0.2)).limit_length(1.6)   # move496: hide the move he made, no more
	grounded = true
	if OS.get_cmdline_user_args().has("--trace"): print("   STEP UP %.2f m at %s" % [rise, global_position])

var _vs_top := 0.0
## Where a vault over the thing Vesk is pressed against would set him down (INF: not vaultable). It must be
## waist-high (VAULT_MIN..VAULT_MAX above his feet), at most VAULT_DEPTH thick, a plain solid (not a
## target or barricade), with floor on the far side no more than 1.6 m below (a railing at a drop is
## never vaulted) and room for him all the way over.
func _vault_spot(hv: Vector3, wish: Vector3) -> Vector3:
	var n := get_wall_normal(); n.y = 0.0
	if n.length() < 0.5 or level == null: return Vector3.INF
	var into := -n.normalized()
	if hv.normalized().dot(into) < 0.6: return Vector3.INF
	if wish.length() > 2.0 and wish.normalized().dot(into) < 0.5: return Vector3.INF
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var top := -INF
	var land := Vector3.INF
	var d := 0.42
	while d <= 0.42 + VAULT_DEPTH + 0.3:
		var at := feet + into * d
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, VAULT_MAX + 0.25, 0), at - Vector3(0, 1.8, 0))
		q.collision_mask = 1; q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		var hy: float = hit.position.y - feet.y if hit else -INF
		if top == -INF:
			if hy < VAULT_MIN or hy > VAULT_MAX: return Vector3.INF
			var co: Object = hit.collider
			if co is CollisionObject3D and ((co as CollisionObject3D).collision_layer & 4 or (co as Node).is_in_group("barricade")): return Vector3.INF
			top = hy
		elif hy < top - 0.3:
			# past it: floor about level with where he stands (not a drop)
			if hy < -1.6 or hy > 0.35 or hit.normal.y < 0.7: return Vector3.INF
			land = Vector3(at.x, feet.y + hy, at.z) + into * 0.5
			break
		elif hy > VAULT_MAX: return Vector3.INF
		else: top = maxf(top, hy)
		d += 0.2
	if land == Vector3.INF: return Vector3.INF
	# room: up over the top, across, and standing room where he lands
	var up := Vector3(0, top + 0.12, 0)
	if test_move(global_transform, up): return Vector3.INF
	var t1 := global_transform.translated(up)
	var across := Vector3(land.x - feet.x, 0, land.z - feet.z)
	if test_move(t1, across): return Vector3.INF
	var col := KinematicCollision3D.new()
	if test_move(t1.translated(across), Vector3(0, land.y - feet.y - top - 0.2, 0), col):
		if col.get_normal().y < 0.7: return Vector3.INF
		land.y = (t1.translated(across).origin + col.get_travel()).y
	_vs_top = top
	return land

## Starts a wrench vault if the thing Vesk just dashed or slid into is vaultable.
func _try_vault(hv: Vector3, wish: Vector3) -> bool:
	if riding or swing_hook or slam != 0 or melee_t > 0.2: return false
	var land := _vault_spot(hv, wish)
	if land == Vector3.INF: return false
	var dir := Vector3(land.x - global_position.x, 0, land.z - global_position.z).normalized()
	vault_from = global_position; vault_to = land
	vault_top = global_position.y + _vs_top + 0.12
	vault_speed = maxf(hv.length(), RUN)
	var dist := Vector2(land.x - vault_from.x, land.z - vault_from.z).length()
	vault_dur = clampf(dist / maxf(vault_speed * 0.75, 6.0), 0.24, 0.42)
	vault_t = 0.0; vault_n += 1
	dash_t = 0.0; sliding = false; jumps = 0; long_jump = false
	var _was_yaw := face_yaw
	face_yaw = atan2(dir.x, dir.z)
	if not A108.off: yaw_pop = clampf(yaw_pop + angle_difference(face_yaw, _was_yaw), -PI, PI)   # anim108
	if apol: apol.stretch = 1.0
	var plant := global_position + dir * 0.5 + Vector3(0, _vs_top + 0.02, 0)
	if not _no_move_fx: FX.sparks(plant, Color(1, 0.8, 0.4), 6, 3.0)
	Snd.play("melee_swing", -7, 0.1, 0.0)
	if not S497.vault(plant): Snd.play("step_metal", -6, 0.1)
	_vault_hint()
	if OS.get_cmdline_user_args().has("--trace"): print("   VAULT top=%.2f over %.1f m at %s" % [_vs_top, dist, global_position])
	return true

func _vault_hint() -> void:
	_hint("vault", "WRENCH VAULT", "Dash into a waist-high crate or railing to vault it without losing speed (%s)." % _btn("dash"))

## The vault itself: up over the top fast (the wrench plant), across, and down onto the far side, then he
## runs on at the speed he came in with. A jump pressed late in the vault fires as he lands.
func _step_vault(dt: float) -> void:
	vault_t += dt
	var k := clampf(vault_t / vault_dur, 0.0, 1.0)
	var hump := minf(smoothstep(0.0, 0.3, k), 1.0 - smoothstep(0.72, 1.0, k))
	var base := lerpf(vault_from.y, vault_to.y, k)
	var prev := global_position
	var at := vault_from.lerp(vault_to, k)
	at.y = base + (maxf(vault_top, base) - base) * hump
	global_position = at
	velocity = (at - prev) / maxf(dt, 1e-4)
	grounded = false
	if combat: combat.invuln = maxf(combat.invuln, 0.05)
	if k >= 1.0:
		vault_dur = 0.0
		var dir := Vector3(vault_to.x - vault_from.x, 0, vault_to.z - vault_from.z).normalized()
		velocity = dir * vault_speed; velocity.y = -1.0
		jumps = 0; coyote = 0.15; land_age = 0.0; land_hs = vault_speed; since_dash = 9.0
		land_t = 0.25
		if not _no_move_fx: FX.dust(global_position, 4, 0.6)
		Snd.play("land", -9)

func respawn() -> void:
	slam = 0; vault_dur = 0.0; carry_t = 0.0
	sliding = false; _set_low(false)
	global_position = respawn_pos; velocity = Vector3.ZERO; riding = false; swing_hook = null; rope.visible = false
	dash_t = 0.0; long_jump = false; jumps = 0
	if not I292.off: grounded = true; coyote = 0.15; dash_buf = 0.0   # input292: the first jump after a KO is a ground jump
	if not is_nan(respawn_yaw): cam.yaw = respawn_yaw; face_yaw = respawn_yaw
	if cam.has_method("snap"): cam.snap(self)
	Game.player_respawned.emit(respawn_pos)

func _muzzle() -> Vector3:
	if m496.gun_moved: return m496.gun_at   # move496: a gun tipped up at a wall does not move the shot
	var wm: Node3D = weapon_models.get(held_weapon)
	if wm and wm.visible:
		var mz: Node3D = wm.get_meta("muzzle")
		if mz: return mz.global_position
	var t := _gun_pose()
	return t.origin + t.basis.y.normalized() * 0.42

const S430 = preload("res://scripts/level/shake430/shake430.gd")
var _no_wfeel := OS.get_cmdline_user_args().has("--no-weapon-feel")
var _dome := HeroPick.dome()
func _combat(dt: float, wish: Vector3) -> void:
	if combat == null: return
	# what's under the crosshair
	# o637: the blaster down and nothing pressed, only the reticle's dimming reads the aim point: once a drawn frame is enough
	if O637.ON and aim_hold <= 0.0 and combat.tap_buf <= 0.0 and not combat.fire_prev and Engine.get_process_frames() == _aim_f and not Input.is_action_pressed("fire"):
		combat.try_fire(dt, false, global_position, aim_point, cam.aim_dir())
		_melee(dt, wish)
		return
	_aim_f = Engine.get_process_frames()
	var from: Vector3 = S430.aim_from(cam)     # shake430: from the unshaken lens
	var dir: Vector3 = cam.aim_dir()
	var mzl := _muzzle()
	if A297.ON:   # aim297: aim ray level with the muzzle, shots leave from a clear point when the gun is behind cover
		var r: Dictionary = A297.resolve(get_world_3d().direct_space_state, get_rid(), from, dir, mzl)
		aim_point = r.point; mzl = r.origin
	else:
		var q := PhysicsRayQueryParameters3D.create(from + dir * 1.0, from + dir * 150.0)
		q.collision_mask = 1 | 4; q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		aim_point = hit.position if hit else from + dir * 150.0
	if combat.try_fire(dt, Input.is_action_pressed("fire") and swing_hook == null and not Game.input_locked, mzl, aim_point, dir):
		weapon_kick = maxf(weapon_kick, float(combat.fire_kick) if not _no_wfeel else 1.0)   # each weapon kicks its own amount
	_melee(dt, wish)

## a wide swing with a small lunge toward the nearest bot
func _melee(dt: float, wish: Vector3) -> void:
	melee_cd -= dt; combo_window -= dt
	# a press a moment early (mid-swing) is kept and fires when the swing allows, so combos flow
	melee_buf -= dt
	# (feel18: long enough to outlast the slam's 0.3 s recovery, so a press just after the shockwave swings)
	if Input.is_action_just_pressed("melee") and not Game.input_locked:
		melee_buf = 0.35 if _feel else 0.2
		if melee_cd > melee_buf: melee_nope = 0.3   # melee202: pressed while the wrench cools (the HUD nudges its gauge)
	melee_nope -= dt
	var melee_go := melee_buf > 0.0 and melee_cd <= 0.0
	if melee_go: melee_buf = 0.0
	if melee_go and slam == 0 \
			and not grounded and not riding and swing_hook == null and velocity.y < 4.0 and not _no_slam and _slam_ok():
		# high in the air: the swing becomes a slam (hang a beat, plunge, shockwave on landing)
		slam = 1; slam_t = 0.14; spin_t = 0.3; melee_cd = 0.3; melee_cd_max = 0.3; combo = 0
		slam_target = _slam_pick()
		Snd.play("melee_swing", -1, 0.05, 0.0); Snd.play("dash", -4, 0.0, 0.0, 0.8)
	elif melee_go and slam == 0:
		combo = combo + 1 if combo_window > 0.0 and combo < 3 else 1
		var fin := combo == 3
		# melee202: the wrench starts slow and gets faster with parts (player/wrench_kit.gd)
		var wk: Dictionary = WrenchKit.stats()
		melee_cd = wk.fin_cool if fin else wk.cool; melee_cd_max = melee_cd
		combo_window = 0.0 if fin else wk.cool + 0.36
		melee_hit = M330.delay(combo, fin); melee_t = 0.42 if fin else 0.32; M330.begin(combo, fin, wk.reach)   # melee330: the sweep starts
		if fin: spin_t = 0.3
		else: twist = 0.55 if combo == 1 else -0.65
		if apol: apol.melee_start(combo)
		else: anim.play("melee", 0.04); anim.seek(0.0, true); cur_anim = "melee"
		Snd.play("melee_swing", -3 + (1.0 if fin else 0.0), 0.08, 0.0)
		var nt: Node3D = C24.melee_pick(self, combat, (4.0 if fin else 3.4) + wk.reach, wish, melee_last if is_instance_valid(melee_last) else null) if C24.wrench_aim \
			else combat.nearest_target(global_position, (4.0 if fin else 3.4) + wk.reach)
		melee_last = nt
		if nt:
			var d: Vector3 = nt.center() - global_position
			var was := face_yaw
			face_yaw = atan2(d.x, d.z)
			if _feel: yaw_pop = clampf(yaw_pop + angle_difference(face_yaw, was), -PI, PI)
		var lunge := 7.5 if fin else (5.0 if combo == 1 else 5.8)
		var fwd := Vector3(sin(face_yaw), 0, cos(face_yaw))
		if grounded:
			var keep := Vector3(velocity.x, 0, velocity.z).dot(fwd)
			velocity.x = fwd.x * maxf(keep, 0.0) * 0.4 + fwd.x * lunge; velocity.z = fwd.z * maxf(keep, 0.0) * 0.4 + fwd.z * lunge
		else:
			velocity += fwd * lunge * 0.6
			if velocity.y < 0.0: velocity.y *= 0.4   # swings hang Vesk in the air a moment
	if M330.active: M330.step(self, combat, dt)
	if melee_hit > 0.0:
		melee_hit -= dt
		if melee_hit <= 0.0 and not M330.ON:
			combat.melee(global_position, Vector3(sin(face_yaw), 0, cos(face_yaw)), combo)

## combat24 (`--no-swing-cancel`): a dash or jump in a wrench swing's recovery (the hit already landed) ends it,
## and the next swing is ready 0.1 s later instead of after the rest of the cool-down (0.6 s after a finisher).
## melee202: with the slow wrench the cancel still ends the swing at once, but the cool-down keeps running
## (`--old-melee` puts the 0.1 s back).
func _swing_cancel() -> void:
	if not C24.swing_cancel or melee_hit > 0.0 or slam != 0 or melee_cd <= 0.1: return
	if WrenchKit.old(): melee_cd = 0.1
	melee_t = minf(melee_t, 0.05)
	if combo >= 3: combo = 0
	C24.stats.cancels += 1
	A35.swing_cancel()
	preload("res://scripts/level/vesksnd401/vesksnd401.gd").swing_cancel()   # vesksnd401: the cut swing's whoosh does not ring on

func _post(dt: float) -> void:
	A35.contacts(self)     # audio35: running into a rope rail creaks it
	var gl := not grounded and not riding and velocity.y < 0.0 and jumps == 2 and Input.is_action_pressed("jump")
	if not O637.ON or riding or _loop_g: Snd.loop("grind_loop", riding, -6)      # o637: an off loop is told once
	if not O637.ON or gl or _loop_l: Snd.loop("glide", gl, -8)
	_loop_g = riding; _loop_l = gl
	cam.update(dt, self)
	_face(dt)
	_animate(dt)

# ---------- rails ----------
func _try_rail() -> void:
	# test where Vesk is now and half a step back along his motion, so a fast drop or a jump across
	# the rail can't slip between two physics frames; the catch box is a little generous on purpose
	var dt := get_physics_process_delta_time()
	if O637.ON and not _r_rails:
		if O637.CHECK: O637.note("rail", 0.0 if P498.rails(level.rails, global_position - velocity * dt * 0.5).is_empty() or not _catch_rail(global_position) else INF)
		return
	for p in [global_position, global_position - velocity * dt * 0.5]:
		if _catch_rail(p): return

func _catch_rail(p: Vector3) -> bool:
	for r: Dictionary in P498.rails(level.rails, p):     # phys498: those in reach
		if r.locked: continue
		if r == last_rail and last_rail_t > 0.0: continue
		var local: Vector3 = r.path.to_local(p)
		var off: float = r.curve.get_closest_offset(local)
		var q: Vector3 = r.path.to_global(r.curve.sample_baked(off))
		var dy := p.y - q.y
		var falling := velocity.y < -1.0
		if dy < (-0.8 if falling else -0.55) or dy > preload("res://scripts/level/grind315/grind315.gd").dy_top(r, p, q, falling): continue   # grind315: wider just after a hop
		if Vector2(p.x - q.x, p.z - q.z).length() > (1.4 if not grounded else 1.0): continue
		if velocity.y > 2.0 and p.y < q.y: continue
		var t0: Vector3 = r.curve.sample_baked(clampf(off - 0.3, 0, r.length))
		var t1: Vector3 = r.curve.sample_baked(clampf(off + 0.3, 0, r.length))
		var along := velocity.dot((r.path.global_transform.basis * (t1 - t0)).normalized())
		# standing near an end with no clear direction: don't snap on and get carried back along it
		if absf(along) <= 1.0 and grounded and (off < 2.0 or off > r.length - 2.0): continue
		if preload("res://scripts/level/s694/s694.gd").tail(self, r, off, along): continue   # s694: nothing left to ride, he runs on
		riding = true; rail = r; rail_off = off; rail_fresh = true
		rail_dir = signf(along) if absf(along) > 1.0 else (1.0 if off < r.length * 0.5 else -1.0)
		rail_speed = maxf(12.0, absf(along))
		jumps = 0; grounded = true
		return true
	return false

func _rail_tangent() -> Vector3:
	var a: Vector3 = rail.curve.sample_baked(clampf(rail_off - 0.3, 0, rail.length))
	var b: Vector3 = rail.curve.sample_baked(clampf(rail_off + 0.3, 0, rail.length))
	return (rail.path.global_transform.basis * (b - a)).normalized()

func _step_rail(dt: float) -> void:
	var tan := _rail_tangent()
	rail_speed = clampf(rail_speed - tan.y * rail_dir * 14.0 * dt, 10.0, 29.0)
	if rail_speed > 22.0: rail_speed = lerpf(rail_speed, 22.0, 1.0 - exp(-1.2 * dt))
	rail_off += rail_dir * rail_speed * dt
	var done: bool = rail_off <= 0.0 or rail_off >= rail.length
	var q: Vector3 = rail.path.to_global(rail.curve.sample_baked(clampf(rail_off, 0, rail.length)))
	var before := global_position
	global_position = q + Vector3(0, 0.13, 0)
	if rail_fresh:
		rail_fresh = false
		# the catch snaps Vesk sideways/up onto the rail: keep his body where it was and ease it on
		if not _no_snap_smooth:
			var off := before - global_position
			off -= tan * off.dot(tan)
			off += preload("res://scripts/level/grind495/grind495.gd").snap(self, before - global_position, tan, dt)   # grind495: caught short of the start, ease the skip forward too
			vis_off = (vis_off + off).limit_length(1.6)
	velocity = tan * rail_dir * rail_speed
	grounded = true; jumps = 0; coyote = preload("res://scripts/level/jump333/jump333.gd").rail_coyote() + preload("res://scripts/level/f887/f887.gd").late(self)   # jump333: 0.15 like the ground (f887: a frame more on a slow PC)
	if Vector2(velocity.x, velocity.z).length() > 2.0:
		# camera polish: you can look around on a rail; it swings back behind the ride after a short idle
		var idle_k: float = clampf((cam.look_idle - 0.5) / 0.8, 0.0, 1.0) if cam.get("polish") else 1.0
		cam.yaw += angle_difference(cam.yaw, atan2(velocity.x, velocity.z)) * (1.0 - exp(-1.1 * dt)) * idle_k
		preload("res://scripts/level/grind495/grind495.gd").view(self, dt)   # grind495: and quicker toward the line ahead on a bend
	if done:
		last_rail = rail; last_rail_t = 1.2
		riding = false; rail_cool = 0.45; velocity.y += 3.0; grounded = false; jumps = 1; S497.rail_off()
		carry_t = 0.0 if _no_flow else 0.7
		preload("res://scripts/level/rail496/rail496.gd").ends(self)   # rail496: stick at rest, he lands clear of a wall past the end
		H81.begin(self)

# ---------- swing hooks ----------
func _find_hook() -> Node3D:
	if level == null or swing_hook: return null
	if O637.ON and not _r_hooks:
		if O637.CHECK: O637.note("hook", 0.0 if H153.find(self, level) == null else INF)
		return null
	if H153.on(): return H153.find(self, level)
	var best: Node3D = null
	var bs := INF
	var look: Vector3 = cam.aim_dir(); look.y = 0; look = look.normalized()
	for h in level.hooks:
		var d: Vector3 = h.global_position - global_position
		var dist := d.length()
		if dist > HOOK_RANGE or dist < 4.0 or d.y < 1.5: continue
		var facing := Vector3(d.x, 0, d.z).normalized().dot(look)
		if facing < 0.2: continue
		var s := dist * (1.6 - facing)
		if s < bs: bs = s; best = h
	return best

func _start_swing(h: Node3D) -> void:
	var d := h.global_position - global_position
	S661.begin(self)
	if S232.start(self, h): return   # swing232: a chained swing carries the release speed into the arc
	if S380.chain(self, h): return   # swing380: a chained press under the hook / after losing speed keeps his speed
	if preload("res://scripts/level/swing502/swing502.gd").start(self, h): return   # swing502: a first press under the hook keeps his speed too (--no-swing502)
	s232 = {"last": h}
	swing_hook = h; swing_t = 0.0; swing_t0 = 0.0; swing_L = d.length()
	swing_dirv = Vector3(d.x, 0, d.z).normalized()
	swing_A = atan2(Vector2(d.x, d.z).length(), d.y)
	# carry the run into the swing: start the arc where its speed matches how fast Vesk was already moving
	# toward the hook (instead of stalling at the top), and ease his body over the small step that makes.
	# The release point is the same, so where the swing throws him is unchanged. `--no-swing-carry`
	if not _no_swing_carry:
		var v_in := maxf(0.0, Vector3(velocity.x, 0, velocity.z).dot(swing_dirv))
		var top := swing_A * PI / SWING_T * swing_L
		if top > 1.0 and v_in > 1.0:
			var k0 := minf(asin(clampf(v_in * 0.8 / top, 0.0, 1.0)) / PI, 0.16)
			swing_t = k0 * SWING_T; swing_t0 = swing_t
			var th := -swing_A * cos(PI * k0)
			var at := h.global_position + swing_dirv * swing_L * sin(th) + Vector3(0, -swing_L * cos(th), 0)
			if not _no_snap_smooth: vis_off = (vis_off + global_position - at).limit_length(1.6)
	S463.tune(self, h)   # swing463: a short arc on a route's last hook is raised (up to his own speed) to reach the landing
	S661.start(self, h)   # s661: a chained press beside a route's last hook swings along his travel, not sideways

func _step_swing(dt: float, let_go: bool) -> bool:
	swing_t += dt
	var rel_k: float = preload("res://scripts/level/swing495/swing495.gd").rel_k(self, RELEASE)   # swing495: a last swing that would overshoot its landing lets go later in the arc
	var k := minf(swing_t / SWING_T, rel_k)
	var th := -swing_A * cos(PI * k)
	var N := swing_hook.global_position
	global_position = S380.ride(self, S661.pivot(self, N) + swing_dirv * swing_L * sin(th) + Vector3(0, -swing_L * cos(th), 0), k)   # swing380: the body rides the launch deck, not through it
	preload("res://scripts/level/swing613/swing613.gd").fix(self, k)   # swing613: the drawn body clears what the arc passes through (look only, --no-swing613)
	var w := swing_A * PI / SWING_T * sin(PI * k)
	var sp := minf(16.0, swing_L * w)
	velocity = swing_dirv * cos(th) * sp + Vector3(0, sin(th) * sp, 0)
	var hand := S380.hand(self) + preload("res://scripts/level/swing613/swing613.gd").drawn(self)   # swing380: the rope leaves from the drawn body's hand (swing613: as drawn)
	rope.visible = true
	# the line shoots out to the hook over the first moment instead of appearing whole
	var tip := N if _no_snap_smooth else hand.lerp(N, smoothstep(0.0, 0.09, swing_t - swing_t0))
	preload("res://scripts/level/fix399/fix399.gd").rope(self, hand, tip, N)   # fix399: the drawn rope wraps an edge it would cut
	if k >= rel_k or (let_go and swing_t - swing_t0 > 0.25):
		swing_hook = null; rope.visible = false
		velocity.y += 4.0
		velocity += Vector3(velocity.x, 0, velocity.z).normalized() * 2.0
		return true
	return false

# ---------- facing + procedural animation ----------
func _face(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	var target := face_yaw
	var aiming := aim_hold > 0.0
	if aiming:
		var ad := aim_point - global_position
		target = atan2(ad.x, ad.z) - asin(clampf(0.3 / maxf(Vector2(ad.x, ad.z).length(), 0.8), -0.6, 0.6)) if Vector2(ad.x, ad.z).length() > 0.8 else cam.yaw
	elif hv.length() > 0.8: target = atan2(hv.x, hv.y)
	var prev := face_yaw
	if A108.off: face_yaw += angle_difference(face_yaw, target) * (1.0 - exp(-(20.0 if aiming else 13.0) * dt))
	else: face_yaw = A108.ease_yaw(face_yaw, target, 20.0 if aiming else 13.0, 20.0, dt)   # anim108: same ease, capped at ~1150 deg/s
	turn_rate = lerpf(turn_rate, angle_difference(prev, face_yaw) / maxf(dt, 1e-4), 1.0 - exp(-10.0 * dt))
	spin_t = maxf(0.0, spin_t - dt)
	twist = lerpf(twist, 0.0, 1.0 - exp(-11.0 * dt))
	yaw_pop *= exp(-(22.0 if A108.off else 17.0) * dt)
	if A108.off: twist_shown = twist
	else: twist_shown = A108.ease_yaw(twist_shown, twist, 40.0, 16.0, dt)   # anim108: the swing wind-up turn eases in (~35 ms) instead of popping
	model.rotation.y = face_yaw + yaw_pop + twist_shown - TAU * (1.0 - smoothstep(0.0, 0.3, spin_t)) * (1.0 if spin_t > 0.0 else 0.0)

const GP417 = preload("res://scripts/level/gunpose417/gunpose417.gd")

## Holds the blaster out front with the right arm (the animation set has no gun-holding clips):
## the upper arm hangs slightly forward and the forearm and hand point where Vesk aims.
func _pose_gun_arm(dt: float, aiming: bool) -> void:
	if arm_bones.size() < 3 or arm_bones[0] < 0: return
	var want := 0.0 if (melee_t > 0.0 or swing_hook or riding) else 1.0
	want = GP417.want(self, want)   # gunpose417: the blaster stays out on rails
	arm_hold = lerpf(arm_hold, want, 1.0 - exp(-GP417.arm_rate(self, arm_hold, want) * dt))   # gunpose417: a shot raises the arm at once
	if arm_hold < 0.02: return
	var p := pitch_s * 0.8 + (0.0 if aiming else -0.15)
	p += W138.arm_pitch()   # weapon138: the spring
	if not _no_wfeel: p += minf(weapon_kick, 2.0) * 0.12   # recoil: the forearm and hand jerk up and settle
	var dirs := [Vector3(-0.18, -0.8, 0.45).normalized(), Vector3(0.12, sin(p), cos(p)).normalized(), Vector3(0.05, sin(p), cos(p)).normalized()]
	if _dome:   # the suit is wide: elbow out past the chest plate and turbine so the blaster shows beside him
		dirs = [Vector3(-0.85, -0.42, 0.3).normalized(), Vector3(-0.08, sin(p), cos(p)).normalized(), Vector3(-0.02, sin(p), cos(p)).normalized()]
	if O637.ON:
		var o_ids: Array = arm_bones.slice(0, 3) if O637.CHECK else []
		var o_was := O637.locals(skel, o_ids) if O637.CHECK else []
		var pq := skel.get_bone_global_pose(skel.get_bone_parent(arm_bones[0])).basis.get_rotation_quaternion()
		for k in 3:
			var i: int = arm_bones[k]
			var g := pq * skel.get_bone_pose_rotation(i)
			var y := (g * Vector3.UP).normalized()
			if y.cross(dirs[k]).length() > 1e-4: g = Quaternion(y, y.slerp(dirs[k], arm_hold).normalized()) * g
			g = g.normalized()
			skel.set_bone_pose_rotation(i, pq.inverse() * g)
			pq = g
		if not O637.CHECK: GP417.bend(self, dt); return
		var o_new := O637.locals(skel, o_ids); var o_a := O637.joints(skel, o_ids)
		O637.put(skel, o_ids, o_was)
		_gun_arm_old(dirs)
		O637.compare("gun arm pose", O637.joints(skel, o_ids), o_a)
		O637.put(skel, o_ids, o_new)
	else: _gun_arm_old(dirs)
	GP417.bend(self, dt)   # gunpose417: the barrel meets the aim line

func _gun_arm_old(dirs: Array) -> void:
	var parent_b := skel.get_bone_global_pose(skel.get_bone_parent(arm_bones[0])).basis.orthonormalized()
	for k in 3:
		var i: int = arm_bones[k]
		var anim_g := (parent_b * Basis(skel.get_bone_pose_rotation(i))).orthonormalized()
		var cur_y := anim_g.y.normalized()
		var q := Quaternion(cur_y, cur_y.slerp(dirs[k], arm_hold).normalized()) if cur_y.cross(dirs[k]).length() > 1e-4 else Quaternion()
		var tgt := (Basis(q) * anim_g).orthonormalized()
		skel.set_bone_pose_rotation(i, (parent_b.inverse() * tgt).get_rotation_quaternion())
		parent_b = tgt

func _play(n: String, blend := 0.15, spd := 1.0) -> void:
	anim.speed_scale = spd
	if n != cur_anim:
		blend = A108.fb(cur_anim, n, blend)
		cur_anim = n
		anim.play(n, blend)

var _rest_ids: Array = []
var _fur_lit := true
func _animate(dt: float) -> void:
	m496.plain()   # move496: every layer below starts from the body without its lean
	anim_t += dt
	var aiming := aim_hold > 0.0
	if face: _pilot_face(aiming)
	var speed := Vector2(velocity.x, velocity.z).length()
	var run := minf(1.0, speed / 7.0)
	var vy := velocity.y
	var dashing := dash_t > 0.0 or long_jump
	melee_t = maxf(0.0, melee_t - dt)
	land_play = maxf(0.0, land_play - dt)
	if land_t > 0.55 and land_play <= 0.0 and grounded and speed < 4.0: land_play = 0.3
	# feel18: once he runs on out of a big landing, drop the crouch clip (no skating in the landing pose)
	if _feel and land_play > 0.0 and speed > 2.5: land_play = 0.0
	# pick the animation for what Vesk is doing
	if apol: apol.pick(dt)
	elif melee_t > 0.0: _play("melee", 0.06, 3.0)
	elif vault_dur > 0.0: _play("jump", 0.06, 1.5)
	elif swing_hook: _play("swing", 0.12)
	elif riding: _play("grind", 0.15)
	elif dashing and not grounded: _play("dash", 0.08)
	elif dash_t > 0.0 or sliding: _play("dash", 0.05)
	elif not grounded:
		if jumps == 2 and vy < 0.0 and Input.is_action_pressed("jump"): _play("glide", 0.2)
		elif vy > 1.0: _play("jump", 0.08)
		else: _play("fall", 0.25)
	elif land_play > 0.0: _play("land", 0.05)
	elif speed > 0.6: _play("run", 0.12, clampf(speed / 8.4, 0.6, 1.7))
	else: _play("idle", 0.2)
	# bones we add to procedurally go back to rest first, so clips that don't key them can't let our offsets pile up
	if _rest_ids.is_empty(): _rest_ids = ([bones.get("pelvis", -1), bones.get("spine", -1), bones.get("chest", -1), bones.get("neck", -1), bones.get("head", -1)] + arm_bones).filter(func(i): return i >= 0)
	for i: int in _rest_ids: skel.reset_bone_pose(i)
	anim.advance(dt)
	# aim: lean the upper body toward the crosshair (or hold the blaster low when not shooting)
	var aim_pitch: float = cam.pitch if aiming else -0.25
	pitch_s = lerpf(pitch_s, aim_pitch, 1.0 - exp(-(20.0 if aiming else 8.0) * dt))
	# rotate about the model's sideways axis, expressed in each bone's own frame (the bones' rest axes vary)
	for b in ["spine", "chest"]:
		var i: int = bones[b]
		if i < 0: continue
		var gb := skel.get_bone_global_pose(i).basis.orthonormalized()
		var ax := (gb.inverse() * Vector3.RIGHT).normalized()
		skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(ax, -pitch_s * 0.5))
	if apol: apol.bones_post(dt)
	if a55: a55.pose(dt)
	if v130: v130.pose(dt)
	_pose_gun_arm(dt, aiming)
	# body: bank into turns, squash on landing
	lean = lerpf(lean, clampf(-turn_rate * 0.09 * maxf(run, 0.3), -0.35, 0.35), 1.0 - exp(-10.0 * dt))
	if riding or swing_hook: lean = lerpf(lean, 0.0, 1.0 - exp(-12.0 * dt))
	# flinch: rock back away from the hit and flash red for a moment
	hurt_t = maxf(0.0, hurt_t - dt)
	var fl := sin(clampf(hurt_t / 0.35, 0.0, 1.0) * PI) * 0.35
	if VH448.ON: fl = VH448.pitch(self, dt)   # vhit448: tips away from the hit, sized by tier; none while aiming / locked
	if not O637.ON or hurt_t > 0.0 or _fur_lit:
		_fur_lit = hurt_t > 0.0
		for m in fur_mats: (m as StandardMaterial3D).emission_energy_multiplier = (hurt_t / 0.35) * preload("res://scripts/level/flash503/flash503.gd").vesk_peak(1.6)   # flash503
	flip_t = maxf(0.0, flip_t - dt)
	if grounded or riding or swing_hook: flip_t = 0.0
	var flip := TAU * smoothstep(0.42, 0.0, flip_t) if flip_t > 0.0 else 0.0
	# lean into speeding up, rock back a touch when stopping, and lean back hard through a skid
	var hv := Vector2(velocity.x, velocity.z)
	var acc := (hv - _prev_hv) / maxf(dt, 1e-4)
	_prev_hv = hv
	var fwd2 := Vector2(sin(face_yaw), cos(face_yaw))
	skid_t = maxf(0.0, skid_t - dt)
	_start_cd -= dt
	var acc_to := 0.0
	if grounded and not riding and swing_hook == null and dash_t <= 0.0 and not _no_body_lean:
		acc_to = clampf(acc.dot(fwd2) * 0.004, -0.12, 0.14)
		if skid_t > 0.0: acc_to = -0.3
	acc_lean = lerpf(acc_lean, acc_to, 1.0 - exp(-(14.0 if skid_t > 0.0 else 8.0) * dt))
	if skid_t > 0.0 and grounded and not _no_move_fx:
		skid_puff -= dt
		if skid_puff <= 0.0:
			skid_puff = 0.07
			FX.dust(global_position + Vector3(fwd2.x, 0, fwd2.y) * 0.25, 2, 0.55, Vector3.UP, 60.0)
	slide_vis = lerpf(slide_vis, 1.0 if low else 0.0, 1.0 - exp(-14.0 * dt))
	# the slide clip already lies back; the old dash-clip slide needs the whole body tipped
	var slide_tip := F1157.slide_tip(self, 0.2 if apol and apol.ok and sliding else 0.75, dt)   # f1157: the same on the way out of the slide
	# vault: tip forward over the wrench and swing the legs out to one side
	var vk := sin(PI * clampf(vault_t / vault_dur, 0.0, 1.0)) if vault_dur > 0.0 else 0.0
	body.rotation = Vector3(-fl + flip + acc_lean - slide_vis * slide_tip + vk * 0.35, 0, lean + vk * 0.5 + (VH448.roll(self) if VH448.ON else 0.0))
	vis_off *= exp(-12.0 * dt)
	model.position = vis_off + Vector3(0, -0.1 * slide_vis, 0) + preload("res://scripts/level/swing613/swing613.gd").drawn(self, dt)   # swing613
	# the flip turns about Vesk's middle, not his feet
	var piv := Vector3(0, 0.85, 0)
	body.position = piv - Basis.from_euler(body.rotation) * piv if flip != 0.0 else Vector3.ZERO
	body.scale = Vector3(1 + land_t * 0.08, 1 - land_t * 0.1, 1 + land_t * 0.08)
	if apol: apol.body_post(dt)
	if a55: a55.body_fx(dt)
	if v130: v130.body_fx(dt)
	if _dome and (grounded or riding): _keep_feet_up()
	preload("res://scripts/level/grind495/grind495.gd").body(self, dt)   # grind495: pitched with the rail, banked into its bends
	m496.body(dt)   # move496: tips over a ledge, unwinds a cut flip
	m495.pose(dt)   # move495: planted feet hold their spot, strides match the speed
	m496.pose(dt)   # move496: hands on the lip / the wall, blaster up when there is no room
	_update_weapon(dt)
	_update_jets(dt)

## Dome hero: some of his clips (the dash/slide and the end of the landing crouch) drop the hips further than his
## short legs allow, so his boots went through the floor. While he stands on something, lift the hips by however far
## the lowest foot has sunk below its rest height (skeleton space, so body squash and tilt don't matter). Never lowers.
var _feet: Array[int] = []
var _feet_rest := 0.0
func _keep_feet_up() -> void:
	var pv: int = bones.get("pelvis", -1)
	if pv < 0: return
	if _feet.is_empty():
		_feet_rest = INF
		for n in ["foot.L", "foot.R", "mixamorig_LeftToeBase", "mixamorig_RightToeBase", "mixamorig:LeftToeBase", "mixamorig:RightToeBase"]:
			var i := skel.find_bone(n)
			if i >= 0: _feet.append(i); _feet_rest = minf(_feet_rest, skel.get_bone_global_rest(i).origin.y)
		if _feet.is_empty(): _feet.append(-1)
	if _feet[0] < 0: return
	var lo := INF
	for i in _feet: lo = minf(lo, skel.get_bone_global_pose(i).origin.y)
	var sink := _feet_rest - lo
	if sink > 0.0: skel.set_bone_pose_position(pv, skel.get_bone_pose_position(pv) + Vector3(0, sink, 0))

# ---------- weapons in hand ----------
const G784 := preload("res://scripts/level/g784/g784.gd")
const G1086 := preload("res://scripts/level/g1086/g1086.gd")
const WEAPON_MODELS := { arc_lancer = "res://models/wpn_lancer.glb", scatter_bloom = "res://models/wpn_scatter.glb", thump_lobber = "res://models/wpn_lobber.glb",
	seeker_hive = "res://models/wpn_seeker.glb" }

func _build_weapons() -> void:
	gun_bone = skel.find_bone("gun")
	if gun_bone < 0: return
	# find which axis of the gun bone points up on the model, so attached guns sit upright
	var rest := skel.get_bone_global_rest(gun_bone)
	var up_s := (skel.global_transform.basis.inverse() * Vector3.UP).normalized()
	var best := -2.0
	for ax in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var d: float = (rest.basis * ax).normalized().dot(up_s)
		if d > best: best = d; gun_up_axis = ax
	for id in WEAPON_MODELS:
		if not ResourceLoader.exists(WEAPON_MODELS[id]): continue
		var holder := Node3D.new(); holder.name = "Wpn_" + id; holder.top_level = true; holder.visible = false
		body.add_child(holder)
		var m: Node3D = load(WEAPON_MODELS[id]).instantiate()
		holder.add_child(m)
		preload("res://scripts/level/gun506/gun506.gd").finish(m)     # gun506: worn paint and metal instead of flat plastic
		if _dome: G784.finish(holder, m, id)     # g784: a handle where his hand is, parts that touch
		_shadows(holder)
		holder.set_meta("muzzle", m.find_child("muzzle_*", true, false))
		holder.set_meta("lv", 0)
		if _dome: m.scale = Vector3.ONE * 1.35   # the suit's big gauntlets dwarf Vesk-sized guns
		weapon_models[id] = holder
	if _dome: G1086.build(self)      # g1086: the wrench he swings
	# Arc Lancer level glow: coils that brighten with each level (gold and crackling at V5)
	lancer_fx = Node3D.new(); lancer_fx.top_level = true; lancer_fx.visible = false; body.add_child(lancer_fx)
	for i in 2:
		var tm := TorusMesh.new(); tm.inner_radius = 0.06; tm.outer_radius = 0.085; tm.rings = 16; tm.ring_segments = 8
		var mi := MeshInstance3D.new(); mi.mesh = tm; mi.position = Vector3(0, 0.02, 0.3 + i * 0.16); mi.rotation.x = PI / 2
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color.BLACK; mat.emission_enabled = true
		mat.emission = Color(0.45, 0.95, 1.0); mat.emission_energy_multiplier = 3.0
		mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lancer_fx.add_child(mi)

## Paints a weapon for its level: glow parts brighten V1-V4, V5 turns them gold and the gun grows.
func _weapon_look(holder: Node3D, id: String, lv: int) -> void:
	holder.set_meta("lv", lv)
	var c: Color = combat.weapon_color(id)
	var m: Material
	if G784.ON: m = G784.glow(c, 2.0 + lv * 1.2)
	else:
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color.BLACK; sm.emission_enabled = true
		sm.emission = c; sm.emission_energy_multiplier = 2.0 + lv * 1.2
		m = sm
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n.contains("glow") or n.begins_with("petal") or n.begins_with("tip_") or n.begins_with("bomb_") or (lv >= 5 and (n.begins_with("shell") or n == "drum_band" or n == "pod_ring")):
			mi.material_override = m
	holder.set_meta("scale", 1.0 + 0.03 * (lv - 1) + (0.08 if lv >= 5 else 0.0))
	G784.fit(holder)

## The gun bone's world transform, built from the animated hand and the gun bone's REST offset: some clip
## libraries carry stale sampled tracks on the non-deforming gun bone (the dome hero's put it ~22 m away).
func _gun_pose() -> Transform3D:
	var gb := gun_bone if gun_bone >= 0 else skel.find_bone("gun")
	var hand := skel.get_bone_parent(gb)
	var g := skel.get_bone_global_pose(hand) * skel.get_bone_rest(gb) if hand >= 0 else skel.get_bone_global_pose(gb)
	return skel.global_transform * g

var _gun_hand := -2      # o637: the gun bone's parent and its rest, kept
var _gun_rest := Transform3D.IDENTITY

func _update_weapon(dt: float) -> void:
	if gun_bone < 0 or combat == null: return
	held_weapon = combat.current
	weapon_kick = maxf(0.0, weapon_kick - dt * (9.0 if _no_wfeel else 7.0 + 4.0 * weapon_kick))
	if _gun_hand == -2: _gun_hand = skel.get_bone_parent(gun_bone); _gun_rest = skel.get_bone_rest(gun_bone)
	if O637.ON and GP417.ON and _dome and _gun_hand >= 0:
		_weapon_new()
		if O637.CHECK: _weapon_check()
	else: _weapon_old()
	G1086.step(self, dt)

## o637: _weapon_old for the dome hero: the hand and the body read once, a holder touched only when it changes
func _weapon_new() -> void:
	var hx := skel.global_transform * skel.get_bone_global_pose(_gun_hand)
	var t := hx * _gun_rest
	var f := t.basis.y.normalized()
	var right := body.global_transform.basis.y.normalized().cross(f).normalized()
	var up := f.cross(right).normalized()
	var b := Basis(right, up, f)
	var origin := hx.origin + hx.basis.orthonormalized() * GP417.SOCK - f * 0.07 * weapon_kick
	if not _no_wfeel and weapon_kick > 0.01: b = b.rotated(right, -0.1 * minf(weapon_kick, 2.0))   # the muzzle flips up a touch
	if W138.I != null:
		var w138 := W138.gun(b, origin, right, f)
		b = w138.basis; origin = w138.origin
	for id in weapon_models:
		var h: Node3D = weapon_models[id]
		var on: bool = id == held_weapon
		if h.visible != on: h.visible = on
		if not on: continue
		var lv: int = combat.level(id)
		if int(h.get_meta("lv")) != lv: _weapon_look(h, id, lv)
		h.global_transform = Transform3D(b.scaled(Vector3.ONE * float(h.get_meta("scale", 1.0))), origin)
	var glow := false
	if held_weapon == "arc_lancer":
		var llv: int = combat.level("arc_lancer")
		glow = llv >= 2
		if glow: _lancer_glow(Transform3D(b, t.origin), llv)
	if lancer_fx.visible != glow: lancer_fx.visible = glow

func _weapon_check() -> void:
	var at: Array = [_muzzle()]
	var look: Array = [lancer_fx.visible]
	for id in weapon_models: look.append(weapon_models[id].visible); at.append(weapon_models[id].global_transform if weapon_models[id].visible else Transform3D.IDENTITY)
	_weapon_old()
	var m: float = (at[0] as Vector3).distance_to(_muzzle()); var deg := 0.0
	var same: bool = look[0] == lancer_fx.visible
	var n := 1
	for id in weapon_models:
		var h: Node3D = weapon_models[id]
		if look[n] != h.visible: same = false
		elif h.visible:
			m = maxf(m, (at[n] as Transform3D).origin.distance_to(h.global_position))
			deg = maxf(deg, rad_to_deg((at[n] as Transform3D).basis.get_rotation_quaternion().angle_to(h.global_basis.get_rotation_quaternion())))
		n += 1
	O637.note("weapon", m if same else INF, deg)
	_weapon_new()

func _weapon_old() -> void:
	var t := _gun_pose()
	var f := t.basis.y.normalized()
	var up := body.global_transform.basis.y.normalized()
	var right := up.cross(f).normalized()
	up = f.cross(right).normalized()
	var b := Basis(right, up, f)
	var origin := t.origin - f * 0.07 * weapon_kick
	if _dome: origin -= body.global_transform.basis.x.normalized() * 0.22 - body.global_transform.basis.y.normalized() * 0.08   # clear of the suit's gauntlet
	if _dome: origin = GP417.origin(self, t, origin)   # gunpose417: the socket rides the hand
	if not _no_wfeel and weapon_kick > 0.01:
		b = b.rotated(right, -0.1 * minf(weapon_kick, 2.0))   # the muzzle flips up a touch
	var w138 := W138.gun(b, origin, right, f)
	b = w138.basis; origin = w138.origin
	for id in weapon_models:
		var h: Node3D = weapon_models[id]
		h.visible = id == held_weapon
		if not h.visible: continue
		var lv: int = combat.level(id)
		if int(h.get_meta("lv")) != lv: _weapon_look(h, id, lv)
		h.global_transform = Transform3D(b.scaled(Vector3.ONE * float(h.get_meta("scale", 1.0))), origin)
	# the Arc Lancer is skinned into the hero mesh: fold it away while another gun is out
	var llv: int = combat.level("arc_lancer")
	lancer_fx.visible = held_weapon == "arc_lancer" and llv >= 2
	if lancer_fx.visible: _lancer_glow(Transform3D(b, t.origin), llv)

func _lancer_glow(at: Transform3D, llv: int) -> void:
	lancer_fx.global_transform = at if not (G784.ON and _dome) else G784.coils(weapon_models["arc_lancer"])      # g784: round the barrel, not beside it
	var hot: float = combat.heat
	for c in lancer_fx.get_children():
		var mat: StandardMaterial3D = c.material_override
		mat.emission = combat.weapon_color("arc_lancer").lerp(Color(1, 0.35, 0.2), hot * hot)
		mat.emission_energy_multiplier = 1.5 + llv * 1.0 + (preload("res://scripts/level/a11y495/a11y495.gd").flicker() * 4.0 if llv >= 5 else 0.0)

# ---------- jetpack flames ----------
const JF425 = preload("res://scripts/level/jetfx425/jetfx425.gd")
const J436 = preload("res://scripts/level/jet436/jet436.gd")
func _build_flames() -> void:
	chest_bone = skel.find_bone("chest")
	if chest_bone < 0: return
	var rest_chest := skel.get_bone_global_rest(chest_bone)
	var skel_in_body := body.global_transform.affine_inverse() * skel.global_transform
	flame_mat_core = _flame_mat(Color(0.85, 0.97, 1.0), 6.0)
	flame_mat_outer = _flame_mat(Color(0.25, 0.8, 1.0), 3.5)
	flame_mat_outer.albedo_color.a = 0.55
	var spark_mat := _flame_mat(Color(0.5, 0.95, 1.0), 4.0)
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark_mat.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color.WHITE); gr.set_color(1, Color(1, 1, 1, 0)); g.gradient = gr
	spark_mat.albedo_texture = g
	for sx in [-1, 1]:
		var nz := HeroPick.nozzle()
		var nozzle_body := Transform3D(Basis(Vector3.RIGHT, HeroPick.nozzle_tilt()), Vector3(nz.x * sx, nz.y, nz.z))
		jet_offsets.append(rest_chest.affine_inverse() * skel_in_body.affine_inverse() * nozzle_body)
		var pivot := Node3D.new(); pivot.top_level = true; body.add_child(pivot)
		var core := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.05; cm.bottom_radius = 0.0; cm.height = 0.5; cm.radial_segments = 12; cm.rings = 1
		core.mesh = cm; core.position.y = -0.25; core.material_override = flame_mat_core
		var outer := MeshInstance3D.new(); var om := CylinderMesh.new()
		om.top_radius = 0.08; om.bottom_radius = 0.012; om.height = 0.75; om.radial_segments = 12; om.rings = 1
		outer.mesh = om; outer.position.y = -0.37; outer.material_override = flame_mat_outer
		preload("res://scripts/level/g964/g964.gd").flame(core, flame_mat_core); preload("res://scripts/level/g964/g964.gd").flame(outer, flame_mat_outer)      # g964: soft sides (PC)
		for mi in [core, outer]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(mi)
		var p := CPUParticles3D.new()
		var q := QuadMesh.new(); q.size = Vector2(0.09, 0.09); p.mesh = q; p.material_override = spark_mat
		p.amount = 28; p.lifetime = 0.32; p.local_coords = false; p.emitting = false
		p.direction = Vector3(0, -1, 0); p.spread = 14.0
		p.initial_velocity_min = 5.0; p.initial_velocity_max = 9.0
		p.gravity = Vector3(0, 2.0, 0); p.damping_min = 4.0; p.damping_max = 8.0
		p.scale_amount_min = 0.6; p.scale_amount_max = 1.5
		var cr := Curve.new(); cr.add_point(Vector2(0, 1)); cr.add_point(Vector2(1, 0)); p.scale_amount_curve = cr
		var ramp := Gradient.new(); ramp.set_color(0, Color(1, 1, 1, 1)); ramp.set_color(1, Color(0.2, 0.6, 1.0, 0.0)); p.color_ramp = ramp
		pivot.add_child(p)
		pivot.scale = Vector3.ONE * 0.01
		flames.append({ pivot = pivot, core = core, outer = outer, sparks = p })

func _flame_mat(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r * e * 0.25, c.g * e * 0.25, c.b * e * 0.25, 1.0)
	return m

## Flames fire on jumps (a puff), the double jump and long jump (big bursts), the dash (a burst
## angled back) and burn steady while gliding.
func _update_jets(dt: float) -> void:
	var vy := velocity.y
	if jumps >= 1 and _prev_jumps == 0 and vy > 4.0 and vy < 11.5 and not riding and swing_hook == null:
		jet_burst = maxf(jet_burst, 0.6)
	if jumps == 2 and _prev_jumps < 2: jet_burst = 1.15
	if dash_t > _prev_dash + 0.05: jet_burst = 1.0
	if long_jump and not _prev_long: jet_burst = 1.2
	jet_burst = maxf(jet_burst, JF425.burst(self))   # jetfx425: a brake puff before a hard landing
	jet_burst = maxf(jet_burst, J436.burst(self))   # jet436: the first jump after a rail exit puffs like a ground jump
	_prev_jumps = jumps; _prev_dash = dash_t; _prev_long = long_jump
	jet_burst = maxf(0.0, jet_burst - dt * 3.2)
	var gliding := not grounded and not riding and swing_hook == null and vy < 0.0 and jumps == 2 and Input.is_action_pressed("jump")
	var steady := 0.0
	if gliding: steady = 0.55
	if jet_t > 0.0: steady = maxf(steady, 0.9)
	if force_jets >= 0.0: steady = force_jets
	var target := maxf(steady, jet_burst)
	jet_power = lerpf(jet_power, target, 1.0 - exp(-(30.0 if target > jet_power else 10.0) * dt))
	var tilt_to := 1.05 if dash_t > 0.0 else (0.75 if long_jump and not grounded else 0.0)
	jet_tilt = lerpf(jet_tilt, tilt_to, 1.0 - exp(-14.0 * dt))
	for j in jets:
		var e637 := JF425.light(jet_power)   # jetfx425: eases in with the flame
		if not O637.ON or absf(e637 - j.light_energy) > 1e-4: j.light_energy = e637
		# browsers/phones: the two jet lights only switch on while the jets fire (each light is extra work per pixel)
		if _lite_jets: j.visible = jet_power > 0.05
	if chest_bone < 0: return
	var chest := skel.global_transform * skel.get_bone_global_pose(chest_bone)
	var fw := JF425.width(jet_power, dt)   # jetfx425: the width eases in and out (it popped at 0.04)
	for i in flames.size():
		var fl: Dictionary = flames[i]
		var pv: Node3D = fl.pivot
		var on := JF425.on(jet_power)
		var flick := 0.85 + randf() * 0.3
		var xf: Transform3D = chest * jet_offsets[i]
		xf.basis = xf.basis.orthonormalized() * Basis(Vector3.RIGHT, jet_tilt)
		if O637.ON:      # o637: turned and sized in one go; the sparks told only when they start or stop
			var sz := Vector3(fw, maxf(0.01, jet_power * flick * 1.3), fw) if on else Vector3.ONE * 0.01
			pv.global_transform = Transform3D(xf.basis * Basis.from_scale(sz), xf.origin)
			if O637.CHECK:
				var o_got := pv.global_transform
				pv.global_transform = xf; pv.scale = sz
				O637.note("flame", maxf(o_got.origin.distance_to(pv.global_position), maxf(maxf((o_got.basis.x - pv.global_basis.x).length(), (o_got.basis.y - pv.global_basis.y).length()), (o_got.basis.z - pv.global_basis.z).length())))
			var sk: CPUParticles3D = fl.sparks
			if sk.emitting != (jet_power > 0.3): sk.emitting = jet_power > 0.3
			continue
		pv.global_transform = xf
		pv.scale = Vector3(fw, maxf(0.01, jet_power * flick * 1.3), fw) if on else Vector3.ONE * 0.01
		(fl.sparks as CPUParticles3D).emitting = jet_power > 0.3
