extends RefCounted
## Optional secrets that give the traversal moves a place to shine (final world coordinates, built after the
## routes; `--no-secrets` leaves them all out). Each one has chalk marks on site and a one-time Dodger line
## when Vesk first gets near, and a cache of nuts plus a Lucky Washer at the top/end.
##   Signal Flue      (Freight Approach, east of the north deck)  a two-wall chimney: wall-kick up to the roof
##   Fallen Tram Sign (Scrapline viaduct, west lane)              a billboard down at knee height: slide under
##   Twin Lines       (off the plaza's south edge)                ride one line, hop to its twin before it is cut
##   Pop Line         (off the plaza's south-west corner)         a short line that ends in the air: pop at the end

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const S558 := preload("res://scripts/level/secr558/secr558.gd")
const M := preload("res://scripts/mats.gd")
const S := preload("res://scripts/level/layout/spread.gd")

const W516 := preload("res://scripts/level/wall516/wall516.gd")   # wall516: real brick on the Signal Flue (PC)

const CHALK := Color(0.96, 0.95, 0.88, 0.75)

static func on() -> bool:
	return S.on() and not OS.get_cmdline_user_args().has("--no-secrets")

static func build(L) -> void:
	if not on(): return
	var live := Live.new(); live.name = "Secrets"; L.add_child(live)
	var brick := M.std(Color(0.62, 0.42, 0.36), 0.0, 0.85)
	var dark: Material = L.mat_dark
	var deck := M.deck(Color(0.84, 0.84, 0.86))
	var paint := M.paint(Color(0.93, 0.7, 0.18))
	if W516.on(): brick = W516.brick(Color(0.62, 0.42, 0.36), 0.85)
	_flue(L, live, brick, dark, deck)
	if W516.on(): W516.flue(L, Color(0.62, 0.42, 0.36))
	_tram_sign(L, live, dark, paint)
	_twin_lines(L, live, dark, deck)
	_pop_line(L, live, dark, deck)

# ------------------------------------------------------------ Signal Flue: wall-kick chimney
static func _flue(L, live, brick: Material, dark: Material, deck: Material) -> void:
	# a pad off the north deck's east railing (hop the railing), a 9 m wall and a 6.2 m signal tower 2.1 m apart
	L.box(Vector3(2.125, -0.3, -25.75), Vector3(7.75, 0.6, 10.5), deck)
	L.cyl(Vector3(2.1, -2.0, -25.75), 3.2, 0.2, 2.8, dark, 8)
	var wall: MeshInstance3D = L.box(Vector3(3, 4.5, -21.55), Vector3(5, 9, 0.5), brick)                     # tall wall (south)
	var tower: MeshInstance3D = L.box(Vector3(3, 3.1, -26.2), Vector3(5, 6.2, 5), brick)                      # the tower (north)
	S558.flue(wall, tower, L.box(Vector3(3, 6.25, -26.2), Vector3(5.2, 0.1, 5.2), dark, false))           # its cap
	L.box(Vector3(3, 9.05, -21.55), Vector3(5.2, 0.1, 0.7), L.glow_warm, false)
	for x in [1.0, 5.0]:   # a signal lamp each side of the wall top
		S558.lamp(L.cyl(Vector3(x, 9.4, -21.55), 0.18, 0.18, 0.6, M.glow(Color(1, 0.35, 0.2), 2.5), 8))
	# chalk: zig-zag arrows climbing both inner faces, scuffs at the foot
	for i in 4:
		var y := 1.4 + i * 1.3
		_chalk(L, "/" if i % 2 == 0 else "\\", Vector3(2.4 + (i % 2) * 1.2, y, -23.68), 0.0, 1.2)
		_chalk(L, "\\" if i % 2 == 0 else "/", Vector3(3.0 + (i % 2) * 1.2, y + 0.65, -21.82), PI, 1.2)
	_chalk(L, "KICK!", Vector3(3, 2.4, -23.68), 0.0, 0.9)
	_chalk(L, "KICK!", Vector3(3, 3.1, -21.82), PI, 0.9)
	L.label("^ ^ ^", Vector3(3, 0.0, -22.75), 1.2, Color(1, 1, 0.92), PI / 2)
	L.hint_sign("SIGNAL FLUE - out of jumps against a wall? Jump again to kick off it", Vector3(-0.8, 0, -29.6), PI / 2)
	_cache(L, live, "flue", Vector3(3.0, 6.2, -26.5), PI / 2)          # where a climb lands
	L.pickup_spots.append({ kind = "washer", id = "sec_flue", pos = Vector3(3.0, 7.0, -24.9) })
	live.lines.append({ pos = Vector3(2, 0, -25), r = 7.0, key = "flue", text = "Two walls that close together? Bounce between them. Kick, kick, kick." })

# ------------------------------------------------------------ Fallen Tram Sign: slide under
static func _tram_sign(L, live, dark: Material, paint: Material) -> void:
	# the Scrapline viaduct's west lane: a tram billboard came down across it, its underside 1.2 m off the deck
	var z0 := 59.5; var z1 := 63.1
	var board: MeshInstance3D = L.box(Vector3(-2.15, 1.33, (z0 + z1) / 2), Vector3(3.7, 0.26, z1 - z0), paint)
	var legs := []
	L.box(Vector3(-2.15, 1.47, (z0 + z1) / 2), Vector3(3.5, 0.04, z1 - z0 - 0.3), L.glow_warm, false)
	for z in [z0 + 0.3, z1 - 0.3]:   # its crumpled legs at the lane's inner edge
		legs.append(L.box(Vector3(-0.42, 0.6, z), Vector3(0.2, 1.2, 0.2), dark))
	S558.billboard(board, legs)
	var lab := Label3D.new(); lab.text = "SCRAPLINE  ->  JUNKYARD"; lab.font_size = 64; lab.pixel_size = 0.006
	lab.modulate = Color(0.15, 0.12, 0.1); lab.outline_size = 0; lab.rotation = Vector3(-PI / 2, -PI / 2, 0)
	lab.position = Vector3(-2.15, 1.5, (z0 + z1) / 2); L.add_child(lab)
	# chalk on the deck: scuffs and an arrow on both sides
	L.label("-  SLIDE  -", Vector3(-2.1, 0.0, z0 - 4.5), 0.9, Color(1, 1, 0.92), -PI / 2)
	L.label("= = =", Vector3(-2.1, 0.0, z0 - 0.8), 1.0, Color(0.9, 0.9, 0.85), 0.0)
	_cache(L, live, "sign", Vector3(-3.3, 0.0, (z0 + z1) / 2), PI / 2, 0.55)
	L.pickup_spots.append({ kind = "washer", id = "sec_sign", pos = Vector3(-2.0, 0.55, (z0 + z1) / 2) })
	live.lines.append({ pos = Vector3(-2, 0, z0 - 3.5), r = 6.0, key = "sign", text = "Something shiny under that sign. Dash, then keep holding it - slide!" })

# ------------------------------------------------------------ Twin Lines: rail hop to a bonus roost
static func _twin_lines(L, live, dark: Material, deck: Material) -> void:
	# the near line leaves the plaza's south edge and is cut above the viaduct (drop off safely); its twin
	# starts in the air beside it and runs on to a floating roost - hop across while the two run side by side
	L.rail([Vector3(7, 0.4, 41.5), Vector3(7, 1.4, 47), Vector3(7, 2.0, 51.5), Vector3(5.2, 2.3, 55), Vector3(2.6, 2.3, 57.0)])
	L.rail([Vector3(12.8, 1.6, 46.5), Vector3(12.8, 2.2, 52), Vector3(12.8, 3.0, 62), Vector3(12.8, 3.9, 72), Vector3(12.8, 4.1, 76.5)])
	# the cut end: a snapped stub and a hazard tag
	L.box(Vector3(2.4, 2.3, 57.1), Vector3(0.35, 0.35, 0.35), M.hazard(), false)
	L.label("HOP >>", Vector3(9.2, 0.0, 44.0), 1.0, Color(1, 1, 0.92), 0.0)
	L.hint_sign("TWIN LINES - jump and steer to hop across. The near line is cut!", Vector3(9.5, 0, 43.2), 0.0)
	# the roost
	var top: MeshInstance3D = L.box(Vector3(13.3, 3.75, 80), Vector3(6, 0.5, 7.5), deck)
	L.cyl(Vector3(13.3, 1.6, 80), 2.6, 0.15, 3.8, dark, 8)
	var rim: MeshInstance3D = L.box(Vector3(13.3, 4.02, 80), Vector3(6.05, 0.05, 7.55), L.glow_warm, false)
	preload("res://scripts/level/roost559/roost559.gd").dress(top, rim)      # the glow is an edge, not the floor (PC)
	S558.parapet(L.box(Vector3(13.3, 4.5, 83.65), Vector3(6, 1.0, 0.2), dark), Vector3(6, 1.0, 0.2))             # a low parapet at the far end
	_cache(L, live, "twin", Vector3(12.8, 4.0, 82.9), 0.0)          # against the far parapet, in line with the rail
	L.pickup_spots.append({ kind = "washer", id = "sec_twin", pos = Vector3(12.8, 4.8, 81.0) })
	live.lines.append({ pos = Vector3(8, 0, 42), r = 6.0, key = "twin", text = "That near line's snapped. Hop to the other one before you run out of rail!" })

# ------------------------------------------------------------ Pop Line: rail-end launch to a ledge
static func _pop_line(L, live, dark: Material, deck: Material) -> void:
	# a short line off the Lantern Bridge's south rail that ends in mid-air, aimed at a higher ledge
	var end := Vector3(-37, 2.5, 47.5)
	L.rail([Vector3(-30, 0.4, 35.0), Vector3(-30.6, 1.5, 38.5), Vector3(-32.5, 2.1, 42), Vector3(-35, 2.4, 45), end])
	L.box(end + Vector3(-0.1, 0, 0.12), Vector3(0.3, 0.3, 0.3), M.glow(Color(1, 0.7, 0.23), 3.0), false)
	_chalk(L, "POP!", end + Vector3(0.6, 1.6, -0.5), 2.47, 1.1)
	var c := Vector3(-41.65, 4.55, 53.35)
	var top: MeshInstance3D = L.box(c, Vector3(6, 0.5, 6), deck)
	L.cyl(c + Vector3(0, -2.15, 0), 2.5, 0.15, 3.8, dark, 8)
	var rim: MeshInstance3D = L.box(c + Vector3(0, 0.27, 0), Vector3(6.05, 0.05, 6.05), L.glow_warm, false)
	preload("res://scripts/level/roost559/roost559.gd").dress(top, rim)      # the glow is an edge, not the floor (PC)
	S558.parapet(L.box(c + Vector3(0, 0.75, 2.9), Vector3(6, 1.0, 0.2), dark), Vector3(6, 1.0, 0.2))          # a low parapet on the far sides
	S558.parapet(L.box(c + Vector3(-2.9, 0.75, 0), Vector3(0.2, 1.0, 5.6), dark), Vector3(0.2, 1.0, 5.6))
	L.hint_sign("POP LINE - jump right at the end of the rail", Vector3(-27.5, 0, 35.9), 0.0)
	_cache(L, live, "pop", Vector3(-41.6, 4.8, 55.6), PI * 0.75)          # where the launch carries him
	L.pickup_spots.append({ kind = "washer", id = "sec_pop", pos = Vector3(-40.7, 5.6, 54.4) })
	live.lines.append({ pos = Vector3(-30, 0, 34), r = 5.0, key = "pop", text = "That line just stops. Jump right at the end and it'll fling you!" })

# ------------------------------------------------------------ traversal cases (final coordinates)
static func traversal_cases(_moves: Dictionary) -> Dictionary:
	if not on(): return {}
	# wall-kick up the flue: jump, double jump into the tower's face, then keep tapping jump
	var kick := [[0.0, "move_forward", true], [0.15, "jump", true], [0.35, "jump", false], [0.45, "jump", true], [0.5, "jump", false]]
	var t := 0.6
	while t < 2.2:
		kick.append([t, "jump", true]); kick.append([t + 0.05, "jump", false]); t += 0.1
	kick.insert(5, [0.6, "move_forward", false])
	return {
		secret_flue_kick = [Vector3(3, 0.1, -22.75), PI, kick, 6.2, Rect2(0.5, -28.7, 5, 5), true, 4.0, ["cache:sec_flue", "washer:sec_flue"]],
		# run, dash and hold it: slide under the fallen sign (standing, he can't get past it)
		secret_sign_slide = [Vector3(-2.1, 0.1, 52), 0.0, [[0.0, "move_forward", true], [0.2, "dash", true], [0.8, "dash", false], [0.8, "move_forward", false]], 0.0, Rect2(-4, 63.4, 4, 3.6), true, 3.0, ["cache:sec_sign", "washer:sec_sign"]],
		# ride the near line, hop across to its twin, ride it to the roost
		secret_twin_hop = [Vector3(7, 0.1, 38.5), 0.0, [[0.0, "move_forward", true], [1.0, "jump", true], [1.0, "move_left", true], [1.05, "jump", false], [1.4, "move_left", false], [4.6, "move_forward", false]], 4.0, Rect2(10.3, 76.25, 6, 7.5), true, 6.0, ["cache:sec_twin", "washer:sec_twin"]],
		# ride the pop line and jump right at its end: the pop carries him up onto the ledge
		secret_pop_line = [Vector3(-30, 0.1, 31.5), 0.0, [[0.0, "move_forward", true], [1.75, "jump", true], [1.85, "jump", false], [3.4, "move_forward", false]], 4.8, Rect2(-44.65, 50.35, 6, 6), true, 4.5, ["cache:sec_pop", "washer:sec_pop"]],
	}

# ------------------------------------------------------------ bits
static func _chalk(L, text: String, pos: Vector3, yaw: float, size: float) -> void:
	var l := Label3D.new(); l.text = text; l.font_size = 96; l.pixel_size = size / 96.0
	l.modulate = CHALK; l.outline_size = 0; l.shaded = false; l.double_sided = false
	l.rotation.y = yaw; l.position = pos
	L.add_child(l)

## a small locked tool crate; Vesk walking up to it bursts it open for a spray of nuts (once per save)
static func _cache(L, live, id: String, pos: Vector3, yaw: float, h := 0.7) -> void:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; L.add_child(n)
	var body: MeshInstance3D = L.box(Vector3(0, h / 2, 0), Vector3(1.0, h, 0.7), M.paint(Color(0.2, 0.5, 0.75)), false, n)
	var lid: MeshInstance3D = L.box(Vector3(0, h + 0.05, 0), Vector3(1.05, 0.1, 0.75), M.paint(Color(0.93, 0.7, 0.18)), false, n)
	S558.crate(body, lid, L.box(Vector3(0, h * 0.6, 0.36), Vector3(0.6, 0.08, 0.02), M.glow(Color(1, 0.8, 0.3), 2.5), false, n), h)
	live.caches.append({ id = id, node = n, lid = lid, pos = pos + Vector3(0, 0.4, 0), open = false })

## watches Vesk's distance to the secrets a few times a second: first-time Dodger lines and the caches
class Live extends Node:
	var lines: Array = []
	var caches: Array = []
	var _t := 0.0

	func _ready() -> void:
		for c in caches:
			if Game.is_collected("cache", "sec_" + c.id): _open(c, false)
		F1011.add(self)

	## f1011: Continue has read the save
	func reload_from_save() -> void:
		for c in caches:
			if not c.open and Game.is_collected("cache", "sec_" + c.id): _open(c, false)

	func _physics_process(dt: float) -> void:
		var p = Game.player
		if p == null: return
		var pos: Vector3 = p.global_position
		# caches every frame (a slide passes one in a few frames); the Dodger lines a few times a second
		for c in caches:
			if c.open: continue
			if pos.distance_to(c.pos) < 1.6:
				_open(c, true)
		_t -= dt
		if _t > 0.0: return
		_t = 0.2
		for l in lines:
			if l.get("done", false): continue
			if Vector2(pos.x - l.pos.x, pos.z - l.pos.z).length() < l.r and absf(pos.y - l.pos.y) < 4.0:
				l.done = true
				if F1011.empty(str(l.key)): continue
				var k := "hint:secret_" + str(l.key)
				if Game.data.collected.get(k, false) or OS.get_cmdline_user_args().has("--no-move-hints"): continue
				if Game.hud and Game.hud.has_method("_subtitle"):
					var txt: String = l.text
					var vid := "ws_%s_1" % str(l.key)   # voiced (art/voice_callouts13.py), else a subtitle as before
					var show := func():
						if Snd.has_voice(vid):
							var len_ := Snd.voice(vid)
							if len_ > 0.0: return len_ + 0.4
						Game.hud._subtitle("", "dodger", txt)
						return 1.2 + txt.length() * 0.06
					preload("res://scripts/systems/teach.gd").request("secret_" + str(l.key), show, { prio = 2, ttl = 4.0 })

	func _open(c: Dictionary, burst: bool) -> void:
		c.open = true
		var lid: Node3D = c.lid
		if burst:
			Game.collect("cache", "sec_" + c.id)
			var tw := lid.create_tween()
			var tw_ := tw.tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
			if not OS.get_cmdline_user_args().has("--no-hinge352"): tw_.set_ease(Tween.EASE_OUT)   # hinge352: overshoot at the top only, not first into the box
			if Game.combat: Game.combat.drop_nuts(c.pos + Vector3(0, 0.5, 0), 14)
			FX.sparks(c.pos + Vector3(0, 0.4, 0), Color(1, 0.85, 0.4), 14, 5.0)
			Snd.play("coin_burst", -4, 0.04, 0.05)
			if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small("SECRET CACHE", Color(1, 0.85, 0.4))
		else:
			lid.rotation.x = -1.9
