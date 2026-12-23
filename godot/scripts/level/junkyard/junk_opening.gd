extends Node3D
## The live half of the junkyard opening polish (built by scripts/level/areas/w_junk_opening.gd, which has the
## overview and the flags). Runs only what is still ahead of the player, then sleeps:
##   - first fight: the first time a Scrap Roller lights its red ring, a card says what the ring means and that
##     the wrench sends it back; when the hornet wave drops, Dodger shouts that the wrench won't reach it and a
##     card names the fire button for the device in hand (keyboard, pad or touch). Both are story-critical
##     teaching moments (Teach director prio 0, allowed mid-fight).
##   - Lucky Clank: a capsule machine that rattles a sprocket loose per wrench hit and pays out a jackpot (a
##     shower of sprockets and a hull cell) on the third. Remembered in the save.
##     `--clank-test` hits it three times a second apart and prints the wallet after each, but never quits
##     (it doubles as a screenshot helper): pair it with --shot=<png> --frames=<n>, or kill the run.
##   - tram roof: a one-time line the first time Vesk stands on the stalled tram.
##   - plaza reveal: once, the first time Vesk crosses the Scrapline gap with Dodger flying (see the area file).
## Lines are voiced (audio/voice/junk_*, art/voice_junk_opening.py, script.json "junk_opening"); a line whose file is
## missing (or `--no-new-voice2`) shows as a subtitle with a chirp instead.

const Mats := preload("res://scripts/mats.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const O237 := preload("res://scripts/level/open237/open237.gd")

var fight := true
var reveal := true
var roof := Rect2()
var roof_y := 3.0
var clank_at := Vector3.INF
var clank_yaw := 0.0

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const KEY_REVEAL := "junk:plaza_reveal"
const KEY_CLANK := "junk:lucky_clank"
const KEY_ROOF := "junk:tram_roof"
## the Scrapline gap and the cable above it (final coordinates): crossing it starts the reveal
const GAP := Rect2(-5.5, 58.0, 11.0, 13.5)

var _t := 0.0
var _tick := 0.0
var _fuse_done := false
var _hornet_done := false
var _hornet: Node3D                  # the first fight's hornet, while its objective line is up
var _hornet_obj := false
var _roof_done := false
var _revealed := false
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _reveal_t := -1.0
var _route_line := -1.0              # > 0: Dodger's route directions are due once the cast is quiet
var _turn := 0.0                     # the view turns this far toward the mast while it is open (radians)

func _ready() -> void:
	Game.zone_cleared.connect(func(id: String): if id == "dodger_launch": _route_line = 0.6)
	if clank_at != Vector3.INF:
		var c := Clank.new(); c.position = clank_at; c.rotation.y = clank_yaw; add_child(c)
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or Game.story == null: return
	_t += dt
	if _reveal_t >= 0.0: _reveal_tick(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1                                           # the checks below run ~10 times a second
	if _route_line > 0.0:
		_route_line -= 0.1
		if _route_line <= 0.0:
			# stale once the story is past the plaza (it used to slip into the opening of the shift cutscene, in the
			# quiet of its fade from gameplay, when the cast had been talking non-stop since the launch crank)
			if Game.story.current_id() not in ["dodger_launch", "plaza"]: _route_line = -1.0
			elif Game.input_locked: _route_line = 0.5
			elif Snd.voice_queue.is_empty() and not (Snd.voice_player and Snd.voice_player.playing):
				_route_line = -1.0
				say("dodger", "The plaza's down the old tram line! Jump the gap, or grab the cable and ride it in.", "junk_route_1")
			else: _route_line = 0.5
	var st = Game.story
	var zid: String = st.current_id()
	if fight and zid == "junkyard" and st.active: _fight_checks(st)
	var p := pl.global_position
	if roof.size.x > 0.0 and not _roof_done and roof.has_point(Vector2(p.x, p.z)) and p.y > roof_y - 0.4:
		_roof_done = true
		if not _data().get(KEY_ROOF, false):
			_data()[KEY_ROOF] = true
			if Game.is_complete("dodger_launch"): say("dodger", "Somebody stashed crates on the tram roof! Finders keepers.", "junk_roof_dodger")
			else: say("vesk", "Huh. Somebody's stash. Finders keepers.", "junk_roof_vesk")
	# over the gap in the air (or on the cable), or already across: a fall into the gap does not count
	if reveal and not _revealed and GAP.has_point(Vector2(p.x, p.z)) and (p.y > 0.3 or (p.z < 66.5 and p.y > -0.5)) \
			and Game.is_complete("dodger_launch") and not Game.is_complete("plaza") and not Game.input_locked:
		_revealed = true
		if not _data().get(KEY_REVEAL, false): _start_reveal(pl)

## a voiced line (queued behind whatever is playing; Snd.voice subtitles it), or, without its file, a line on the
## subtitle bar: Snd's own signal either way, so the HUD and the teach log both see it
static func say(who: String, text: String, id := "") -> void:
	if id != "" and Snd.has_voice(id):
		Snd.voice(id)
		return
	Snd.line_started.emit("junk_opening", who, text)
	if who == "dodger" and Game.player: Snd.at("chars_dodger_happy", Game.player.global_position + Vector3(0, 2, 0), -8, 0.05)

# ---------------------------------------------------------------- the first fight
func _fight_checks(st) -> void:
	if not _fuse_done:
		for b in st.alive:
			if is_instance_valid(b) and not b.dead and ((b.get("state") == "fuse" and b.get("plated") != true) or preload("res://scripts/level/teach415/teach415.gd").roller_close(b)):   # teach415: up as it rolls in, before the ring
				_fuse_done = true
				var show := func():
					var how := HintDev.pick({ kb = "Step out of the ring, or swing first (F): the wrench bats the Roller back at its friends.",
						pad = "Step out of the ring, or swing first ({melee}): the wrench bats the Roller back at its friends.",
						touch = "Step out of the ring, or HIT it first: the wrench bats the Roller back at its friends." })
					Game.hud.toast("RED RING = BOOM", how, Color(1.0, 0.45, 0.3), 4.5)
					return 4.5
				Teach.request("junk_fuse", show, { prio = 0, fight_ok = true, talk_ok = true, ttl = 14.0, dur = 4.5 })
				break
	# the hornet is down with rollers still about: back to the fight's own objective
	if _hornet_obj and (not is_instance_valid(_hornet) or _hornet.dead):
		_hornet_obj = false; _hornet = null
		if not O237.on() or st.alive.any(func(x): return is_instance_valid(x) and not x.dead):   # open237: none left = no flip back
			Game.objective_set.emit("junkyard", st.zones[st.index].get("objective", ""))
	if not _hornet_done:
		for b in st.alive:
			if is_instance_valid(b) and not b.dead and b.has_method("kind") and b.kind() == "hornet":
				_hornet_done = true; _hornet = b; _hornet_obj = true
				say("dodger", "A flyer! Your wrench won't reach it. Shoot it down!", "junk_hornet_1")
				var hw: WeakRef = weakref(b)
				var show := func():
					if O237.on() and (hw.get_ref() == null or hw.get_ref().dead): return 0.01   # open237: the hornet is already down
					var how := HintDev.pick({ kb = "Click to fire your blaster. It locks onto the bot nearest the crosshair.",
						pad = "Pull {fire} to fire your blaster. It locks onto the bot nearest the crosshair.",
						touch = "Hold FIRE to shoot. It locks onto the bot nearest the crosshair." })
					Game.hud.toast("BLASTER", how, Color(0.45, 0.85, 1.0), 4.5)
					return 4.5
				Teach.request("junk_blaster", show, { prio = 0, fight_ok = true, talk_ok = true, ttl = 20.0, dur = 4.5 })
				Game.objective_set.emit("junkyard", HintDev.pick({ kb = "Shoot the hornet down (click to fire)",
					pad = "Shoot the hornet down ({fire} to fire)", touch = "Shoot the hornet down (hold FIRE)" }))
				break

# ---------------------------------------------------------------- the plaza reveal
func _start_reveal(pl: Node3D) -> void:
	_data()[KEY_REVEAL] = true
	_reveal_t = 0.0
	if OS.get_cmdline_user_args().has("--reveal-log"): print("[reveal] at %s" % pl.global_position)
	# the leap hangs for a breath (only in the air: on the cable the ride itself is the moment)
	if not pl.get("grounded") and not pl.get("riding"): FX.slow(0.45, 0.9)
	# the camera opens up (wider, further back, a touch higher): eased in _reveal_tick
	# the plaza's theme cuts in on a sting instead of waiting for the border
	Snd.sting("sting_unlock", -2.0)
	var d = Snd.director
	if d and Snd.adaptive and not d.get("combat"):
		d.area = "plaza"; d.cand = "plaza"
		Snd.set_track(d._music_for(), 0.8, 0.0)
	Game.hud.show_banner("SKYHARBOR", "Follow the signal to the mast", Color(1.0, 0.82, 0.45))
	_make_beam()

func _make_beam() -> void:
	var L = Game.level
	var dish: Node3D = L.get("dish_pivot") if L else null
	if dish == null or not is_instance_valid(dish): return
	var top := dish.global_position
	if OS.get_cmdline_user_args().has("--reveal-log"): print("[reveal] beam at %s" % top)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# mixed, not added: an added orange washes out to white against the bright afternoon sky
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.42, 0.08, 0.0)
	var cm := CylinderMesh.new(); cm.top_radius = 6.0; cm.bottom_radius = 1.6; cm.height = 160.0
	cm.radial_segments = 12; cm.rings = 1; cm.cap_top = false; cm.cap_bottom = false
	# turn the view part of the way toward it, so the plaza ahead and the beam share the frame
	var cam = Game.cam
	if cam and "yaw" in cam:
		var to := top - (cam as Node3D).global_position
		_turn = clampf(angle_difference(float(cam.yaw), atan2(to.x, to.z)) * 0.45, -0.32, 0.32)
	_beam = MeshInstance3D.new(); _beam.mesh = cm; _beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam); _beam.global_position = top + Vector3(0, 80.0, 0)

## the reveal's timeline, in real seconds (lines, the beam's pulses), then it cleans up after itself
func _reveal_tick(dt: float) -> void:
	var was := _reveal_t
	_reveal_t += dt / maxf(Engine.time_scale, 0.05)
	var t := _reveal_t
	if was < 1.3 and t >= 1.3: say("dodger", "Whoa! Vesk, look! That beam on the mast. That's the signal!", "junk_reveal_1")
	if was < 5.0 and t >= 5.0: say("vesk", "Course it's on top of something tall.", "junk_reveal_2")
	# the camera: eases open over 0.9 s, holds, settles back by 5.5 s
	var cam = Game.cam
	if cam and "extra_fov" in cam:
		var k := 0.0
		if t < 0.9: k = sin(t / 0.9 * PI * 0.5)
		elif t < 3.3: k = 1.0
		elif t < 5.5: k = 0.5 + 0.5 * cos((t - 3.3) / 2.2 * PI)
		cam.extra_fov = 14.0 * k; cam.extra_boom = 2.2 * k; cam.extra_pitch = 0.2 * k
		cam.extra_yaw = _turn * k
	if OS.get_cmdline_user_args().has("--reveal-log") and int(was) != int(t):
		var c3 := get_viewport().get_camera_3d()
		if c3 and _beam: print("[reveal] frame %d beam base on screen %s in view %s" % [Engine.get_process_frames(), c3.unproject_position(_beam.global_position - Vector3(0, 70, 0)), c3.is_position_in_frustum(_beam.global_position - Vector3(0, 70, 0))])
		print("[reveal] t %.1f extra %.1f beam %s alpha %.2f fov %.1f" % [t, Game.cam.extra_fov, _beam != null and _beam.is_visible_in_tree(), _beam_mat.albedo_color.a if _beam_mat else -1.0, c3.fov if c3 else -1.0])
	if _beam:
		# fades up, pulses with the broadcast while the lines play, fades away
		var a := clampf(t / 0.6, 0.0, 1.0) * clampf((13.0 - t) / 3.0, 0.0, 1.0)
		var pulse := 0.55 + 0.45 * maxf(0.0, sin(t * 3.4))
		_beam_mat.albedo_color = Color(1.0, 0.42, 0.08, 0.62 * a * pulse)
	if t > 13.5:
		_reveal_t = -1.0
		if _beam: _beam.queue_free(); _beam = null

# ---------------------------------------------------------------- Lucky Clank
## A sulky capsule machine: each wrench hit (or shot) rattles a sprocket loose; the third pays the jackpot.
class Clank extends StaticBody3D:
	var dead := false
	var hits := 0
	var body: Node3D
	var balls: MultiMeshInstance3D
	var globe: MeshInstance3D
	var wob := 0.0
	var crank_pivot: Node3D       # crank_small handle (null with --no-crank-small)
	const KEY := "junk:lucky_clank"

	func _ready() -> void:
		collision_layer = 1 | 4; collision_mask = 0
		var spent: bool = Game.data and (Game.data.get("collected", {}) as Dictionary).get(KEY, false)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(0.9, 1.75, 0.8)
		cs.shape = sh; cs.position.y = 0.875; add_child(cs)
		body = Node3D.new(); add_child(body)
		var red := Mats.paint(Color(0.78, 0.2, 0.16))
		var brass := Mats.brass()
		_box(Vector3(0, 0.08, 0), Vector3(0.9, 0.16, 0.8), Mats.std(Color(0.18, 0.19, 0.21), 0.7, 0.5))
		_box(Vector3(0, 0.55, 0), Vector3(0.78, 0.8, 0.68), red)
		_box(Vector3(0, 0.97, 0), Vector3(0.84, 0.06, 0.74), brass)
		_box(Vector3(0, 0.42, 0.36), Vector3(0.3, 0.22, 0.06), Mats.std(Color(0.1, 0.1, 0.11), 0.6, 0.4))   # the chute
		const SmallCrank := preload("res://scripts/level/crank_small/small_crank.gd")
		if SmallCrank.enabled():    # crank_small: a crank179-style hub/gear/handle beside the chute (where zz_signs155 put the disc)
			crank_pivot = SmallCrank.build(body, Vector3(0.26, 0.42, 0.34), Vector3.ZERO, 0.55, -0.5)
		else:
			var crank := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.1; cm.bottom_radius = 0.1; cm.height = 0.08; cm.radial_segments = 10
			crank.mesh = cm; crank.material_override = brass; crank.position = Vector3(0, 0.72, 0.37); crank.rotation.x = PI / 2; body.add_child(crank)
		var lb := Label3D.new(); lb.text = "LUCKY CLANK\n1 SPROCKET"; lb.font_size = 40; lb.pixel_size = 0.004
		lb.modulate = Color(1.0, 0.88, 0.5); lb.outline_size = 6; lb.position = Vector3(0, 0.62, 0.35); body.add_child(lb)
		globe = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.4; sm.height = 0.78; sm.radial_segments = 16; sm.rings = 8
		var gl := StandardMaterial3D.new(); gl.albedo_color = Color(0.75, 0.9, 1.0, 0.28); gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gl.roughness = 0.05; gl.metallic = 0.2
		globe.mesh = sm; globe.material_override = gl; globe.position = Vector3(0, 1.36, 0); body.add_child(globe)
		var cap := MeshInstance3D.new(); var capm := CylinderMesh.new(); capm.top_radius = 0.12; capm.bottom_radius = 0.2; capm.height = 0.12; capm.radial_segments = 10
		cap.mesh = capm; cap.material_override = red; cap.position = Vector3(0, 1.78, 0); body.add_child(cap)
		preload("res://scripts/level/clank537/clank537.gd").machine(globe, cap, brass)   # clank537
		if spent:
			dead = true; globe.visible = false
			return
		add_to_group("targets"); add_to_group("crate")
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		var bmesh := SphereMesh.new(); bmesh.radius = 0.08; bmesh.height = 0.16; bmesh.radial_segments = 8; bmesh.rings = 4
		mm.mesh = bmesh; mm.instance_count = 16
		var cols := [Color(1, 0.3, 0.25), Color(1, 0.8, 0.2), Color(0.3, 0.8, 1.0), Color(0.5, 1.0, 0.45), Color(1, 0.5, 0.85)]
		var rng := RandomNumberGenerator.new(); rng.seed = 77
		for i in 16:
			var a := rng.randf() * TAU; var r := rng.randf_range(0.0, 0.26)
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, 1.06 + rng.randf_range(0.0, 0.3) + (0.26 - r) * 0.2, sin(a) * r)))
			mm.set_instance_color(i, cols[i % cols.size()])
		var bm := StandardMaterial3D.new(); bm.vertex_color_use_as_albedo = true; bm.roughness = 0.3
		preload("res://scripts/level/clank537/clank537.gd").balls(mm, bm)   # clank537
		balls = MultiMeshInstance3D.new(); balls.multimesh = mm; balls.material_override = bm; body.add_child(balls)
		set_process(false)
		F1011.add(self)
		# `--clank-test`: three hits a second apart, then prints the wallet (headless check)
		if OS.get_cmdline_user_args().has("--clank-test"):
			for i in 3:
				if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5 + i): return
				var n0: int = Game.nuts()
				damage(1.0, center(), Vector3.FORWARD)
				print("[clank-test] hit %d dead=%s nuts %d -> %d" % [i + 1, dead, n0, Game.nuts()])

	func _box(p: Vector3, s: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s
		mi.mesh = preload("res://scripts/level/clank537/clank537.gd").panel(s) if preload("res://scripts/level/clank537/clank537.gd").ON else bm; mi.material_override = m; mi.position = p; body.add_child(mi)   # clank537

	func center() -> Vector3:
		return global_position + Vector3(0, 0.9, 0)

	## f1011: Continue has read the save: empty, as _ready leaves a spent one
	func reload_from_save() -> void:
		if dead or not F1011.taken(KEY): return
		dead = true; globe.visible = false; balls.visible = false
		remove_from_group("targets"); remove_from_group("crate")

	func damage(_amount: float, point: Vector3, dir: Vector3) -> bool:
		if dead: return false
		hits += 1; wob = 1.0; set_process(true)
		FX.hit_sparks(point, dir, Color(1, 0.85, 0.55), 6)
		Snd.at("melee_hit", point, -10, 0.15, 0.05)
		var c := center() + global_transform.basis.z * 0.45
		if hits < 3:
			Snd.at("nut_pickup" if Snd.has_sound("nut_pickup") else "melee_hit", c, -6, 0.2, 0.0)
			if Game.combat: Game.combat.drop_nuts(c, 1)
			return false
		dead = true
		remove_from_group("targets")
		(Game.data.collected as Dictionary)[KEY] = true
		FX.ring(c, Color(1.0, 0.8, 0.3), 1.0); FX.sparks(c + Vector3(0, 0.5, 0), Color(1, 0.8, 0.3), 18, 5.0); FX.shake(0.25)
		Snd.at("coin_burst" if Snd.has_sound("coin_burst") else "sprocket_burst", c, -2, 0.05, 0.0)
		Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat:
			Game.combat.drop_nuts(c, 14)
			Game.combat.drop_cell(c + Vector3(0, 0.2, 0))
		if balls: balls.visible = false
		if globe: globe.visible = false
		FX.explosion(globe.global_position if globe else c, 0.35, [])
		if Game.is_complete("dodger_launch") and randf() < 0.5:
			load("res://scripts/level/junkyard/junk_opening.gd").say("dodger", "Jackpot! Vesk, you're a natural at vandalism.", "junk_clank_dodger")
		else: load("res://scripts/level/junkyard/junk_opening.gd").say("vesk", "Ha. Knew that thing still owed me.", "junk_clank_vesk")
		return true

	func _process(dt: float) -> void:
		wob = maxf(0.0, wob - dt * 3.0)
		body.rotation = Vector3(sin(wob * 22.0) * 0.08 * wob, 0, cos(wob * 17.0) * 0.06 * wob)
		if crank_pivot: crank_pivot.rotate_z(-dt * 16.0 * wob)    # each hit cranks the handle round
		if wob <= 0.0: set_process(false)
