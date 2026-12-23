extends Node3D
## The live half of the Dock Plaza / Cargo Docks polish (built by scripts/level/areas/w_plaza_polish.gd, which has
## the overview and the flags). Checks run ~10 times a second and only for what is still ahead:
##   - the Runaway Drum: plaza after-fight banter still queued when the chase starts is dropped
##   - the Tootle Cart (busker's barrel organ, plaza): a note per hit, the tune and the tip hat on the third;
##     citizens close by stop to hop and wave along. Remembered in the save (plaza:busker).
##   - the clock-gallery lookout (plaza): the first time Vesk stands on the gallery out of a fight, the camera
##     opens up and turns toward the docks, Dodger names the districts and a forgotten tip tin pops (plaza:lookout)
##   - the sky-fish weigh-in scale (Pier A): stepping on spins the needle every time; the first time out of a
##     fight the cast joke about it and the fishmonger's jar tips out (docks:scale)
##   - the stowaway's shelf (Pier A): a one-time line the first time Vesk stands on it out of a fight (docks:shelf)
## Lines are voiced (audio/voice/pz_*, art/voice_plaza_polish.py, script.json "plaza_polish"); a line whose file is
## missing shows as a subtitle with a chirp instead (junk_opening.gd say()). No per-frame allocations: the props
## are built once, the scale's needle and the cart's wobble only animate while they move.

const Mats := preload("res://scripts/mats.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const Junk := preload("res://scripts/level/junkyard/junk_opening.gd")

var fight := true
var busker_at := Vector3.INF
var busker_yaw := 0.0
var gallery := Rect2()
var gallery_y := 12.2
var tin_at := Vector3.INF
var scale_at := Vector3.INF
var scale_yaw := 0.0
var shelf := Rect2()
var shelf_y := 3.0

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const KEY_LOOKOUT := "plaza:lookout"
const KEY_SCALE := "docks:scale"
const KEY_SHELF := "docks:shelf"
const DRUM_PURGE := ["dock_clear_1", "dock_clear_2", "dock_clear_3", "sky_plaza_turbines_1"]
const DOCKS := Vector3(69.0, 0.0, 30.0)

var _tick := 0.0
var _lookout_done := false
var _look_t := -1.0
var _turn := 0.0
var _tin: MeshInstance3D
var _shelf_done := false
var _scale_on := false            # Vesk is standing on the scale (a new step spins it again)
var _scale_spin := 0.0            # seconds of spin left
var _needle: Node3D
var _scale_post: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if fight: Game.zone_entered.connect(_on_zone)
	if busker_at != Vector3.INF:
		var b := Busker.new(); b.position = busker_at; b.rotation.y = busker_yaw; add_child(b)
	if tin_at != Vector3.INF and not _data().get(KEY_LOOKOUT, false): _make_tin()
	if scale_at != Vector3.INF: _make_scale()
	_lookout_done = gallery.size.x <= 0.0 or _data().get(KEY_LOOKOUT, false)
	_shelf_done = shelf.size.x <= 0.0 or _data().get(KEY_SHELF, false)
	F1011.add(self)
	if OS.get_cmdline_user_args().has("--plaza-polish-test"): _self_test.call_deferred()

## f1011: Continue has read the save
func reload_from_save() -> void:
	if F1011.taken(KEY_LOOKOUT):
		_lookout_done = true
		if is_instance_valid(_tin): _tin.queue_free()
		_tin = null
	if F1011.taken(KEY_SHELF): _shelf_done = true

## `--plaza-polish-test` (headless, with --no-bots): visits each find in turn and prints what it paid and saved
func _self_test() -> void:
	var line_log := func(id, who, txt): print("[pp-test] line %s %s: %s" % [id, who, txt])
	Snd.line_started.connect(line_log)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	var pl: Node3D = Game.player
	var busk: Node = null
	for c in get_children(): if c.has_method("damage"): busk = c
	var stops := [["scale", scale_at + Vector3(0, 0.25, 0)], ["shelf", Vector3(shelf.get_center().x, shelf_y + 0.1, shelf.get_center().y)],
		["lookout", Vector3(gallery.get_center().x - 2.0, gallery_y + 0.1, gallery.get_center().y)]]
	for st in stops:
		var n0: int = Game.nuts()
		pl.global_position = st[1]; pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
		print("[pp-test] %s at %s: wallet %d -> %d, keys %s" % [st[0], pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), n0, Game.nuts(), _keys()])
	if busk:
		pl.global_position = busk.global_position + Vector3(2.0, 0.2, 0); pl.velocity = Vector3.ZERO
		for i in 4:
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.2): return
			var n0: int = Game.nuts()
			busk.damage(1.0, busk.center(), Vector3.FORWARD)
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
			print("[pp-test] busker hit %d: wallet %d -> %d, keys %s" % [i + 1, n0, Game.nuts(), _keys()])
	var left := [KEY_LOOKOUT, KEY_SCALE, KEY_SHELF, "plaza:busker"].filter(func(k): return not _keys().has(k))      # t859: a verdict, not only a log
	print("[pp-test] %s" % ("ALL PASS: every find paid" if left.is_empty() else "FAIL: never paid %s" % [left]))
	get_tree().quit(0 if left.is_empty() else 1)

func _keys() -> Array:
	var out := []
	for k in [KEY_LOOKOUT, KEY_SCALE, KEY_SHELF, "plaza:busker"]: if _data().get(k, false): out.append(k)
	return out

static func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

## the chase starts: whatever is left of the plaza's after-fight banter is not said over it
func _on_zone(id: String) -> void:
	if id != "sp_drum": return
	var q: Array = Snd.voice_queue
	for i in range(q.size() - 1, -1, -1):
		if DRUM_PURGE.has(q[i]): q.remove_at(i)

static func _quiet() -> bool:
	return not Game.input_locked and not Teach.hard_fight()

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null: return
	if _look_t >= 0.0: _lookout_tick(dt)
	if _scale_spin > 0.0: _scale_tick(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1
	var p := pl.global_position
	var p2 := Vector2(p.x, p.z)
	if not _lookout_done and gallery.has_point(p2) and absf(p.y - gallery_y) < 0.7 and _quiet():
		_lookout_done = true
		_start_lookout(pl)
	if not _shelf_done and shelf.has_point(p2) and p.y > shelf_y - 0.4 and p.y < shelf_y + 1.5 and _quiet():
		_shelf_done = true
		_data()[KEY_SHELF] = true
		Junk.say("dodger", "A stowaway's snack shelf! They won't miss a crate. Or two.", "pz_shelf_1")
	if _needle:
		var on := Vector2(p.x - scale_at.x, p.z - scale_at.z).length() < 0.75 and p.y < scale_at.y + 0.6 and p.y > scale_at.y - 0.2
		if on and not _scale_on: _weigh(pl)
		_scale_on = on

# ---------------------------------------------------------------- citizens join in
## people close by stop what they are doing to hop, wave or shout (the panic crowd's own reactions)
static func cheer(at: Vector3, r: float, clips := ["hop", "wave", "hop", "shout"]) -> void:
	var L = Game.level
	var crowd: Node = L.get_node_or_null("Panic/Crowd") if L else null
	if crowd == null or not crowd.has_method("_react"): return
	var n := 0
	for p in crowd.people:
		if n >= 6: break
		if not p.active or not (p.state in ["walk", "react"]) or (p.pos as Vector3).distance_to(at) > r: continue
		crowd._react(p, clips[n % clips.size()], randf_range(1.8, 3.0)); n += 1

# ---------------------------------------------------------------- the clock-gallery lookout
func _make_tin() -> void:
	var cm := CylinderMesh.new(); cm.top_radius = 0.16; cm.bottom_radius = 0.16; cm.height = 0.26; cm.radial_segments = 12; cm.rings = 1
	_tin = MeshInstance3D.new(); _tin.mesh = cm; _tin.material_override = Mats.brass()
	add_child(_tin); _tin.global_position = tin_at + Vector3(0, 0.13, 0)

func _start_lookout(pl: Node3D) -> void:
	_data()[KEY_LOOKOUT] = true
	_look_t = 0.0
	var cam = Game.cam
	if cam and "yaw" in cam:
		var to := DOCKS - (cam as Node3D).global_position
		_turn = clampf(angle_difference(float(cam.yaw), atan2(to.x, to.z)) * 0.5, -0.45, 0.45)
	Snd.at("gull_call" if Snd.has_sound("gull_call") else "checkpoint", pl.global_position + Vector3(4, 3, 0), -6, 0.1, 0.0)
	if _tin and is_instance_valid(_tin):
		var c := _tin.global_position
		FX.sparks(c, Color(1, 0.8, 0.3), 12, 4.0); Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat: Game.combat.drop_nuts(c, 10)
		_tin.queue_free(); _tin = null

## the view opens wide over 0.9 s, holds while Dodger talks, then settles back (real seconds)
func _lookout_tick(dt: float) -> void:
	var was := _look_t
	_look_t += dt
	var t := _look_t
	if was < 0.5 and t >= 0.5:
		Junk.say("dodger", "Ooh, you can see the whole harbor! Docks east, Terrace west, and the mast. Big pointy thing.", "pz_lookout_1")
	if was < 0.7 and t >= 0.7: Game.hud.toast_small("LOOKOUT FOUND", Color(1.0, 0.85, 0.45))
	if was < 6.5 and t >= 6.5: Junk.say("vesk", "Great view. Long way down.", "pz_lookout_2")
	var cam = Game.cam
	if cam and "extra_fov" in cam:
		var k := 0.0
		if t < 0.9: k = sin(t / 0.9 * PI * 0.5)
		elif t < 5.0: k = 1.0
		elif t < 7.0: k = 0.5 + 0.5 * cos((t - 5.0) / 2.0 * PI)
		cam.extra_fov = 12.0 * k; cam.extra_boom = 2.0 * k; cam.extra_pitch = 0.16 * k
		cam.extra_yaw = _turn * k
	if t > 7.0 or Game.input_locked:
		_look_t = -1.0
		if cam and "extra_fov" in cam:
			cam.extra_fov = 0.0; cam.extra_boom = 0.0; cam.extra_pitch = 0.0; cam.extra_yaw = 0.0

# ---------------------------------------------------------------- the sky-fish weigh-in scale
func _make_scale() -> void:
	var root := Node3D.new(); add_child(root)
	root.global_position = scale_at; root.rotation.y = scale_yaw
	var steel := Mats.std(Color(0.55, 0.6, 0.64), 0.7, 0.35)
	var red := Mats.paint(Color(0.82, 0.22, 0.18))
	var face := Mats.std(Color(0.96, 0.94, 0.86), 0.0, 0.6)
	var dark := Mats.std(Color(0.12, 0.13, 0.15), 0.4, 0.5)
	var plate := _box(root, Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.2), steel)
	plate.name = "Plate"
	_scale_post = Node3D.new(); _scale_post.position = Vector3(0, 0.0, -0.62); root.add_child(_scale_post)
	_box(_scale_post, Vector3(0, 0.75, 0), Vector3(0.14, 1.5, 0.14), red)
	# the dial: a cream face in a red rim, facing the plate (+z), with a black needle on a pivot
	var rim := MeshInstance3D.new(); var rm := CylinderMesh.new(); rm.top_radius = 0.36; rm.bottom_radius = 0.36; rm.height = 0.08; rm.radial_segments = 20; rm.rings = 1
	rim.mesh = rm; rim.material_override = red; rim.position = Vector3(0, 1.72, 0.02); rim.rotation.x = PI / 2; _scale_post.add_child(rim)
	var fc := MeshInstance3D.new(); var fm := CylinderMesh.new(); fm.top_radius = 0.31; fm.bottom_radius = 0.31; fm.height = 0.02; fm.radial_segments = 20; fm.rings = 1
	fc.mesh = fm; fc.material_override = face; fc.position = Vector3(0, 1.72, 0.065); fc.rotation.x = PI / 2; _scale_post.add_child(fc)
	# tick marks round the face, and one red "WHALE" wedge just past the top
	for i in 8:
		var a := TAU * i / 8.0
		var tk := _box(_scale_post, Vector3(sin(a) * 0.25, 1.72 + cos(a) * 0.25, 0.08), Vector3(0.025, 0.07, 0.01), dark)
		tk.rotation.z = -a
	var wedge := _box(_scale_post, Vector3(sin(0.5) * 0.22, 1.72 + cos(0.5) * 0.22, 0.082), Vector3(0.1, 0.07, 0.01), red)
	wedge.rotation.z = -0.5
	_needle = Node3D.new(); _needle.position = Vector3(0, 1.72, 0.095); _scale_post.add_child(_needle)
	_box(_needle, Vector3(0, 0.12, 0), Vector3(0.03, 0.24, 0.012), dark)
	_box(_needle, Vector3(0, 0, 0), Vector3(0.06, 0.06, 0.02), red)
	_needle.rotation.z = 2.6     # resting at "nothing"
	# a hook on top with a plank sign shape (no text: the dial tells the joke)
	_box(_scale_post, Vector3(0, 2.12, 0.0), Vector3(0.5, 0.18, 0.05), Mats.wood(Color(0.8, 0.62, 0.42)))
	# the plate is a little step up (a collider, so Vesk stands on it rather than in it)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.2, 0.14, 1.2)
	cs.shape = sh; sb.position = Vector3(0, 0.07, 0); sb.add_child(cs); root.add_child(sb)
	var sb2 := StaticBody3D.new(); var cs2 := CollisionShape3D.new(); var sh2 := BoxShape3D.new(); sh2.size = Vector3(0.18, 1.9, 0.18)
	cs2.shape = sh2; sb2.position = Vector3(0, 0.95, -0.62); sb2.add_child(cs2); root.add_child(sb2)

func _box(parent: Node3D, p: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s
	mi.mesh = bm; mi.material_override = m; mi.position = p; parent.add_child(mi)
	return mi

func _weigh(pl: Node3D) -> void:
	_scale_spin = 2.4
	Snd.at("mk_awning_boing_%d" % (randi() % 3 + 1) if Snd.has_sound("mk_awning_boing_1") else "land", scale_at + Vector3(0, 0.3, 0), -4, 0.08, 0.0)
	# the joke and the tip wait for a quiet moment (a step on it mid-fight only spins the needle)
	if _data().get(KEY_SCALE, false) or not _quiet(): return
	_data()[KEY_SCALE] = true
	Junk.say("dodger", "Says here you weigh... one whale. Approximately.", "pz_scale_1")
	Junk.say("vesk", "It's the toolbelt.", "pz_scale_2")
	if Game.combat: Game.combat.drop_nuts(scale_at + Vector3(2.0, 1.2, 1.2), 6)
	cheer(scale_at, 12.0, ["shout", "wave", "look"])

## the needle whips round past the red wedge, rattles, and settles back (only while it moves)
func _scale_tick(dt: float) -> void:
	_scale_spin = maxf(0.0, _scale_spin - dt)
	var u := 1.0 - _scale_spin / 2.4                       # 0 -> 1 over the spin
	var a: float
	if u < 0.45: a = lerpf(2.6, -TAU * 1.5 - 0.5, sin(u / 0.45 * PI * 0.5))   # one and a half turns to "whale"
	elif u < 0.8: a = -TAU * 1.5 - 0.5 + sin((u - 0.45) * 60.0) * 0.12 * (0.8 - u) / 0.35
	else: a = lerpf(-TAU * 1.5 - 0.5, -TAU * 2.0 + 2.6, smoothstep(0.8, 1.0, u))
	_needle.rotation.z = -a
	_scale_post.rotation.z = sin(u * 40.0) * 0.03 * (1.0 - u)
	if u >= 0.45 and u - dt / 2.4 < 0.45: Snd.at("os_bell" if Snd.has_sound("os_bell") else "checkpoint", scale_at + Vector3(0, 1.7, 0), -8, 0.02, 0.0)
	if _scale_spin <= 0.0: _needle.rotation.z = 2.6; _scale_post.rotation.z = 0.0

# ---------------------------------------------------------------- the Tootle Cart
## A busker's barrel-organ cart, left in the panic. Each wrench hit (or shot) cranks out a note; the third plays
## its tune and the tip hat pays out. Once spent it still toots a note per hit, but pays nothing.
class Busker extends StaticBody3D:
	const X513 := preload("res://scripts/level/life513/life513.gd")
	var dead := false
	var hits := 0
	var spent := false
	var body: Node3D
	var crank: Node3D
	var hat: Node3D
	var wob := 0.0
	var spin := 0.0
	var player: AudioStreamPlayer3D
	const KEY := "plaza:busker"
	const NOTES := [1.0, 1.26, 1.5]

	func _ready() -> void:
		collision_layer = 1 | 4; collision_mask = 0
		spent = Game.data and (Game.data.get("collected", {}) as Dictionary).get(KEY, false)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.3, 1.5, 0.9)
		cs.shape = sh; cs.position.y = 0.75; add_child(cs)
		body = Node3D.new(); add_child(body)
		var teal := Mats.paint(Color(0.18, 0.55, 0.55))
		var cream := Mats.paint(Color(0.95, 0.88, 0.7))
		var brass := Mats.brass()
		var dark := Mats.std(Color(0.16, 0.14, 0.13), 0.3, 0.6)
		_box(Vector3(0, 0.85, 0), Vector3(1.1, 0.8, 0.7), teal)                     # the organ case
		_box(Vector3(0, 1.27, 0), Vector3(1.18, 0.06, 0.78), brass)                 # lid trim
		_box(Vector3(0, 0.85, 0.36), Vector3(0.8, 0.5, 0.02), cream)                # front panel
		for i in 5:                                                                 # pipes on the front
			var h := 0.22 + 0.06 * absf(2 - i)
			if X513.on():      # life513: round pipes with a mouth
				var pm := MeshInstance3D.new(); X513.dress(pm, X513.organ_pipe(0.036, h)); pm.position = Vector3(-0.24 + i * 0.12, 0.8, 0.39); body.add_child(pm)
			else: _box(Vector3(-0.24 + i * 0.12, 0.8 + h / 2.0, 0.38), Vector3(0.07, h, 0.04), brass)
		_box(Vector3(0, 0.42, 0), Vector3(1.2, 0.08, 0.8), dark)                    # chassis
		_box(Vector3(-0.75, 0.75, 0), Vector3(0.06, 0.06, 0.6), dark)                # push handle
		for s in [-1.0, 1.0]:                                                       # two cart wheels
			var w := MeshInstance3D.new(); var wm := CylinderMesh.new(); wm.top_radius = 0.34; wm.bottom_radius = 0.34; wm.height = 0.06; wm.radial_segments = 14; wm.rings = 1
			w.mesh = wm; w.material_override = dark; w.position = Vector3(0.25, 0.34, s * 0.44); w.rotation.x = PI / 2; body.add_child(w)
			if X513.on(): X513.dress(w, X513.wheel(0.34, 0.07))      # life513: tyre, rim, spokes and hub in place of a black disc
		const SmallCrank := preload("res://scripts/level/crank_small/small_crank.gd")
		if SmallCrank.enabled():    # crank_small: crank179-style hub/gear/handle on the case side; spins about the side's normal
			crank = SmallCrank.build(body, Vector3(0.55, 0.95, 0.0), Vector3(0, PI / 2, 0), 0.7, 0.4)
		else:
			crank = Node3D.new(); crank.position = Vector3(0.58, 0.95, 0.0); body.add_child(crank)
			var arm := MeshInstance3D.new(); var am := BoxMesh.new(); am.size = Vector3(0.04, 0.3, 0.04)
			arm.mesh = am; arm.material_override = brass; arm.position = Vector3(0.02, 0.13, 0); crank.add_child(arm)
			var knob := MeshInstance3D.new(); var km := SphereMesh.new(); km.radius = 0.05; km.height = 0.1; km.radial_segments = 8; km.rings = 4
			knob.mesh = km; knob.material_override = Mats.paint(Color(0.8, 0.2, 0.16)); knob.position = Vector3(0.07, 0.27, 0); crank.add_child(knob)
		# the tip hat on the lid (gone once it has paid out)
		hat = Node3D.new(); hat.position = Vector3(-0.2, 1.3, 0.05); body.add_child(hat)
		var brim := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 0.2; bm.bottom_radius = 0.2; bm.height = 0.03; bm.radial_segments = 14; bm.rings = 1
		brim.mesh = bm; brim.material_override = dark; hat.add_child(brim)
		var crown := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.13; cm.bottom_radius = 0.13; cm.height = 0.2; cm.radial_segments = 14; cm.rings = 1
		crown.mesh = cm; crown.material_override = dark; crown.position.y = 0.1; hat.add_child(crown)
		hat.rotation.z = PI   # upside down: a tip hat
		hat.visible = not spent
		F1011.add(self)
		player = AudioStreamPlayer3D.new(); player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		player.unit_size = 6.0; player.max_distance = 40.0; player.position = Vector3(0, 1.0, 0); add_child(player)
		add_to_group("targets"); add_to_group("crate")      # crate: never a lock-on target in a fight
		set_process(false)

	func _box(p: Vector3, s: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s
		mi.mesh = bm; mi.material_override = m; mi.position = p; body.add_child(mi)

	func center() -> Vector3:
		return global_position + Vector3(0, 0.85, 0)

	## f1011: Continue has read the save
	func reload_from_save() -> void:
		if F1011.taken(KEY): spent = true; hat.visible = false

	func _toot(n: String, pitch: float, db: float) -> void:
		var p := "res://audio/sfx/%s.ogg" % n
		if not ResourceLoader.exists(p): return
		player.stream = load(p); player.pitch_scale = pitch; player.volume_db = db; player.play()

	func damage(_amount: float, point: Vector3, dir: Vector3) -> bool:
		wob = 1.0; spin = 1.0; set_process(true)
		FX.hit_sparks(point, dir, Color(1, 0.85, 0.55), 4)
		Snd.at("melee_hit", point, -12, 0.15, 0.05)
		if spent:
			_toot("gizmart_chime", NOTES.pick_random(), -8.0)
			return false
		hits += 1
		if hits < 3:
			_toot("gizmart_chime", NOTES[hits - 1], -6.0)
			return false
		spent = true
		(Game.data.collected as Dictionary)[KEY] = true
		_toot("mk_lantern_jingle", 0.92, -2.0)
		var c := center() + Vector3(0, 0.6, 0)
		FX.ring(c, Color(1.0, 0.8, 0.3), 1.0); FX.sparks(c, Color(1, 0.8, 0.3), 14, 4.0)
		Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat: Game.combat.drop_nuts(hat.global_position + Vector3(0, 0.2, 0), 12)
		hat.visible = false
		load("res://scripts/level/plaza/plaza_polish.gd").cheer(global_position, 14.0)
		if not Teach.hard_fight():
			if randf() < 0.5: Junk.say("dodger", "Encore! Encore! Oh, it's paying us. Even better.", "pz_busker_1")
			else: Junk.say("vesk", "Still got the touch.", "pz_busker_2")
		return false

	func _process(dt: float) -> void:
		wob = maxf(0.0, wob - dt * 2.5)
		spin = maxf(0.0, spin - dt * 1.2)
		body.rotation = Vector3(sin(wob * 20.0) * 0.05 * wob, 0, cos(wob * 15.0) * 0.04 * wob)
		if crank.get_parent().name == "SmallCrank": crank.rotate_z(-dt * 14.0 * spin)
		else: crank.rotate_x(-dt * 14.0 * spin)
		if wob <= 0.0 and spin <= 0.0: set_process(false)

