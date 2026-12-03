extends "res://scripts/enemy.gd"
## Patch Drone: Grudd Works' flying first-aider. A small round drone plastered with sticking plasters, a
## beanie rotor on top and a reel of glowing teal repair tape on its belly. It never attacks; it picks the
## most valuable crewmate nearby (Spot Welder > Plated Roller > Work-Crew Roller > Tin Hornet > Scrap
## Roller, hurt ones first), parks behind it (on the far side from Vesk) and tapes itself to it.
##   Tell       before linking it stops, its eye goes wide, it chirps, and the tape shoots out to the bot
##   Tether     a sagging teal tape with repair blobs running down it, and a teal bubble round the bot:
##              the bot slowly mends (smoke stops) and light hits on it are mostly soaked ("PATCHED",
##              no damage number). Kill-it-first reads from the tape and bubble, no health bar needed.
##   Counter    any hit on the drone snaps the tape (it re-links after a moment); three bolts scrap it.
##              A heavy hit on the bot (wrench, stomp, slam, lobber) bursts the bubble and snaps it too.
##   Alone      with nobody left to patch it panics: flies low, dithering, easy to swat
## main.spawn_bot("patch", ...); `--no-patch` spawns nothing in its place; `--enemy-test=patch` tests it.
## Dodger's ping (dodger_ping.gd) calls ping_stun(): the drone drops its tape and wobbles.
## Sound (art/sfx_new_features.py, `--no-new-sfx` for the old placeholders): a chirp and a tape zip on the tell,
## a repair hum loop on the drone while tethered, a twangy snap (plus a bubble pop on a burst), a worried warble
## now and then when it's alone, a sad boop when it's scrapped. Dodger calls it out (voiced, dodger.gd patch_seen).

const LINK_T := 0.55       # tell: eye wide, chirp, tape spooling out
const RELINK_T := 1.7      # after a snap
const HEAL := 0.45         # hp per second on the ward
const SEGS := 7

const PRIORITY := {"welder": 3.0, "plated": 2.6, "hoarder": 2.4, "crew_roller": 2.2, "hornet": 1.6, "roller": 1.0}

static var _tape_mesh: CylinderMesh
static var _tape_mat: StandardMaterial3D
static var _blob_mesh: SphereMesh
static var _bubble_mesh: SphereMesh
static var _bubble_mat: ShaderMaterial

var state := "arrive"      # arrive, seek, link, tether, alone
var st_t := 1.0
var ward: Node3D = null
var spot := Vector3.ZERO
var seek_t := 0.0
var wobble := 0.0
var floor_y := 0.0
var floor_t := 0.0
var alone_t := 0.0
var announced := false
var soak_t := 0.0
var blob_t := 0.0
var link_k := 0.0          # 0..1 how far the tape has spooled out
var hum: AudioStreamPlayer3D   # repair hum loop while tethered (patch_hum)
var panic_t := 0.0

var body: Node3D
var rotor: Node3D
var reel: Node3D
var nozzle: Node3D
var eye_m: StandardMaterial3D
var segs: Array = []
var blob: MeshInstance3D
var bubble: MeshInstance3D

func _ready() -> void:
	hp = 3.0; max_hp = 3.0; nuts = 6
	stagger_time = 0.25
	flier = true; hull_r = 0.32
	burst_color = Color(0.35, 1.0, 0.85)
	burst_scale = 0.7
	scrap_count = 8
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.5
	cs.shape = sh; add_child(cs)
	collision_mask = 0
	_cache()
	_build()
	_build_tape()
	st_t = 1.0

static func _cache() -> void:
	if _tape_mesh: return
	_tape_mesh = CylinderMesh.new(); _tape_mesh.top_radius = 0.05; _tape_mesh.bottom_radius = 0.05; _tape_mesh.height = 1.0
	_tape_mesh.radial_segments = 6; _tape_mesh.rings = 1
	_tape_mat = StandardMaterial3D.new(); _tape_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tape_mat.albedo_color = Color(0.45, 1.0, 0.88)
	_blob_mesh = SphereMesh.new(); _blob_mesh.radius = 0.08; _blob_mesh.height = 0.16; _blob_mesh.radial_segments = 8; _blob_mesh.rings = 4
	_bubble_mesh = SphereMesh.new(); _bubble_mesh.radius = 1.0; _bubble_mesh.height = 2.0; _bubble_mesh.radial_segments = 20; _bubble_mesh.rings = 10
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(0.3, 1.0, 0.85, 1.0);
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float bands = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 3.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp(rim * 0.85 + 0.05 + bands * 0.05, 0.0, 1.0);
}"""
	_bubble_mat = ShaderMaterial.new(); _bubble_mat.shader = sh

func _build() -> void:
	model = Node3D.new(); add_child(model)
	body = Node3D.new(); model.add_child(body)
	var mustard := Color(0.9, 0.66, 0.18)
	var dark := Color(0.17, 0.18, 0.2)
	var dome := SphereMesh.new(); dome.radius = 0.3; dome.height = 0.6; dome.radial_segments = 20; dome.rings = 10
	add_prop(body, dome, mustard, Vector3.ZERO, Vector3.ZERO, 0.25).scale = Vector3(1.0, 0.85, 1.0)
	add_prop(body, cyl(0.31, 0.07), dark, Vector3(0, -0.06, 0), Vector3.ZERO, 0.5)     # belt
	# sticking plasters crossed on its dome (it patches itself up too)
	var plaster := Color(0.95, 0.82, 0.66)
	add_prop(body, box(Vector3(0.09, 0.02, 0.42)), plaster, Vector3(0.0, 0.22, -0.02), Vector3(0.55, 0.6, 0.0), 0.0)
	add_prop(body, box(Vector3(0.09, 0.02, 0.42)), plaster, Vector3(0.0, 0.22, -0.02), Vector3(0.55, -0.6, 0.0), 0.0)
	# one big round eye, teal (the colour of its tape)
	add_prop(body, cyl(0.12, 0.05), dark, Vector3(0, 0.03, 0.27), Vector3(PI / 2, 0, 0), 0.6)
	eye_m = add_eye(body, Vector3(0, 0.03, 0.3), 0.085, Color(0.35, 1.0, 0.85), 4.0, 0.4)
	# beanie rotor
	add_prop(body, cyl(0.03, 0.16), dark, Vector3(0, 0.3, 0), Vector3.ZERO, 0.7)
	rotor = Node3D.new(); rotor.position = Vector3(0, 0.39, 0); body.add_child(rotor)
	add_prop(rotor, ball_mesh(0.045), Color(0.85, 0.25, 0.18), Vector3.ZERO, Vector3.ZERO, 0.3)
	for a in [0.0, PI]:
		var bl := add_prop(rotor, box(Vector3(0.36, 0.015, 0.08)), Color(0.85, 0.25, 0.18), Vector3(cos(a) * 0.19, 0, sin(a) * 0.19), Vector3(0.25, a, 0), 0.3)
		bl.rotation = Vector3(0.0, a, 0.25)
	# tape reel on its belly, and a nozzle that feeds the tape
	reel = Node3D.new(); reel.position = Vector3(0, -0.24, 0); body.add_child(reel)
	add_prop(reel, cyl(0.13, 0.16), dark, Vector3.ZERO, Vector3(0, 0, PI / 2), 0.6)
	var tape := add_prop(reel, cyl(0.11, 0.12), Color(0.35, 1.0, 0.85), Vector3.ZERO, Vector3(0, 0, PI / 2), 0.0, 2.2)
	tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_prop(body, cyl(0.025, 0.18, 0.045), dark, Vector3(0, -0.3, 0.16), Vector3(1.0, 0, 0), 0.7)
	nozzle = Node3D.new(); nozzle.position = Vector3(0, -0.36, 0.24); body.add_child(nozzle)
	# stubby legs (it lands on these when scrapped... and looks less like a ball)
	for x in [-0.14, 0.14]: add_prop(body, cyl(0.02, 0.14), dark, Vector3(x, -0.3, -0.08), Vector3(0.3, 0, x * 1.5), 0.7)
	for m in flash_mats: if chunk_mats.size() < 3: chunk_mats.append(m)
	break_parts = [rotor]

func _build_tape() -> void:
	for i in SEGS:
		var mi := MeshInstance3D.new(); mi.mesh = _tape_mesh; mi.material_override = _tape_mat
		mi.top_level = true; mi.visible = false; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi); segs.append(mi)
	blob = MeshInstance3D.new(); blob.mesh = _blob_mesh; blob.material_override = _tape_mat
	blob.top_level = true; blob.visible = false; blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)

func center() -> Vector3:
	return global_position

## True while this drone's bubble guards `b` (enemy.patch_guard asks).
func shielding(b: Node) -> bool:
	return not dead and state == "tether" and b == ward

## A light hit soaked by the bubble.
func soak(point: Vector3) -> void:
	if bubble: bubble.scale = bubble.scale * 1.12
	FX.hit_sparks(point, Vector3.UP, Color(0.45, 1.0, 0.88), 5)
	Snd.at("armor_tink" if Snd.has_sound("armor_tink") else "rail_spark", point, -10, 0.2, 0.06)
	if soak_t <= 0.0 and combat:
		soak_t = 0.6
		combat.float_text(point + Vector3(0, 0.4, 0), "PATCHED", Color(0.45, 1.0, 0.88), 32)

## The tape snaps (the drone was hit, pinged, or its bot took a heavy hit).
func snap(burst := false) -> void:
	if state != "tether" and state != "link": return
	if Engine.has_meta("et_log"): print("[patch] tape snapped%s" % (" (bubble burst)" if burst else ""))
	if ward and is_instance_valid(ward):
		var c: Vector3 = ward.center()
		if state == "tether":
			FX.ring(c, Color(0.45, 1.0, 0.88), 0.7)
			FX.sparks(c, Color(0.45, 1.0, 0.88), 10, 4.0)
			if burst and combat: combat.float_text(c + Vector3(0, 0.9, 0), "POP!", Color(0.6, 1.0, 0.9), 44)
	if Snd.has_sound("patch_snap"):
		Snd.at("patch_snap", global_position, -3, 0.12, 0.1)
		if burst and ward and is_instance_valid(ward): Snd.at("patch_bubble_pop", ward.center(), -2, 0.1, 0.1)
	else: Snd.at("rail_spark", global_position, -6, 0.15, 0.1)
	_drop_ward()
	state = "seek"; st_t = RELINK_T; seek_t = 0.0
	wobble = 1.0

func ping_stun(secs: float) -> void:
	snap()
	stun = maxf(stun, secs); st_t = maxf(st_t, secs + 0.6); wobble = 1.0

func _drop_ward() -> void:
	if bubble and is_instance_valid(bubble): bubble.queue_free()
	bubble = null
	if hum and is_instance_valid(hum): hum.queue_free()
	hum = null
	if ward and is_instance_valid(ward) and ward.get("patch_by") == self: ward.set("patch_by", null)
	ward = null
	link_k = 0.0
	for s in segs: (s as Node3D).visible = false
	blob.visible = false

func knock(v: Vector3) -> void:
	velocity += v * 2.0 + Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1))
	wobble = 1.0
	stun = maxf(stun, stagger_time)
	snap()

func can_startle() -> bool:
	return state != "arrive"

func _startle(away: Vector3, k: float) -> void:
	velocity += away * (2.5 + k * 2.5) + Vector3(0, 1.5 + k, 0)
	wobble = 1.0; pop = maxf(pop, 0.5)

func _kind_of(b: Node) -> String:
	var k: String = b.kind() if b.has_method("kind") else ""
	if k == "roller" and b.get("plated") == true and float(b.get("armor")) > 0.0: k = "plated"
	return k

## Best crewmate to patch: priority by type, hurt ones first, nearer ones first; not one another drone has.
func _pick_ward() -> Node3D:
	var best: Node3D = null
	var bs := -INF
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.dead or not (b is Node3D): continue
		var k := _kind_of(b)
		if not PRIORITY.has(k): continue
		var pb = b.get("patch_by")
		if pb != null and is_instance_valid(pb) and pb != self and not pb.dead: continue
		if b.get("state") in ["drop", "fuse", "launched"]: continue
		var s: float = PRIORITY[k]
		var mh := float(b.get("max_hp"))
		if mh > 0.0: s += (1.0 - float(b.get("hp")) / mh) * 1.5
		s -= global_position.distance_to((b as Node3D).global_position) / 12.0
		if s > bs: bs = s; best = b
	return best

## Where to hover: behind the ward (far side from Vesk), up a little.
func _ward_spot() -> Vector3:
	var wc: Vector3 = ward.center()
	var back := wc - player.global_position; back.y = 0
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	var up := 1.3 if int(ward.get("collision_mask")) == 0 else 1.9     # flyers: just above them
	return wc + back * 1.5 + Vector3(0, up, 0)

func _physics_process(dt: float) -> void:
	if dead: return
	tick_common(dt)
	_animate(dt)
	if paused():
		for s in segs: (s as Node3D).visible = false
		blob.visible = false
		return
	var pp := player.global_position
	soak_t = maxf(0.0, soak_t - dt)
	floor_t -= dt
	if floor_t <= 0.0: floor_t = 0.2; _probe_floor()
	st_t -= dt
	if ward and (not is_instance_valid(ward) or ward.dead or ward.get("state") == "launched"):
		if state == "tether" or state == "link":
			if Engine.has_meta("et_log"): print("[patch] ward lost")
			Snd.at(Snd.alt("patch_snap", "rail_spark"), global_position, -8, 0.15, 0.1)
		_drop_ward(); state = "seek"; st_t = 0.6
	var goal := global_position
	match state:
		"arrive":
			goal = global_position + Vector3(0, -0.5, 0)
			if st_t <= 0.0: state = "seek"; st_t = 0.2
		"seek", "alone":
			seek_t -= dt
			if seek_t <= 0.0 and ward == null:
				seek_t = 0.4
				var w := _pick_ward()
				if w: ward = w; ward.set("patch_by", self); state = "seek"; alone_t = 0.0
				elif state != "alone": state = "alone"; alone_t = 0.0; panic_t = 0.0
			if state == "alone":
				alone_t += dt
				# nobody left to patch: a worried warble now and then (patch_panic)
				panic_t -= dt
				if panic_t <= 0.0:
					panic_t = randf_range(3.5, 5.5)
					Snd.at(Snd.alt("patch_panic", ""), global_position, -3, 0.08, 0.6)
				# nobody to patch: dither about low, keeping away from Vesk (easy to swat)
				var a := atan2(global_position.z - pp.z, global_position.x - pp.x) + sin(t * 0.7) * 0.8
				var r := 6.5 if alone_t < 5.0 else 4.5
				goal = pp + Vector3(cos(a) * r, 0, sin(a) * r); goal.y = floor_y + (2.2 if alone_t < 5.0 else 1.4)
			elif ward:
				goal = _ward_spot()
				if st_t <= 0.0 and stun <= 0.0 and global_position.distance_to(goal) < 2.2: _start_link()
		"link":
			goal = _ward_spot()
			link_k = clampf(1.0 - st_t / LINK_T, 0.0, 1.0)
			if st_t <= 0.0: _start_tether()
		"tether":
			goal = _ward_spot()
			link_k = 1.0
			if ward.has_method("patch_heal"): ward.patch_heal(HEAL * dt)
			if bubble:
				var r := _bubble_r(ward)
				bubble.scale = bubble.scale.lerp(Vector3.ONE * r * (1.0 + sin(t * 4.0) * 0.03), 1.0 - exp(-8.0 * dt))
				bubble.global_position = ward.center()
	# fly there; keep clear of Vesk
	var steer := (goal - global_position) * (2.6 if state != "arrive" else 3.0)
	var away := global_position - pp; away.y = 0
	if away.length() < 3.5: steer += away.normalized() * (3.5 - away.length()) * 3.5
	if stun <= 0.0: velocity = velocity.lerp(steer.limit_length(9.0), 1.0 - exp(-3.0 * dt))
	else: velocity *= exp(-1.5 * dt)
	global_position += velocity * dt
	if global_position.y < floor_y + 0.8: global_position.y = lerpf(global_position.y, floor_y + 0.8, 0.3)
	clamp_to_zone()
	var look := pp + Vector3(0, 0.9, 0)
	if ward and state in ["link", "tether"]: look = ward.center()
	var fl := look - global_position; fl.y = 0
	if fl.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(fl.x, fl.z), 1.0 - exp(-6.0 * dt))
	_draw_tape(dt)

func _bubble_r(b: Node3D) -> float:
	match _kind_of(b):
		"welder": return 0.85
		"hornet": return 1.05
		_: return 0.8

func _start_link() -> void:
	state = "link"; st_t = LINK_T
	pop = 0.7; eye_open = 1.0
	if eye_m: eye_m.emission_energy_multiplier = 10.0
	if Snd.has_sound("patch_chirp"):
		Snd.at("patch_chirp", global_position, -3, 0.1, 0.2)
		Snd.at("patch_tape_shoot", global_position, -4, 0.08, 0.15)
	else:
		Snd.at("hook_lock", global_position, -6, 0.1, 0.2)
		Snd.at("rail_unlock" if Snd.has_sound("rail_unlock") else "hook_lock", global_position, -12, 0.1, 0.1)
	if not announced:
		announced = true
		Game.combat_event.emit("patch_seen", global_position)
		if combat and not Engine.has_meta("patch_seen"):
			Engine.set_meta("patch_seen", true)    # the first one of a run says what to do
			combat.float_text(global_position + Vector3(0, 0.8, 0), "PATCH DRONE! HIT IT FIRST", Color(0.45, 1.0, 0.88), 38)
	if Engine.has_meta("et_log"): print("[patch] linking to ", _kind_of(ward))

func _start_tether() -> void:
	state = "tether"
	bubble = MeshInstance3D.new(); bubble.mesh = _bubble_mesh; bubble.material_override = _bubble_mat
	bubble.top_level = true; bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ward.add_child(bubble); bubble.global_position = ward.center(); bubble.scale = Vector3.ONE * 0.2
	FX.sparks(ward.center(), Color(0.45, 1.0, 0.88), 10, 3.0)
	Snd.at("chars_roller_hop", ward.center(), -10, 0.2, 0.3)
	# a soft repair hum rides on the drone while the tape holds (stopped in _drop_ward)
	if hum == null: hum = Snd.loop3("patch_hum", self, -3.0, 4.0, 30.0, randf_range(0.95, 1.08))

## The tape: a sagging curve from the nozzle to the ward, spooling out during the link, with repair
## blobs sliding down it while tethered.
func _draw_tape(dt: float) -> void:
	var on := ward != null and is_instance_valid(ward) and state in ["link", "tether"]
	if not on:
		for s in segs: (s as Node3D).visible = false
		blob.visible = false
		return
	var a := nozzle.global_position
	var b: Vector3 = ward.center()
	var d := a.distance_to(b)
	var sag := Vector3(0, -minf(0.6, d * 0.12) * (1.0 if state == "tether" else 0.4), 0)
	var mid := (a + b) * 0.5 + sag + Vector3(0, sin(t * 6.0) * 0.06, 0)
	var thick := 1.0 + (0.5 if state == "link" else 0.15 * sin(t * 9.0))
	var prev := a
	for i in SEGS:
		var u := float(i + 1) / SEGS
		var seg: MeshInstance3D = segs[i]
		if u > link_k + 0.001 and state == "link":
			seg.visible = false; continue
		var p := _bez(a, mid, b, u)
		var v := p - prev
		var l := v.length()
		if l < 0.01: seg.visible = false; continue
		seg.visible = true
		seg.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, v / l)).scaled(Vector3(thick, l, thick)), prev + v * 0.5)
		prev = p
	if state == "tether":
		blob_t += dt * 1.6
		if blob_t >= 1.0:
			blob_t = 0.0
			if Device.tier() != "phone" or randf() < 0.5: FX.sparks(b, Color(0.45, 1.0, 0.88), 3, 1.8)
		blob.visible = true
		blob.global_position = _bez(a, mid, b, blob_t)
		blob.scale = Vector3.ONE * (1.0 + sin(blob_t * PI) * 0.5)
	else:
		blob.visible = false

static func _bez(a: Vector3, m: Vector3, b: Vector3, u: float) -> Vector3:
	return a.lerp(m, u).lerp(m.lerp(b, u), u)

func _probe_floor() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -20, 0)); q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): floor_y = hit.position.y

func _animate(dt: float) -> void:
	if rotor: rotor.rotation.y += dt * (30.0 if state != "alone" else 42.0)
	if reel: reel.rotation.x += dt * (14.0 if state == "link" else 2.5 if state == "tether" else 0.0)
	wobble = maxf(0.0, wobble - dt * 2.0)
	if eye_m: eye_m.emission_energy_multiplier = lerpf(eye_m.emission_energy_multiplier, 4.0 + (2.0 * sin(t * 6.0) if state == "tether" else 0.0), 1.0 - exp(-4.0 * dt))
	eye_open = 0.1 if state == "arrive" and st_t > 0.4 else (1.0 if state != "alone" else 0.8 + 0.2 * sin(t * 9.0))
	if body:
		var tilt := clampf(Vector2(velocity.x, velocity.z).length() * 0.05, 0.0, 0.3)
		var panic := 0.25 if state == "alone" else 0.0
		body.rotation = Vector3(tilt + sin(t * 23.0) * wobble * 0.3, 0, sin(t * 29.0) * wobble * 0.45 + sin(t * (1.9 + panic * 20.0)) * (0.06 + panic * 0.4))
		body.position.y = sin(t * 2.6) * 0.06

## Scrapped mid-patch: a style bonus (fight_reward.gd pays "patch_cut").
func die(self_destruct := false) -> void:
	if not dead and not self_destruct and state == "tether": Game.combat_event.emit("patch_cut", center())
	super.die(self_destruct)

func _death_fx(self_destruct: bool) -> void:
	_drop_ward()
	Snd.at(Snd.alt("patch_scrap", "rail_spark"), center(), -4 if not Snd.has_sound("patch_scrap") else -1, 0.1, 0.1)
	FX.sparks(center(), Color(0.45, 1.0, 0.88), 14, 5)
	_break_up(self_destruct)

func _exit_tree() -> void:
	if bubble and is_instance_valid(bubble): bubble.queue_free()
	if ward and is_instance_valid(ward) and ward.get("patch_by") == self: ward.set("patch_by", null)
