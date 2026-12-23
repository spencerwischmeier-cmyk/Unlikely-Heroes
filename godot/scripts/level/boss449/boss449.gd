extends Node
## boss449 (`--no-boss449`, PC only): the Crane Bot's rivet fan reads like its slam, and tip cards step aside for a tell.
## boss439 left the rivet fan as the least-read crane tell. Why (logger + stills):
##   - Its tell was 7 thin additive aim lines (5 cm, orange, BLEND_ADD) from the cab to Vesk. The chase camera sits
##     behind Vesk, so lines running at him point almost straight down the lens and fold into a dot behind his back,
##     and additive orange on the sunlit yard and sky adds nearly nothing. The slam marks the floor round Vesk's feet,
##     where the player looks; the fan marked nothing near him.
##   - On screen it had no sound: the slam has its "crane_warn", the fan only boss198's cue when the cab is off screen.
##   - Tip cards (TURN THE YARD ON IT, PING IT!) sit on the right, where the cab often is while it aims.
## What this does (draw and sound only: the fan's timing, aim, spread, count and damage are untouched):
##   - lane stripes: each aim line also lays a flat stripe on Vesk's floor over its last LANE m and LANE_PAST m beyond,
##     with a dark ink edge, coloured as the lines are (red-orange while it charges, pale gold once the aim freezes).
##   - the aim lines themselves were drawn as short stubs mid-lane (fan_xf below): they now run cab to target.
##   - ink lines: a dark line behind each additive aim line, so the line keeps an edge against bright sky.
##   - a wind-up cue as each volley starts (boss198's own cue; marked as given so boss198 doesn't play it twice).
##   - tip cards: while a crane tell is up and the crane's tell (cab, magnet, slam ring) sits under the tip card column,
##     the column fades to CARD_DIM; back once the tell ends. The cards' own timers carry on.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-boss449")
static var PC := not Device.phone()

static func usable() -> bool:
	return ON and PC

## The fan's aim line, cab to target. cranebot drew it with Basis.scaled(), which scales along the WORLD axes
## (rows), so a near-level lane came out as a 1-3 m stub floating halfway between the cab and Vesk, and only steep
## lanes got their length; scaled_local() stretches it along the line itself, as was meant.
static func fan_xf(d: Vector3, ln: float, w: float, from: Vector3) -> Transform3D:
	var q := Basis(Quaternion(Vector3.UP, d / ln))
	return Transform3D(q.scaled_local(Vector3(w, ln, w)) if ON and PC else q.scaled(Vector3(w, ln, w)), from + d * 0.5)

const LANE := 5.5
const LANE_PAST := 1.5
const LANE_W := 0.26
const INK_W := 0.46
const CARD_DIM := 0.22
const TELLS := { "slam": true, "spray": true, "sweep_wind": true, "quake_wind": true }

var boss: Node3D
var stripes: Array = []          # [ink, core] per aim line
var inks: Array = []             # dark line behind each aim line
var core_mat := StandardMaterial3D.new()
var ink_mat := StandardMaterial3D.new()
var line_ink_mat := StandardMaterial3D.new()
const G900 := preload("res://scripts/level/g900/g900.gd")
var _core2: ShaderMaterial          # g900: the floor stripe and its dark edge, softer (null = the plain ones above)
var _ink2: ShaderMaterial
var last_key := ""               # state + volleys left, to cue each volley once
var card_a := 1.0
var cues := 0
var dims := 0.0

func _ready() -> void:
	for m in [core_mat, ink_mat, line_ink_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if G900.ON: line_ink_mat.cull_mode = BaseMaterial3D.CULL_BACK     # g900: no black disc on the end of each aim line
	ink_mat.render_priority = -1; line_ink_mat.render_priority = -1
	core_mat.render_priority = 1
	_core2 = G900.lane(1.0, 1); _ink2 = G900.lane(0.0, -1)

func _mk(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE
	mi.mesh = pm; mi.material_override = mat; mi.top_level = true; mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mi

func _mk_line() -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
	if G900.ON: cm.radial_segments = 12; cm.cap_top = false; cm.cap_bottom = false     # g900
	mi.mesh = cm; mi.material_override = line_ink_mat; mi.top_level = true; mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mi

func _hide() -> void:
	for s in stripes: s[0].visible = false; s[1].visible = false
	for l in inks: l.visible = false

func _process(dt: float) -> void:
	if boss == null or not is_instance_valid(boss):
		boss = get_tree().get_first_node_in_group("boss") as Node3D
		if boss == null: _hide(); _cards(false, dt); return
	var st := String(boss.get("state"))
	var dead: bool = bool(boss.get("dead"))
	_cue(st, dead)
	_lanes(st, dead)
	_cards(not dead and TELLS.has(st) and _tell_under_cards(st), dt)

## a wind-up cue as each volley starts, on screen too (boss198 cues only an off-screen cab)
func _cue(st: String, dead: bool) -> void:
	var key := ""
	if st == "spray" and not dead: key = "spray%d" % int(boss.get("sprays"))
	if key != "" and key != last_key:
		Snd.at("enemy_windup_charge", boss.call("center"), 2.0, 0.04, 0.3)
		boss.set_meta("b198_volley", int(boss.get("sprays"))); boss.set_meta("b198_held", 0.0); boss.set_meta("b198_cued", true)
		cues += 1
	last_key = key

func _lanes(st: String, dead: bool) -> void:
	var lines: Array = boss.get("fan_lines") if st == "spray" and not dead else []
	var fm: StandardMaterial3D = boss.get("fan_mat")
	var pl: Node3D = Game.player
	if lines.is_empty() or fm == null or pl == null: _hide(); return
	var locked := fm.albedo_color.a > 0.8
	var a := fm.albedo_color.a
	core_mat.albedo_color = Color(1, 0.85, 0.5, 0.72) if locked else Color(1, 0.22, 0.12, clampf(0.25 + a, 0.0, 0.85))
	ink_mat.albedo_color = Color(0.05, 0.03, 0.03, clampf(0.35 + a * 0.6, 0.0, 0.7))
	line_ink_mat.albedo_color = Color(0.05, 0.03, 0.03, clampf(a * 0.8, 0.0, 0.6))
	if _core2 != null: _core2.set_shader_parameter("tint", core_mat.albedo_color); _ink2.set_shader_parameter("tint", ink_mat.albedo_color)
	var fy := pl.global_position.y + 0.04
	while stripes.size() < lines.size(): stripes.append([_mk(_ink2 if _ink2 != null else ink_mat), _mk(_core2 if _core2 != null else core_mat)])
	while inks.size() < lines.size(): inks.append(_mk_line())
	for i in stripes.size():
		var on := i < lines.size() and is_instance_valid(lines[i]) and (lines[i] as Node3D).visible
		var s: Array = stripes[i]
		var ik: MeshInstance3D = inks[i]
		if not on: s[0].visible = false; s[1].visible = false; ik.visible = false; continue
		var lt: Transform3D = (lines[i] as Node3D).global_transform
		var d := lt.basis.y                        # the line's full length, cab to target
		var from := lt.origin - d * 0.5
		var to := lt.origin + d * 0.5
		# ink line behind the aim line, a little wider
		var w := lt.basis.x.length()
		ik.global_transform = Transform3D(lt.basis.orthonormalized().scaled_local(Vector3(w * 2.4, d.length() * (0.985 if G900.ON else 1.0), w * 2.4)), lt.origin)
		ik.visible = true
		# floor stripe over the last LANE m of the lane and LANE_PAST m past the target
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		var ln := flat.length()
		if ln < 1.0: s[0].visible = false; s[1].visible = false; continue
		var dir := flat / ln
		var a0 := maxf(0.0, ln - LANE)
		var p0 := Vector3(from.x, fy, from.z) + dir * a0
		var p1 := Vector3(from.x, fy, from.z) + dir * (ln + LANE_PAST)
		var mid := (p0 + p1) * 0.5
		var lng := (p1 - p0).length()
		var side := Vector3(dir.z, 0, -dir.x)
		var bz := Basis(side, Vector3.UP, dir)
		s[0].global_transform = Transform3D(bz.scaled_local(Vector3(INK_W, 1, lng + 0.25)), mid - Vector3(0, 0.005, 0))
		s[1].global_transform = Transform3D(bz.scaled_local(Vector3(LANE_W, 1, lng)), mid)   # (scaled_local: along the lane whatever its heading)
		s[0].visible = true; s[1].visible = true

## the crane's tell under the tip card column (the HUD's right-hand toast box)
func _tell_under_cards(st: String) -> bool:
	var hud: Node = Game.hud
	if hud == null or not ("toast_box" in hud): return false
	var tb: Control = hud.get("toast_box")
	if tb == null or tb.get_child_count() == 0: return false
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var r := tb.get_global_rect().grow(36.0)
	var pts: Array = [boss.call("center")]
	var m: Node3D = boss.get("magnet")
	if m: pts.append(m.global_position)
	var wr: Node3D = boss.get("warn")
	if st == "slam" and wr and wr.visible: pts.append(wr.global_position)
	for p in pts:
		if cam.is_position_behind(p): continue
		if r.has_point(cam.unproject_position(p)): return true
	return false

func _cards(dim: bool, dt: float) -> void:
	var hud: Node = Game.hud
	if hud == null or not ("toast_box" in hud): return
	var tb: Control = hud.get("toast_box")
	if tb == null: return
	var want := CARD_DIM if dim else 1.0
	card_a = move_toward(card_a, want, dt / (0.12 if dim else 0.35))
	if dim: dims += dt
	if absf(tb.modulate.a - card_a) > 0.001: tb.modulate.a = card_a

func _exit_tree() -> void:
	if Engine.has_meta("et_log") or OS.get_cmdline_user_args().has("--boss449-dbg"):
		print("[boss449] volley cues %d, cards dimmed %.1f s" % [cues, dims])
