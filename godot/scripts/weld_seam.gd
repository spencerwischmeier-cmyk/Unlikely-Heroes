extends Node3D
## A Spot Welder's seam: a white-hot bead that races along the floor from `a` to `b`, leaving a glowing
## orange weld line behind it that cools to a dull scorch and fades.
##   Preview  for `PREVIEW` seconds a faint dashed chalk line shows the path, with a spark fizzing at
##            the start: step off the line, or get ready to hop
##   Bead     touching the bead (or the stretch just behind it, still white-hot) while on the floor
##            burns: 1 hull and a hot-foot hop. A jump as it arrives clears it; the cooled line is safe
##   Edge     the bead drops off any edge or step on its path with a shower of sparks
## Made by enemy_welder.gd; frees itself. Group "weld_seams" (the enemy-test autoplayer looks for it).

const Device := preload("res://scripts/device.gd")
const PREVIEW := 0.85
const SPEED := 9.0
const HOT_LEN := 2.6       # metres of white-hot line behind the bead (about 0.3 s): it burns too
const COOL_T := 2.4

var combat: Node3D
var player: CharacterBody3D
var a := Vector3.ZERO
var b := Vector3.ZERO
var dir := Vector3.FORWARD
var length := 1.0
var front := 0.0           # how far the bead has run (m)
var t := 0.0
var state := "preview"     # preview, run, cool
var cool_t := 0.0
var spark_t := 0.0
var line: MeshInstance3D
var line_mat: StandardMaterial3D
var chalk: MeshInstance3D
var chalk_mat: StandardMaterial3D
var bead: MeshInstance3D
var phone := false

static func lay(parent: Node, combat_: Node3D, player_: CharacterBody3D, from: Vector3, to: Vector3) -> Node3D:
	var s: Node3D = load("res://scripts/weld_seam.gd").new()
	s.combat = combat_; s.player = player_
	s.a = from; s.b = Vector3(to.x, from.y, to.z)
	parent.add_child(s)
	return s

func _ready() -> void:
	add_to_group("weld_seams")
	phone = Device.tier() != "pc" and not OS.get_cmdline_user_args().has("--no-lite-extra")   # web too: fewer spark bursts
	var d := b - a; d.y = 0
	# a seam with no length (a == b) has no direction: give it a short default one
	# (a zero dir made Basis.looking_at() fail and the bead sit still)
	if d.length() < 0.05: d = Vector3.FORWARD * 0.5
	length = maxf(0.5, d.length()); dir = d.normalized()
	global_position = a
	basis = Basis.looking_at(dir, Vector3.UP)
	# the chalk preview: a thin dashed strip (a striped texture would cost a texture; dashes are boxes)
	chalk_mat = _mat(Color(0.55, 0.85, 1.0, 0.0), 0.0, true)     # arc-blue chalk: stands out on wood, stone and steel
	chalk = MeshInstance3D.new(); chalk.material_override = chalk_mat; chalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dashes := ArrayMesh.new()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(1, int(length / 0.6))
	for i in n:
		var z0 := -(i * 0.6 + 0.1); var z1 := z0 - 0.35
		for v in [Vector3(-0.09, 0, z0), Vector3(0.09, 0, z0), Vector3(0.09, 0, z1), Vector3(-0.09, 0, z0), Vector3(0.09, 0, z1), Vector3(-0.09, 0, z1)]:
			st.add_vertex(v + Vector3(0, 0.035, 0))
	st.commit(dashes)
	chalk.mesh = dashes
	add_child(chalk)
	# the weld line itself, grown along -Z (local forward) as the bead runs
	line_mat = _mat(Color(1.0, 0.42, 0.06), 1.8, false)
	line_mat.albedo_color = Color(0.55, 0.14, 0.03)     # a deep orange that the glow can't bleach white
	var lm := BoxMesh.new(); lm.size = Vector3(0.2, 0.05, 1.0)
	line = MeshInstance3D.new(); line.mesh = lm; line.material_override = line_mat; line.visible = false
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	var bm := SphereMesh.new(); bm.radius = 0.14; bm.height = 0.24; bm.radial_segments = 10; bm.rings = 5
	bead = MeshInstance3D.new(); bead.mesh = bm; bead.material_override = _mat(Color(0.85, 0.95, 1.0), 9.0, false); bead.visible = false
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bead)

func _mat(c: Color, glow: float, alpha: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0: m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m

## Where the bead is now (world).
func bead_pos() -> Vector3:
	return a + dir * front

func hot() -> bool:
	return state == "run"

## Previews: hold a pose (chalk showing, or the bead `run_to` metres along) without simulating.
func pose(preview_k: float, run_to := -1.0) -> void:
	set_physics_process(false)
	chalk_mat.albedo_color.a = 0.25 + 0.5 * preview_k
	if run_to >= 0.0:
		state = "run"; front = run_to; chalk_mat.albedo_color.a = 0.2
		bead.visible = true; line.visible = true
		bead.position = Vector3(0, 0.1, -front)
		line.scale.z = maxf(0.01, front); line.position = Vector3(0, 0.03, -front * 0.5)

## Called by the welder when it is knocked out of the weld mid-preview: the seam fizzles.
func fizzle() -> void:
	if state != "preview": return
	FX.puff(a + Vector3(0, 0.2, 0), Color(0.8, 0.8, 0.85))
	queue_free()

func _physics_process(dt: float) -> void:
	t += dt
	if Game.input_locked and state != "cool": return
	match state:
		"preview":
			var k := clampf(t / PREVIEW, 0.0, 1.0)
			chalk_mat.albedo_color.a = (0.25 + 0.5 * k) * (0.75 + 0.25 * sin(t * 30.0))
			spark_t -= dt
			if spark_t <= 0.0:
				spark_t = 0.09 if not phone else 0.18
				FX.sparks(a + Vector3(0, 0.1, 0), Color(1, 0.85, 0.5), 3, 2.5)
			if t >= PREVIEW:
				state = "run"; t = 0.0; bead.visible = true; line.visible = true
				Snd.at("rail_spark", a, -4, 0.15, 0.05)
		"run":
			chalk_mat.albedo_color.a = maxf(0.0, chalk_mat.albedo_color.a - dt * 3.0)
			var step := SPEED * dt
			var nf := minf(length, front + step)
			# the floor must carry on under the bead: it drops off edges and steps
			var q := PhysicsRayQueryParameters3D.create(a + dir * nf + Vector3(0, 0.6, 0), a + dir * nf + Vector3(0, -0.6, 0)); q.collision_mask = 1
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or absf(hit.position.y - a.y) > 0.35:
				FX.sparks(a + dir * front + Vector3(0, 0.05, 0), Color(1, 0.75, 0.35), 10, 4.0)
				_end_run(); return
			front = nf
			bead.position = Vector3(0, 0.1, -front)
			line.scale.z = maxf(0.01, front); line.position = Vector3(0, 0.03, -front * 0.5)
			spark_t -= dt
			if spark_t <= 0.0:
				spark_t = 0.05 if not phone else 0.12
				FX.sparks(bead_pos() + Vector3(0, 0.12, 0), Color(1, 0.8, 0.4), 3 if not phone else 2, 3.5)
			_burn()
			if front >= length: _end_run()
		"cool":
			cool_t += dt
			var k := clampf(cool_t / COOL_T, 0.0, 1.0)
			# white-hot -> orange -> a dull red -> scorched dark, then it fades out
			line_mat.emission = Color(1.0, 0.42, 0.06).lerp(Color(0.6, 0.12, 0.05), k)
			line_mat.emission_energy_multiplier = lerpf(1.8, 0.0, k)
			line_mat.albedo_color = Color(0.55, 0.14, 0.03).lerp(Color(0.12, 0.1, 0.09), k)
			if cool_t > COOL_T:
				line.scale.x = maxf(0.01, 1.0 - (cool_t - COOL_T) * 1.5)
				if cool_t > COOL_T + 0.65: queue_free()

func _end_run() -> void:
	state = "cool"; cool_t = 0.0; bead.visible = false; chalk.visible = false
	FX.puff(bead_pos() + Vector3(0, 0.15, 0), Color(0.7, 0.7, 0.72))

## The bead and the white-hot stretch behind it burn feet on the floor (a jump clears them).
func _burn() -> void:
	if player == null or combat == null: return
	var p := player.global_position
	if p.y - a.y > 0.45 or p.y - a.y < -0.6: return
	var rel := p - a; rel.y = 0
	var along := rel.dot(dir)
	var side := (rel - dir * along).length()
	var on_bead := absf(along - front) < 0.5 and side < 0.55
	var on_tail := along < front and along > front - HOT_LEN and side < 0.35 and player.is_on_floor()
	if not (on_bead or on_tail): return
	if float(combat.get("invuln")) > 0.0: return
	var from := p - (rel - dir * along).normalized() * 0.5 if side > 0.05 else p - dir
	combat.hurt_player(1, from)
	if Engine.has_meta("et_log"): print("[weld-seam] burned vesk (%s)" % ("bead" if on_bead else "tail"))
	player.velocity.y = maxf(player.velocity.y, 6.5)      # hot foot!
	FX.sparks(p + Vector3(0, 0.2, 0), Color(1, 0.7, 0.3), 12, 5.0)
	Snd.at("rail_spark", p, -2, 0.1, 0.1)
	Game.combat_event.emit("welder_burn", p)
