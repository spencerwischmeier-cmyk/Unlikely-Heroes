extends Node
## swing380 probe (`--swing380-probe`, headless: --no-title --no-bots --no-cutscenes --no-capture --save=<x>; `--swing380-only=<chain>`,
## `--swing380-reps=N` (default 3), `--swing380-trace`).
## Human-like attempts at the four level 1 hook chains (the traversal table's start ledge and landing rect, as swing232's probe),
## each variant (foot / run / jump / dash / late / cam70 / camlag / chain / single) x reps with a little human jitter (the press
## 0 / 70 / 140 ms after the prompt shows, the start 0 / +12 / -12 deg off the heading). Real input: move_forward held, the
## hook press, jump, dash. Per attempt, besides success (landed in the chain's landing rect) it logs:
##   flips     the targeted hook changed between two hooks while a hook was in reach before the first press
##   rope_clip frames the drawn rope (hand to hook) passes through solid / swing frames
##   rope_gap  largest gap between the rope's hand end and the drawn body (the model is drawn at vis_off) (m)
##   body_clip swing frames Vesk's body overlaps solid (the arc is flown by setting the position)
##   lens_snap lens_jump frames over 1.5 m (the lens into his head and back)
##   lens_jump camera frames whose lens moved > 0.45 m more than Vesk did (a snap), during the swing and 0.5 s after
##   dv        speed change on the release frame (m/s); gain = peak flat speed in the 0.3 s after release - flat speed just before it
##   land      where he came down (landing spread per chain/variant)
##   prompt_bad frames the SWING prompt showed (a hook targeted) while a press there would not attach in 0.25 s
## Prints `[s380] ATT ...` per attempt, `[s380] CHAIN ...` per chain and `[s380] TOTAL ...`.
var _a493 := OS.get_cmdline_user_args().has("--no-pop493")   # pop493: read fix399's bent rope as drawn
var L
var trace := false
var ticks := false          # `--swing380-ticks`: every swing tick's camera state (snap485)
## `--swing380-tickcam` (snap485): read the lens and pivot as the tick left them (a sampler after every physics node),
## not whatever pose pc127 drew last. Without it the reads fall either side of pc127's per-frame pose (the last two tick
## poses blended by the frame's interpolation fraction), which depends on how many frames the box drew between ticks:
## a steady move then reads as a stall and a double step (half of the 0.45-1.2 m "jumps" were this).
## With it the lens is also judged against his drawn body (see _body).
## `--swing380-yaw-rate=R` (snap485): the probe's own camera turns (cam70's 70 deg, camlag's 60 deg) at most R rad/s
## instead of in one tick (0 = one tick, as before).
var tickcam := false
var yaw_rate := 0.0
var _smp: Node = null
class Sampler extends Node:
	var lens := Vector3.ZERO
	var piv := Vector3.ZERO
	func _ready() -> void: process_physics_priority = 100000
	func _physics_process(_dt: float) -> void:
		if Game.cam == null or Game.cam.get("camera") == null: return
		lens = (Game.cam.camera as Node3D).global_position
		piv = (Game.cam.pitch_node as Node3D).global_position
func _lens(cam: Camera3D) -> Vector3: return _smp.lens if _smp else cam.global_position
## the body the lens is judged against: with tickcam the drawn one (his position plus vis_off, the ease player.gd and
## swing463/swing380 use to hide a body snap at an attach), else his logical position as before
func _body(pl) -> Vector3: return pl.global_position + (pl.vis_off as Vector3) if tickcam else pl.global_position
func _piv() -> Vector3: return _smp.piv if _smp else (Game.cam.get("pitch_node") as Node3D).global_position
func _set_yaw(y: float, dt: float) -> void:
	if yaw_rate <= 0.0: Game.cam.yaw = y; return
	Game.cam.yaw = Game.cam.yaw + clampf(angle_difference(Game.cam.yaw, y), -yaw_rate * dt, yaw_rate * dt)
var only_case := ""
## `--swing497-after[=s]` (swing497): after the last touchdown keep running s (default 1.0) with the stick as it was (held), or
## released at touchdown with `--swing497-release`; a `[land]` line per tick (clip, vis_off, land_t, speeds, camera boom / pivot /
## lens) and an `[after]` summary per attempt (touchdown speeds, slide, stayed on the landing, camera dip and lens jumps, clips)
var after497 := 0.0
var release497 := OS.get_cmdline_user_args().has("--swing497-release")
var ticks497 := OS.get_cmdline_user_args().has("--swing497-ticks")
var path495 := OS.get_cmdline_user_args().has("--swing495-path")   # swing495: his flight after each release, every 4 ticks
var reps := 3
var still := ""
var still_ks: Array[float] = []
var still_sw := 1            # (swing496) `--swing496-still-swing=N`: the k stills on swing N
var still_after: Array[float] = []   # (swing496) `--swing496-after=t1;t2`: stills t s after the last release (the landing blend)
var shot := {}
## `--swing501-more` (swing501): apex (jump held, the press only at the top of the jump), fastfall (dropped 6 m above the launch
## edge moving out at 8 m/s, the press only once falling faster than 10 m/s), airdash (jump, an air dash at the top, the press as
## soon as the dash ends), early2nd (one press for the second hook 0.12 s into the first swing, then the normal press after the
## release). `--swing501-audit`: an [s501] line per attach (swing501_audit.gd: start height under the hook, reachable or not)
var cur_chain := ""
var letgo501 := OS.get_cmdline_user_args().has("--swing501-let-go")
var audit501 := OS.get_cmdline_user_args().has("--swing501-audit")
## `--no-swing502-probe`: the swing495 / swing501 press rules and start spots as they were (swing502: drop / late4 / jdrop press from a
## ledge they came down on, jdrop jumps at the edge, apex / airdash start from a floor with 1.2 m ahead of it)
var s502 := not OS.get_cmdline_user_args().has("--no-swing502-probe")
var pre502 := OS.get_cmdline_user_args().has("--swing502-pre")   # (swing502) his state every 3 ticks before each swing
var VARIANTS := ["foot", "run", "jump", "dash", "late", "cam70", "camlag", "chain", "single"]
## `--swing495-more` (swing495): also the slow and dropped ways in: drop1 / drop2 (ran off the launch edge without pressing, the
## press only once he has fallen 1 / 2.5 m under the deck: the "swing begins far too low" press), late4 (the first press only within
## 4 m of under the hook), jdrop (jumped off the launch edge, pressed once 1 m under the deck), late2nd (the second press 0.35 s after letting go of the first hook, not at once), walk (a 4.5 m/s run-in)
const CHAINS := ["hooks_gd_grove", "hooks_mast", "hooks_gardens", "hooks_docks"]
const JIT_PRESS := [0.0, 0.07, 0.14]
const JIT_YAW := [0.0, 12.0, -12.0]

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	L = get_parent()
	trace = OS.get_cmdline_user_args().has("--swing380-trace")
	ticks = OS.get_cmdline_user_args().has("--swing380-ticks")
	tickcam = OS.get_cmdline_user_args().has("--swing380-tickcam")
	yaw_rate = float(_arg("--swing380-yaw-rate", "0"))
	if tickcam: _smp = Sampler.new(); _smp.name = "S380Sampler"; add_child(_smp)
	for a in OS.get_cmdline_user_args():
		if a == "--swing497-after": after497 = 1.0
		elif a.begins_with("--swing497-after="): after497 = float(a.substr(17))
	only_case = _arg("--swing380-only", "")
	if OS.get_cmdline_user_args().has("--swing495-more"): VARIANTS = VARIANTS + ["drop1", "drop2", "late4", "late2nd", "jdrop", "walk"]
	if OS.get_cmdline_user_args().has("--swing501-more"): VARIANTS = VARIANTS + ["apex", "fastfall", "airdash", "early2nd"]
	reps = int(_arg("--swing380-reps", "3"))
	var st := _arg("--swing380-still", "")
	if st != "":
		still = st.get_slice(",", 0)
		for x in st.get_slice(",", 1).split(";"): still_ks.append(float(x))
		still_sw = int(_arg("--swing496-still-swing", "1"))
		for x in _arg("--swing496-after", "").split(";", false): still_after.append(float(x))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _floor(x: float, z: float, top: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 70.0, z)); q.collision_mask = 1
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.9: return Vector3.INF
	return h.position

func _ray(a: Vector3, b: Vector3, ex: Array = []) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = ex
	return not L.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _cases() -> Dictionary:
	var S := preload("res://scripts/level/layout/spread.gd")
	var mv := {}
	for k in ["dj", "dj_short", "glide", "sj", "hooks2", "run", "vault"]: mv[k] = []
	var cases := {}
	for f in preload("res://scripts/level/areas.gd").files():
		var sc: Script = load(f)
		if sc.has_method("traversal_cases"): cases.merge(sc.traversal_cases(mv), true)
	var out := {}
	for k in CHAINS:
		if not cases.has(k): continue
		var c: Array = cases[k].duplicate()
		if not (c.size() > 5 and c[5]):
			var o: Vector3 = S.at(c[0]) - c[0]
			c[0] = c[0] + o; c[4] = S.shift_rect(c[4], o)
		out[k] = c
	for k in out.keys():
		var c: Array = out[k]
		var bi := 0; var bd := 1e9
		for hi in L.hooks.size():
			var d: float = (L.hooks[hi].global_position as Vector3).distance_to(c[0])
			if d < bd: bd = d; bi = hi
		c.resize(8); c[5] = true; c[6] = 8.0; c[7] = bi
		if k == "hooks_gardens": c[4] = Rect2(-33, -47, 12, 12); c[3] = 6.8   # (as swing232: the swing lands on the cable car station)
		out[k] = c
	return out

## (swing502) what stops him: the nearest body within 0.8 m of his chest, any layer
func _what_body502(pl) -> String:
	var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.8; q.shape = sp
	q.transform = Transform3D(Basis(), pl.global_position + Vector3(0, 1.0, 0)); q.collision_mask = 0xFFFFFFFF; q.exclude = [pl.get_rid()]
	var out := ""
	for h in L.get_world_3d().direct_space_state.intersect_shape(q, 4):
		var o: Node = h.collider
		out += "%s/%s layer=%d " % [o.get_parent().name, o.name, (o as CollisionObject3D).collision_layer]
	return out

## (swing502) each hook seen from where the press rule was met: distance, height over him, facing (as `_find_hook`: 4..15 m, 1.5 m up, 0.2)
func _why502(pl) -> String:
	var look: Vector3 = pl.cam.aim_dir(); look.y = 0; look = look.normalized()
	var out := ""
	for hi in L.hooks.size():
		var d: Vector3 = (L.hooks[hi] as Node3D).global_position - pl.global_position
		if d.length() > 25.0: continue
		out += " h%d d=%.1f up=%.1f f=%.2f" % [hi, d.length(), d.y, Vector3(d.x, 0, d.z).normalized().dot(look)]
	return out

## (swing501) the floor ends within 1.2 m ahead (apex / airdash jump there, not only 3.5 m out: on the grove he ran off first)
func _edge(pos: Vector3, dir: Vector3) -> bool:
	var f := _floor(pos.x + dir.x * 1.2, pos.z + dir.z * 1.2, pos.y + 1.0)
	return f == Vector3.INF or f.y < pos.y - 1.0

var _shape: Shape3D = null
func _body_clip(pl) -> bool:
	if _shape == null:
		for c in pl.get_children():
			if c is CollisionShape3D: _shape = (c as CollisionShape3D).shape; _shape_xf = (c as CollisionShape3D).transform; break
	if _shape == null: return false
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _shape; q.transform = pl.global_transform * _shape_xf
	q.collision_mask = 1; q.exclude = [pl.get_rid()]; q.margin = -0.05
	return not L.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
var _shape_xf := Transform3D()
var _clips613 := OS.get_cmdline_user_args().has("--swing613-clips")
## swing613: the body as drawn (his position + vis_off + swing613's drawn offset) overlaps solid
func _drawn_clip613(pl) -> bool:
	if _shape == null: return _body_clip(pl)
	var off: Vector3 = (pl.vis_off as Vector3) + preload("res://scripts/level/swing613/swing613.gd").drawn(pl)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _shape; q.transform = pl.global_transform.translated(off) * _shape_xf
	q.collision_mask = 1; q.exclude = [pl.get_rid()]; q.margin = -0.05
	return not L.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## swing613: one line per clipping swing frame: k, the logical and drawn body, what it is in, and the contact (normal, depth)
func _clip613(pl, variant: String) -> void:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _shape; q.transform = pl.global_transform * _shape_xf
	q.collision_mask = 1; q.exclude = [pl.get_rid()]; q.margin = -0.05
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var ri: Dictionary = ss.get_rest_info(q)
	var pts: Array = ss.collide_shape(q, 8)
	var depth := 0.0
	for i in range(0, pts.size() - 1, 2): depth = maxf(depth, ((pts[i] as Vector3) - (pts[i + 1] as Vector3)).length())
	var nm := _what_body(pl)
	print("   [c613] %s hook %s k=%.2f pos=%s vis=%s n=%s depth=%.2f lift=%.2f in=%s" % [variant, str(pl.swing_hook.global_position.snapped(Vector3.ONE * 0.1)) if pl.swing_hook else "-", pl.swing_t / 1.05, pl.global_position.snapped(Vector3.ONE * 0.01), (pl.global_position + (pl.vis_off as Vector3)).snapped(Vector3.ONE * 0.01), (ri.get("normal", Vector3.ZERO) as Vector3).snapped(Vector3.ONE * 0.01), depth, float(pl.get_meta(&"s380_lift", 0.0)), nm])

func _attempt(pl, c: Array, variant: String, jp: float, jy: float) -> Dictionary:
	var start: Vector3 = c[0]
	var yaw: float = float(c[1]) + deg_to_rad(jy)
	var rect: Rect2 = c[4]
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var back := 0.0 if variant == "foot" else 5.0
	var sp: Vector3 = start - dir * back
	var fl := _floor(sp.x, sp.z, start.y + 1.0)
	if fl != Vector3.INF and absf(fl.y - start.y) < 0.6: sp = fl + Vector3(0, 0.05, 0)
	else: sp = start
	if s502 and (variant == "apex" or variant == "airdash" or variant == "jdrop"):
		# (swing502) they need ground to jump from: the rearmost floor point on the line from 5 m back to 6 m ahead of the start that
		# has floor 1.2 m ahead too (swing501 only backed off, and on gardens at 0 / -12 deg it backed into the clouds behind the deck)
		# (and on gardens the case's start is off the deck's corner: no floor on that line at all, so then lines beside it, nearest first)
		var side := Vector3(dir.z, 0, -dir.x); var got := false
		for so in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 2.5, -2.5, 3.0, -3.0]:
			for i in 23:
				var q: Vector3 = start + side * so + dir * (-5.0 + 0.5 * i)
				var fq := _floor(q.x, q.z, start.y + 1.0)
				if fq != Vector3.INF and absf(fq.y - start.y) < 0.6 and not _edge(fq, dir): sp = fq + Vector3(0, 0.05, 0); got = true; break
			if got: break
	elif variant == "apex" or variant == "airdash":   # (swing501) they need ground to jump from: back off an edge start onto the floor
		for i in 16:
			var fb := _floor(sp.x, sp.z, start.y + 1.0)
			if fb != Vector3.INF and absf(fb.y - start.y) < 0.6 and not _edge(fb, dir): sp = fb + Vector3(0, 0.05, 0); break
			sp -= dir * 0.5
	if trace and (variant == "apex" or variant == "airdash" or variant == "jdrop"): print("   [s502] %s start %s floor=%s edge=%s" % [variant, sp.snapped(Vector3.ONE * 0.1), _floor(sp.x, sp.z, start.y + 1.0), _edge(sp, dir)])
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}
	pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0; pl.slam = 0; pl.jumps = 0
	pl.global_position = sp; pl.velocity = Vector3.ZERO; pl.respawn_pos = start
	pl.face_yaw = yaw; pl.vis_off = Vector3.ZERO
	var cam_off := deg_to_rad(70.0) if variant == "cam70" else 0.0
	Game.cam.yaw = yaw + cam_off
	# hold him there until the camera has caught up with the teleport (else its catch-up reads as snaps)
	for i in 40:
		pl.global_position = sp; pl.velocity = Vector3.ZERO; Game.cam.yaw = yaw + cam_off
		await get_tree().physics_frame
	if variant == "fastfall":
		var edge := sp
		for i in 50:
			var e2 := sp + dir * (0.5 * i)
			var fe := _floor(e2.x, e2.z, start.y + 1.0)
			if fe == Vector3.INF or fe.y < start.y - 1.0: break
			edge = e2
		pl.global_position = edge - dir * 1.0 + Vector3(0, 6.0, 0); pl.velocity = dir * 8.0; pl.grounded = false
	var r := {variant = variant, ok = false, swings = 0, flips = 0, rope_clip = 0, rope_gap = 0.0, body_clip = 0, swing_frames = 0,
		lens_jump = 0, lens_snap = 0, unseen = 0, dv = [], gain = [], prompt_bad = 0, end = Vector3.ZERO, why = "", clip_at = "", rope_at = "", jump_at = ""}
	var t := 0.0; var last_press := -1.0; var swings := 0; var jumped := false; var dashed := false; var early_done := false; var dash_seen := false
	var fall_y: float = start.y - 25.0
	var ever_target := false; var rel_t := -1.0; var in_swing := false
	var pressed := false       # (swing496) a press was made before the first swing
	var late_r := float(_arg("--swing380-late", "7.0"))   # swing496: the "late" press within 7 m of under the hook (was 6.5: never met on gardens +12 deg)
	var prev_tgt: Node3D = null
	var seen_t := -1.0          # when a hook first showed (for the jittered press)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var prev_lens := _lens(cam) if cam else Vector3.ZERO
	var prev_pos: Vector3 = _body(pl)
	var watch := 0.0           # camera watched during the swing and 0.5 s after
	var v_before := Vector3.ZERO
	var peak_after := 0.0; var after_t := -1.0
	var tgt_since := -1.0      # prompt shown since (for prompt_bad: a target that is held 0.25 s without the press attaching)
	var h0: Node3D = L.hooks[int(c[7])]
	var min_flat := 1e9        # (swing495) closest he came to under the first hook before his first swing
	var np502 := {air = false, ledge = false, ledge_at = Vector3.ZERO, met = false, met_at = Vector3.ZERO, hooks = "", tgt = false, stall = 0.0, blocked = false, blocked_at = Vector3.ZERO}
	Input.action_release("hook")
	Input.action_press("move_forward")
	while t < 9.0:
		var dt := get_physics_process_delta_time()
		v_before = pl.velocity
		var was_swing: bool = pl.swing_hook != null
		await get_tree().physics_frame
		t += dt
		if swings == 0: _set_yaw(yaw + cam_off + (deg_to_rad(60.0) if variant == "camlag" and pl.hook_target != null else 0.0), dt)
		elif pl.swing_hook != null: _set_yaw(yaw, dt)
		var flat := Vector3(pl.global_position.x - sp.x, 0, pl.global_position.z - sp.z)
		if variant == "cam70" and swings == 0 and pl.swing_hook == null and pl.grounded:
			pl.velocity.x = dir.x * 8.0; pl.velocity.z = dir.z * 8.0
		if variant == "walk" and swings == 0 and pl.swing_hook == null and pl.grounded:
			pl.velocity.x = dir.x * 4.5; pl.velocity.z = dir.z * 4.5
		if (variant == "jump" or variant == "jdrop" or variant == "apex" or variant == "airdash") and not jumped and pl.grounded and (flat.length() > 3.5 or ((variant == "apex" or variant == "airdash" or (s502 and variant == "jdrop")) and _edge(pl.global_position, dir))):
			Input.action_press("jump"); jumped = true
		if Input.is_action_pressed("jump") and pl.swing_hook == null and jumped and not pl.grounded and (not (variant == "apex" or variant == "airdash" or (s502 and variant == "jdrop")) or pl.velocity.y < 0.5): Input.action_release("jump")
		if variant == "airdash" and jumped and not dashed and not pl.grounded and pl.velocity.y < 0.5 and swings == 0:
			Input.action_press("dash"); dashed = true
		if variant == "airdash" and pl.dash_t > 0.0: dash_seen = true
		if variant == "airdash" and dashed and Input.is_action_pressed("dash") and dash_seen: Input.action_release("dash")
		if variant == "dash" and not dashed and flat.length() > 1.0:
			Input.action_press("dash"); dashed = true
		elif dashed and Input.is_action_pressed("dash"): Input.action_release("dash")
		# target flips while choosing (before the first press lands)
		if swings == 0 and pl.swing_hook == null:
			if pl.hook_target != null and prev_tgt != null and pl.hook_target != prev_tgt: r.flips += 1
			if pl.hook_target != null: prev_tgt = pl.hook_target
		if pl.hook_target != null:
			ever_target = true
			if seen_t < 0.0: seen_t = t
		var near_ok := true
		if swings == 0: min_flat = minf(min_flat, Vector2(pl.global_position.x - h0.global_position.x, pl.global_position.z - h0.global_position.z).length())
		if variant == "late" and swings == 0: near_ok = Vector2(pl.global_position.x - h0.global_position.x, pl.global_position.z - h0.global_position.z).length() < late_r
		if variant == "late4" and swings == 0: near_ok = Vector2(pl.global_position.x - h0.global_position.x, pl.global_position.z - h0.global_position.z).length() < 4.0
		if variant == "late2nd" and swings == 1: near_ok = t > rel_t + 0.35
		if variant == "jdrop" and swings == 0: near_ok = jumped and pl.global_position.y < start.y - 1.0
		if variant == "apex" and swings == 0: near_ok = jumped and not pl.grounded and pl.velocity.y < 0.5 and pl.velocity.y > -2.5
		if variant == "fastfall" and swings == 0: near_ok = pl.velocity.y < -10.0
		if variant == "airdash" and swings == 0: near_ok = dash_seen and pl.dash_t <= 0.0
		if variant.begins_with("drop") and swings == 0: near_ok = pl.global_position.y < start.y - (1.0 if variant == "drop1" else 2.5)
		# (swing502) drop / late4 / jdrop that came down on a lower ledge before their press rule was met press once a target
		# shows from there (they ran on: the move_forward is still held);  `--no-swing502-probe`: the strict rule only (swing495)
		if s502 and swings == 0 and (variant.begins_with("drop") or variant == "late4" or variant == "jdrop"):
			if not near_ok and not pl.grounded: np502.air = true
			if np502.air and pl.grounded and pl.global_position.y < start.y - 0.5 and not np502.ledge:
				np502.ledge = true; np502.ledge_at = pl.global_position
				if trace: print("   [s502] %s landed on a ledge at %s before its press" % [variant, pl.global_position.snapped(Vector3.ONE * 0.1)])
			if np502.ledge: near_ok = true
			# stopped by a Vesk-only guard / curb / lift wall at the launch edge (late197 and co.: there is no running off there): the
			# strict rule can never be met, so once he has stood 0.3 s at it he presses like a player would (`blocked` in the log)
			if not near_ok and Vector2(pl.velocity.x, pl.velocity.z).length() < 1.0 and flat.length() > 1.0: np502.stall += dt
			else: np502.stall = 0.0
			if np502.stall > 0.3 and not np502.blocked:
				np502.blocked = true; np502.blocked_at = pl.global_position
				if trace: print("   [s502] %s blocked at %s (%s) before its press" % [variant, pl.global_position.snapped(Vector3.ONE * 0.1), _what_body502(pl)])
			if np502.blocked: near_ok = true
		if s502 and swings == 0 and near_ok and not np502.met: np502.met = true; np502.met_at = pl.global_position; np502.hooks = _why502(pl)
		if s502 and swings == 0 and np502.met and pl.hook_target != null: np502.tgt = true
		if pre502 and swings < 2 and pl.swing_hook == null and int(t / dt) % 3 == 0: print("   [pre502] t=%.2f pos=%s v=%s gr=%s h81=%s tgt=%d near=%s jump=%s hook=%s" % [t, pl.global_position.snapped(Vector3.ONE * 0.01), pl.velocity.snapped(Vector3.ONE * 0.01), pl.grounded, str(pl.h81.keys()) if pl.h81 is Dictionary else "-", L.hooks.find(pl.hook_target), near_ok, Input.is_action_pressed("jump"), Input.is_action_pressed("hook")])
		var want := swings < (1 if variant == "single" else 2)
		if variant == "early2nd" and swings == 1 and pl.swing_hook != null and not early_done and pl.swing_t - pl.swing_t0 > 0.12:
			Input.action_press("hook"); last_press = t; early_done = true
		elif variant == "chain" and swings == 1 and pl.swing_hook != null and pl.swing_t - pl.swing_t0 > 0.5 and not Input.is_action_pressed("hook") and last_press < t - 0.3:
			Input.action_press("hook"); last_press = t; pressed = true
		elif variant == "chain" and swings == 1 and pl.swing_hook != null: pass
		elif want and pl.swing_hook == null and pl.hook_target != null and near_ok and t > last_press + 0.12 and (swings == 0 or t > rel_t + 0.1) and t >= seen_t + jp:
			Input.action_press("hook"); last_press = t; pressed = true
		elif Input.is_action_pressed("hook") and t > last_press + 0.05: Input.action_release("hook")
		# prompt promising a swing that does not come: a target shown, a press made with it shown, and no attach within 0.25 s
		if pl.swing_hook == null and pl.hook_target != null and Input.is_action_pressed("hook"): tgt_since = t
		if tgt_since > 0.0 and pl.swing_hook == null and t > tgt_since + 0.25 and t < tgt_since + 0.25 + dt * 1.5 and not in_swing and want: r.prompt_bad += 1
		if pl.swing_hook != null and not in_swing:
			swings += 1; in_swing = true; tgt_since = -1.0
			if audit501: preload("res://scripts/level/swing501/swing501_audit.gd").attach(pl, cur_chain, variant, swings, L.hooks, start, rect, float(c[3]), Vector2(v_before.x, v_before.z).length())
			Input.action_release("hook")
			if trace: print("   [att] %s swing %d hook %d A=%.0f L=%.1f t=%.2f at=%s hook=%s dirv=%s k0=%.2f v=%s" % [variant, swings, L.hooks.find(pl.swing_hook), rad_to_deg(pl.swing_A), pl.swing_L, t, pl.global_position, pl.swing_hook.global_position, pl.swing_dirv, pl.swing_t / 1.05, pl.velocity])
		# in the swing: rope + body + camera
		if pl.swing_hook != null:
			r.swing_frames += 1; watch = 0.5
			# stills (xvfb, not headless): `--swing380-still=<prefix>,k1;k2;..` saves the drawn frame at those arc points of swing 1
			if still != "" and swings == still_sw:
				for sk in still_ks:
					var key := "%s_%.2f" % [variant, sk]
					if pl.swing_t / 1.05 >= sk and not shot.has(key):
						shot[key] = true
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png("%s_%s_%s_k%02d.png" % [still, only_case, variant, int(sk * 100)])
			var hp: Vector3 = pl.swing_hook.global_position
			var hand: Vector3 = pl.global_position + Vector3(0, 1.2, 0)
			if pl.rope.visible:
				# pop493: fix399 draws a rope that would cut an edge as two pieces, hand -> bend -> hook (the bend piece is a
				# visible top-level child of the rope). The straight hand -> hook line was tested and the rope's centre was
				# taken as halfway to the hook, so a bent rope read as rope_clip and as an 8-9.6 m gap. Now the drawn
				# pieces are read. `--no-pop493`: the straight-line read.
				var bend := Vector3.INF
				if not _a493:
					for rc in pl.rope.get_children():
						if rc is MeshInstance3D and (rc as MeshInstance3D).visible: bend = (rc as MeshInstance3D).global_position * 2.0 - hp
				# rope493 (misc493): the drawn rope leaves from the drawn hand (body + vis_off: swing380 rides the body over
				# the launch deck, swingcam493 eases it), not from the body's own +1.2 m, and only once it has shot out to
				# the hook (the first 0.1 s it is shorter than hand -> hook). The body line read the cargo platform
				# (plat173, @AnimatableBody3D near (86.7, 5.4, -36)) as cut by the rope at k 0.44 on hooks_docks; the drawn
				# rope passes over it. `--no-rope493`: the body line.
				var rh0: Vector3 = hand
				var r493 := not _a493 and not OS.get_cmdline_user_args().has("--no-rope493")
				if r493: rh0 = (pl.rope.global_position as Vector3) * 2.0 - (hp if bend == Vector3.INF else bend)
				var legs: Array = [[rh0, hp]] if bend == Vector3.INF else [[rh0, bend], [bend, hp]]
				if r493 and pl.swing_t - pl.swing_t0 <= 0.1: legs = []
				for lg in legs:
					var la: Vector3 = lg[0]; var lb: Vector3 = lg[1]
					var dirr := (lb - la)
					if dirr.length() > 0.6 and _ray(la + dirr.normalized() * 0.3, lb - dirr.normalized() * 0.3, [pl.get_rid()]):
						r.rope_clip += 1
						if r.rope_at == "": r.rope_at = _what_ray(la + dirr.normalized() * 0.3, lb - dirr.normalized() * 0.3, pl) + " k=%.2f%s" % [pl.swing_t / 1.05, "" if bend == Vector3.INF else " bent"]
						if OS.get_cmdline_user_args().has("--swing380-ropewhy"):
							print("   [ropewhy] k=%.2f %s from %s to %s bend %s fix399 %s" % [pl.swing_t / 1.05, _what_ray(la + dirr.normalized() * 0.3, lb - dirr.normalized() * 0.3, pl), la.snapped(Vector3.ONE * 0.01), lb.snapped(Vector3.ONE * 0.01), bend != Vector3.INF, str(preload("res://scripts/level/fix399/fix399.gd").stats).replace(" ", "")])
						break
				# the rope's hand end vs the drawn body's hand: the rope is drawn centred between its two ends, the tip at the hook
				# (or at the bend, when fix399 bent it)
				var tip_end: Vector3 = hp if bend == Vector3.INF else bend
				var rope_end: Vector3 = (pl.rope.global_position as Vector3) * 2.0 - tip_end
				if pl.swing_t - pl.swing_t0 > 0.1: r.rope_gap = maxf(r.rope_gap, rope_end.distance_to(hand + (pl.vis_off as Vector3) + preload("res://scripts/level/swing613/swing613.gd").drawn(pl)))   # (swing613: the drawn hand)
			if _clips613 and _drawn_clip613(pl): print("   [d613] %s k=%.2f drawn clip" % [variant, pl.swing_t / 1.05])   # swing613: the body as drawn
			if _body_clip(pl):
				r.body_clip += 1
				if _clips613: _clip613(pl, variant)   # swing613: every clip frame, with its push-out
				if r.clip_at == "": r.clip_at = _what_body(pl) + " k=%.2f" % (pl.swing_t / 1.05)
		if in_swing and pl.swing_hook == null:
			in_swing = false; rel_t = t
			if letgo501 and swings >= (1 if variant == "single" else 2): Input.action_release("move_forward")   # (swing501) stick at rest after the last release
			if trace: print("   [rel] %s swing %d at=%s v=%s t=%.2f" % [variant, swings, pl.global_position, pl.velocity, t])
			var dvv: Vector3 = pl.velocity - v_before
			r.dv.append(snappedf(dvv.length(), 0.1))
			peak_after = 0.0; after_t = t
			r["vb%d" % swings] = Vector2(v_before.x, v_before.z).length()
		if after_t > 0.0 and t < after_t + 0.3: peak_after = maxf(peak_after, Vector2(pl.velocity.x, pl.velocity.z).length())
		elif after_t > 0.0:
			r.gain.append(snappedf(peak_after - float(r.get("vb%d" % swings, 0.0)), 0.1)); after_t = -1.0
		# camera snaps
		if cam:
			var lens := _lens(cam)
			if trace and pl.swing_hook != null and pl.swing_t / 1.05 > 0.28 and pl.swing_t / 1.05 < 0.5:
				var fw: Vector3 = -cam.global_basis.z
				var near := []
				for m in L.find_children("*", "MeshInstance3D", true, false):
					var mi := m as MeshInstance3D
					if mi.layers == 0 or mi.mesh == null: continue
					var bx: AABB = mi.global_transform * mi.get_aabb()
					if bx.size.length() < 40.0 and bx.grow(1.2).has_point(lens): near.append("%s %s" % [L.get_path_to(mi), bx.size.snapped(Vector3(.1,.1,.1))])
				print("   [sight] k=%.2f lens=%s %s fwd=%s near=%s" % [pl.swing_t / 1.05, lens, _what_ray(lens, pl.global_position + Vector3(0, 1.0, 0), pl), _what_ray(lens, lens + fw * 3.0, pl), str(near.slice(0, 12))])
			# unseen: swing frames where his chest is outside the picture or behind something (swing471)
			if pl.swing_hook != null:
				# f852: where he is drawn (swing613 lifts the model out of the deck), not where the arc has him; and out of sight
				# only when head, chest and knees all are. --f852-arc = the arc's chest alone, as before
				var body: Vector3 = pl.global_position + (pl.vis_off as Vector3)
				var why := ""
				if arc852: why = _hidden(cam, lens, body + Vector3(0, 1.0, 0), pl)
				else:
					body += preload("res://scripts/level/swing613/swing613.gd").drawn(pl)
					for h: float in [1.0, 1.6, 0.4]:
						var w := _hidden(cam, lens, body + Vector3(0, h, 0), pl)
						if w == "": why = ""; break
						if why == "": why = w
				if why != "":
					r.unseen += 1
					if ticks: print("   [unseen] %s %s sw=%d k=%.2f f=%d %s lens=%s" % [cur_chain, variant, swings, pl.swing_t / 1.05, Engine.get_physics_frames(), why, lens.snapped(Vector3(.1, .1, .1))])
			if ticks and watch > 0.0:
				# (swing496) the body as drawn: animation, the vis_off ease, how far his facing is off his travel, the rope
				var hvv := Vector2(pl.velocity.x, pl.velocity.z)
				print("   [feel] t=%.3f sw=%d k=%.3f anim=%s visoff=%.2f face_off=%.0f vy=%.1f hv=%.1f rope=%s gr=%s" % [t, swings, pl.swing_t / 1.05 if pl.swing_hook else -1.0, str(pl.cur_anim), (pl.vis_off as Vector3).length(), rad_to_deg(angle_difference(float(pl.face_yaw), atan2(hvv.x, hvv.y))) if hvv.length() > 1.0 else 0.0, pl.velocity.y, hvv.length(), pl.rope.visible, pl.grounded])
				var arm = Game.cam.get("arm")
				print("   [tick] t=%.3f sw=%d k=%.3f mv=%.2f boomlen=%.2f spring=%.2f yaw=%.3f pitch=%.3f lens=%s piv=%s vesk=%s" % [t, swings, pl.swing_t / 1.05 if pl.swing_hook else -1.0, ((lens - prev_lens) - (_body(pl) - prev_pos)).length(), float(Game.cam.get("_boom_len")), float(arm.spring_length) if arm else -1.0, float(Game.cam.yaw), float(Game.cam.get("pitch")) if Game.cam.get("pitch") != null else 0.0, lens.snapped(Vector3.ONE * 0.01), _piv().snapped(Vector3.ONE * 0.01), pl.global_position.snapped(Vector3.ONE * 0.01)])
			if watch > 0.0:
				var mv: Vector3 = (lens - prev_lens) - (_body(pl) - prev_pos)
				if mv.length() > 0.45:
					r.lens_jump += 1
					if mv.length() > 1.5: r.lens_snap += 1
					if trace: print("   [jump] %s %.2fm %s k=%.2f boom=%.2f lens=%s piv=%s vesk=%s" % [variant, mv.length(), "swing" if pl.swing_hook else "after", pl.swing_t / 1.05, float(Game.cam.get("_boom_len")), lens, _piv(), pl.global_position])
					if r.jump_at == "": r.jump_at = "%.2fm %s k=%.2f boom=%.2f" % [mv.length(), "swing" if pl.swing_hook else "after", pl.swing_t / 1.05, float(Game.cam.get("_boom_len"))]
				watch -= dt
			prev_lens = lens
		prev_pos = _body(pl)
		if still != "" and not still_after.is_empty() and swings >= 1 and pl.swing_hook == null and rel_t > 0.0 and pl.grounded and not shot.has("%s_land%d" % [variant, swings]):
			shot["%s_land%d" % [variant, swings]] = true   # (swing496) the landing frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%s_s%d_land.png" % [still, only_case, variant, swings])
		if still != "" and swings >= 1 and pl.swing_hook == null and rel_t > 0.0:
			for sa in still_after:
				var key2 := "%s_a%.2f_%d" % [variant, sa, swings]
				if t - rel_t >= sa and not shot.has(key2):
					shot[key2] = true
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s_%s_%s_s%d_after%03d.png" % [still, only_case, variant, swings, int(sa * 100)])
		if path495 and swings == 0 and pl.swing_hook == null and Engine.get_physics_frames() % 4 == 0:
			print("   [pre] t=%.2f pos=%s tgt=%d flat_h0=%.1f up_h0=%.1f near_ok=%s gr=%s" % [t, pl.global_position.snapped(Vector3.ONE * 0.01), L.hooks.find(pl.hook_target), Vector2(pl.global_position.x - h0.global_position.x, pl.global_position.z - h0.global_position.z).length(), h0.global_position.y - pl.global_position.y, near_ok, pl.grounded])
		if path495 and swings >= 1 and pl.swing_hook == null and Engine.get_physics_frames() % 4 == 0:
			print("   [path] t=%.2f pos=%s v=%s gr=%s h81=%s anim=%s visoff=%.2f" % [t, pl.global_position.snapped(Vector3.ONE * 0.01), pl.velocity.snapped(Vector3.ONE * 0.01), pl.grounded, str(pl.h81.keys()) if pl.h81 is Dictionary else "-", str(pl.cur_anim), (pl.vis_off as Vector3).length()])
		if swings == 0 and t > 4.0 and not ever_target: break
		if pl.global_position.y < fall_y: break
		if swings >= 1 and pl.swing_hook == null and pl.grounded and t > rel_t + 0.3: break
	var touch: Vector3 = pl.global_position   # (swing497) where he came down: what the attempt is judged on
	if after497 > 0.0 and swings >= 1 and pl.grounded and pl.swing_hook == null:
		await _after(pl, c, variant, v_before, cam, rect)
	for a in ["move_forward", "jump", "dash", "hook"]: Input.action_release(a)
	r.swings = swings
	r.end = touch
	if trace: print("   [end] %s rect=%s y=%.1f end=%s min_flat_h0=%.1f" % [variant, rect, float(c[3]), touch, min_flat])
	var pos: Vector3 = touch
	r.ok = rect.grow(0.3).has_point(Vector2(pos.x, pos.z)) and pos.y > float(c[3]) - 0.5 and pos.y < float(c[3]) + 2.0
	if not r.ok:
		if swings == 0: r.why = "never_acquired" if not ever_target else ("pressed_no_attach" if pressed else "no_press_made")   # swing496: a press never made is not an attach fail
		if swings == 0 and s502:   # (swing502) why no press: was the press rule ever met, and what the hooks were from there
			r.why += " [s502 rule_met=%s at=%s ledge=%s blocked=%s tgt_after=%s hooks:%s]" % [np502.met, (np502.met_at as Vector3).snapped(Vector3.ONE * 0.1), (np502.ledge_at as Vector3).snapped(Vector3.ONE * 0.1) if np502.ledge else "-", (np502.blocked_at as Vector3).snapped(Vector3.ONE * 0.1) if np502.blocked else "-", np502.tgt, np502.hooks]
		elif swings == 1 and variant != "single": r.why = "second_hook_missed"
		else: r.why = "landed_off"
	pl.swing_hook = null; pl.rope.visible = false
	return r

## (swing497) the second after the touchdown, tick by tick
func _after(pl, c: Array, variant: String, v_in: Vector3, cam: Camera3D, rect: Rect2) -> void:
	if release497: Input.action_release("move_forward")
	var p0: Vector3 = pl.global_position
	var t := 0.0; var clips := []; var stop_t := -1.0; var max_lj := 0.0; var n_lj := 0
	var piv_dy_min := 1e9; var piv_dy_max := -1e9; var boom_min := 1e9; var boom0 := float(Game.cam.get("_boom_len"))
	var piv_y0: float = _piv().y - pl.global_position.y
	var prev_lens := _lens(cam) if cam else Vector3.ZERO; var prev_body: Vector3 = _body(pl)
	var air := 0.0; var max_vis := 0.0; var hs_peak := 0.0
	var dt := get_physics_process_delta_time()
	while t < after497:
		await get_tree().physics_frame
		t += dt
		var hv := Vector2(pl.velocity.x, pl.velocity.z).length(); hs_peak = maxf(hs_peak, hv)
		if clips.is_empty() or clips[-1][0] != str(pl.cur_anim): clips.append([str(pl.cur_anim), snappedf(t, 0.01)])
		if not pl.grounded: air += dt
		if stop_t < 0.0 and hv < 0.5: stop_t = t
		max_vis = maxf(max_vis, (pl.vis_off as Vector3).length())
		var boom := float(Game.cam.get("_boom_len")); boom_min = minf(boom_min, boom)
		var pdy: float = _piv().y - pl.global_position.y
		piv_dy_min = minf(piv_dy_min, pdy); piv_dy_max = maxf(piv_dy_max, pdy)
		if cam:
			var lens := _lens(cam)
			var mv: float = ((lens - prev_lens) - (_body(pl) - prev_body)).length()
			max_lj = maxf(max_lj, mv)
			if mv > 0.45: n_lj += 1
			prev_lens = lens
		prev_body = _body(pl)
		if ticks497: print("   [land] t=%.3f anim=%s visoff=%.2f land_t=%.2f land_play=%.2f gr=%s hv=%.1f vy=%.1f pos=%s boom=%.2f piv_dy=%.2f lock=%s" % [t, str(pl.cur_anim), (pl.vis_off as Vector3).length(), float(pl.land_t), float(pl.land_play), pl.grounded, hv, pl.velocity.y, pl.global_position.snapped(Vector3.ONE * 0.01), boom, pdy, Game.input_locked])
	var pe: Vector3 = pl.global_position
	var stay := rect.grow(0.3).has_point(Vector2(pe.x, pe.z)) and pe.y > float(c[3]) - 0.5 and pe.y < float(c[3]) + 2.0
	print("   [after] %s %s vy_in=%.1f hs_in=%.1f slide=%.2f stop_t=%.2f stayed=%s air=%.2f vis_max=%.2f boom %.2f->min %.2f piv_dy %.2f [%.2f..%.2f] lens_max=%.2f jumps=%d clips=%s end=%s" % [variant, "release" if release497 else "hold", v_in.y, Vector2(v_in.x, v_in.z).length(), Vector2(pe.x - p0.x, pe.z - p0.z).length(), stop_t, stay, air, max_vis, boom0, boom_min, piv_y0, piv_dy_min, piv_dy_max, max_lj, n_lj, str(clips), pe.snapped(Vector3.ONE * 0.1)])

func _run() -> void:
	await _frames(200)
	var wa := _arg("--swing380-what", "")
	if wa != "":
		# dev: what solid is at a spot (bodies, their meshes, who built them)
		var v := wa.split_floats(",")
		var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = v[3]; q.shape = sp
		q.transform = Transform3D(Basis(), Vector3(v[0], v[1], v[2])); q.collision_mask = 0xFFFFFFFF
		for h in L.get_world_3d().direct_space_state.intersect_shape(q, 32):
			var o: Node = h.collider
			print("[s380what] ", o.get_class(), " ", o.get_path(), " pos=", (o as Node3D).global_position, " layer=", (o as CollisionObject3D).collision_layer, " parent=", o.get_parent().name)
			var ix := o.get_index(); var par := o.get_parent()
			print("    index ", ix, " siblings: ", range(maxi(0, ix - 6), mini(par.get_child_count(), ix + 6)).map(func(j): return "%s(%s)" % [par.get_child(j).name, par.get_child(j).get_class()]))
			print("    metas=", o.get_meta_list(), " name=", o.name, " shapes=", o.get_children().map(func(c): return (c.shape.size if c is CollisionShape3D and c.shape is BoxShape3D else c.get_class())), " basis=", (o as Node3D).global_basis)
			if o.get_parent() is MeshInstance3D: print("    parent mesh aabb=", (o.get_parent() as MeshInstance3D).global_transform * (o.get_parent() as MeshInstance3D).get_aabb())
			for m in (o.get_parent() if o.get_parent() != L else o).find_children("*", "MeshInstance3D", true, false).slice(0, 12):
				print("    mesh ", m.get_path(), " aabb=", (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb(), " mat=", (m as MeshInstance3D).material_override.resource_name if (m as MeshInstance3D).material_override else "-")
		get_tree().quit(); return
	var pl = Game.player
	Game.input_locked = false
	pl.set_physics_process(true)
	print("[s380] hooks in level: %d" % L.hooks.size())
	var cases := _cases()
	var T := {n = 0, ok = 0, flips = 0, rope_clip = 0, swing_frames = 0, body_clip = 0, lens_jump = 0, lens_snap = 0, unseen = 0, prompt_bad = 0, rope_gap_max = 0.0, dv_max = 0.0, dv_sum = 0.0, dv_n = 0, gain_max = 0.0}
	for k in cases.keys():
		if only_case != "" and not (only_case.split(",") as Array).has(k): continue   # (swing495: a comma list)
		var c: Array = cases[k]
		cur_chain = k
		var C := {n = 0, ok = 0, flips = 0, rope_clip = 0, swing_frames = 0, body_clip = 0, lens_jump = 0, lens_snap = 0, unseen = 0, prompt_bad = 0}
		var lands := {}
		for v in VARIANTS:
			if _arg("--swing380-variant", "") != "" and not (_arg("--swing380-variant", "").split(",") as Array).has(v): continue   # (swing495: a comma list)
			for rep in reps:
				var r: Dictionary = await _attempt(pl, c, v, JIT_PRESS[rep % 3], JIT_YAW[rep % 3])
				C.n += 1; T.n += 1
				if r.ok: C.ok += 1; T.ok += 1
				for m in ["flips", "rope_clip", "swing_frames", "body_clip", "lens_jump", "lens_snap", "unseen", "prompt_bad"]:
					C[m] += r[m]; T[m] += r[m]
				T.rope_gap_max = maxf(T.rope_gap_max, r.rope_gap)
				for d in r.dv: T.dv_max = maxf(T.dv_max, d); T.dv_sum += d; T.dv_n += 1
				for g in r.gain: T.gain_max = maxf(T.gain_max, g)
				if not lands.has(v): lands[v] = []
				lands[v].append(r.end)
				print("[s380] ATT %s %s rep%d %s swings=%d flips=%d rope_clip=%d/%d gap=%.2f body_clip=%d lens_jump=%d dv=%s gain=%s prompt_bad=%d end=(%.1f,%.1f,%.1f) %s | clip:%s | rope:%s | jump:%s" % [k, v, rep, "OK" if r.ok else "FAIL", r.swings, r.flips, r.rope_clip, r.swing_frames, r.rope_gap, r.body_clip, r.lens_jump, str(r.dv), str(r.gain), r.prompt_bad, r.end.x, r.end.y, r.end.z, r.why, r.clip_at, r.rope_at, r.jump_at])
				pl.global_position = c[0] + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
				await _frames(2)
		var spread := 0.0
		for v in lands:
			var a: Array = lands[v]
			for i in a.size():
				for j in range(i + 1, a.size()): spread = maxf(spread, Vector2((a[i] as Vector3).x - (a[j] as Vector3).x, (a[i] as Vector3).z - (a[j] as Vector3).z).length())
		print("[s380] CHAIN %s ok %d/%d flips=%d rope_clip=%d/%d body_clip=%d lens_jump=%d lens_snap=%d prompt_bad=%d max_land_spread_same_variant=%.1f unseen=%d" % [k, C.ok, C.n, C.flips, C.rope_clip, C.swing_frames, C.body_clip, C.lens_jump, C.lens_snap, C.prompt_bad, spread, C.unseen])
	print("[s380] TOTAL ok %d/%d (%.1f%%) flips=%d rope_clip=%d/%d body_clip=%d lens_jump=%d lens_snap=%d prompt_bad=%d rope_gap_max=%.2f dv_mean=%.2f dv_max=%.2f gain_max=%.2f unseen=%d" % [T.ok, T.n, 100.0 * T.ok / maxf(1, T.n), T.flips, T.rope_clip, T.swing_frames, T.body_clip, T.lens_jump, T.lens_snap, T.prompt_bad, T.rope_gap_max, T.dv_sum / maxf(1, T.dv_n), T.dv_max, T.gain_max, T.unseen])
	get_tree().quit()

func _nm(co: Object) -> String:
	if co == null: return "?"
	var n := co as Node
	var s := String(n.name)
	if n.get_parent(): s = String(n.get_parent().name) + "/" + s
	return s
var arc852 := OS.get_cmdline_user_args().has("--f852-arc")
func _hidden(cam: Camera3D, lens: Vector3, at: Vector3, pl) -> String:     # "" = in the picture with nothing in front
	if not cam.is_position_in_frustum(at):
		var l := cam.global_transform.affine_inverse() * at
		return "behind" if l.z > 0.0 else ("low" if absf(l.y) > absf(l.x) and l.y < 0.0 else ("high" if absf(l.y) > absf(l.x) else "side"))
	return _what_ray(lens, at, pl) if _ray(lens, at, [pl.get_rid()]) else ""
func _what_ray(a: Vector3, b: Vector3, pl) -> String:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return "-"
	return "%s@(%.1f,%.1f,%.1f)" % [_nm(h.collider), h.position.x, h.position.y, h.position.z]
func _what_body(pl) -> String:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _shape; q.transform = pl.global_transform * _shape_xf
	q.collision_mask = 1; q.exclude = [pl.get_rid()]; q.margin = -0.05
	var hs: Array = L.get_world_3d().direct_space_state.intersect_shape(q, 2)
	if hs.is_empty(): return "-"
	var p: Vector3 = pl.global_position
	return "%s@(%.1f,%.1f,%.1f)" % [_nm(hs[0].collider), p.x, p.y, p.z]
