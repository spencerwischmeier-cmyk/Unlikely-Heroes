extends Node3D
## Runtime life of the Signal Mast (built by mast_build.gd): blinking beacons, wind gusts that shove Vesk
## about on the exposed catwalks, windsocks and flags that whip with the wind, sprocket pickups on the risky
## perches, sparking cables, the control-room screens, and the relay dish powering up when it is aligned.

var level: Node3D
var t := 0.0
var traversing := false
var helix_testing := false
var gust_testing := false

# ---- beacons: { mat: StandardMaterial3D, light: OmniLight3D or null, phase: float, base: float }
var beacons: Array = []
# ---- wind: { rect: Rect2, y0: float, y1: float, dir: Vector3, power: float, period: float, offset: float,
#              shelters: Array[Rect2], parts: CPUParticles3D, snd: Vector3, amount: float, was: float }
var gusts: Array = []
var socks: Array = []          # { pivot: Node3D, sock: Node3D, dir: Vector3, gust: int (index or -1) }
var flag_mats: Array = []      # ShaderMaterial (uniform "gust")
var flag_gust := 0.0
var gust_said := false
# ---- sprockets: { node: Node3D, id: String, pos: Vector3 }
var sprockets: Array = []
# ---- sparks along the lattice
var spark_spots: Array = []    # Vector3
var spark_t := 2.0
# ---- control room screens: bars (MeshInstance3D) that bounce, labels that scroll
var bars: Array = []
var screen_labels: Array = []
var screen_t := 0.0
# ---- power rings on the lattice and the dish beam
var power_rings: Array = []    # StandardMaterial3D, bottom to top
var beam: Node3D
var beam_mats: Array = []      # ShaderMaterial (uniform "power")
var beam_rings: Array = []     # MeshInstance3D sliding up the beam
var powered := false
var power_t := -1.0
var last_target := Vector2.ZERO
var crank_count := 0
# ---- sound
var birds: Array = []         # { node, wings: [Node3D, Node3D], r, y, speed, phase, flap }
var ping_t := 0.0
var broadcast_t := 1.0
var players: Array = []        # AudioStreamPlayer3D pool for one-shots
var hum: AudioStreamPlayer3D
var streams := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--traverse"): traversing = true
	helix_testing = OS.get_cmdline_user_args().has("--mast-helix-test")
	gust_testing = OS.get_cmdline_user_args().has("--mast-gust-test")
	for i in 4:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 10.0; p.max_distance = 110.0; p.bus = "SFX"
		add_child(p); players.append(p)
	if level: last_target = level.dish_target
	F1011.add(self)
	# the broadcast hum: low and sour until the dish is aligned, then it swells (see _dish)
	if level and level.dish_pivot:
		hum = loop_at("mast_dish_hum", Vector3.ZERO, -13.0, 7.0, 70.0)
		if hum:
			remove_child(hum); level.dish_pivot.add_child(hum); hum.position = Vector3.ZERO; hum.pitch_scale = 0.72
	# debug: --mast-on starts with the dish aligned and powering up (for screenshots)
	if OS.get_cmdline_user_args().has("--mast-on") and level and level.has_method("on_zone_cleared"):
		level.on_zone_cleared("mast")
		level.dish_pivot.rotation = Vector3(level.dish_target.y, level.dish_target.x, 0)
		last_target = level.dish_target

func stream(n: String, loop := false) -> AudioStream:
	var key := n + ("_loop" if loop else "")
	if streams.has(key): return streams[key]
	var path := "res://audio/sfx/%s.mp3" % n
	if not ResourceLoader.exists(path): streams[key] = null; return null
	var s: AudioStream = load(path)
	if loop:
		s = s.duplicate()
		if s is AudioStreamMP3: (s as AudioStreamMP3).loop = true
	streams[key] = s
	return s

func play_at(n: String, pos: Vector3, db := 0.0, pitch_var := 0.06) -> void:
	var s := stream(n)
	if s == null: return
	for p: AudioStreamPlayer3D in players:
		if not p.playing:
			p.stream = s; p.volume_db = db; p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.global_position = to_global(pos); p.play(); return   # pos in this node's (the mast's original) space

## a looping positional sound (ambience); returns the player
func loop_at(n: String, pos: Vector3, db := -6.0, unit := 6.0, max_d := 45.0) -> AudioStreamPlayer3D:
	var s := stream(n, true)
	if s == null: return null
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.volume_db = db; p.unit_size = unit; p.max_distance = max_d
	p.bus = "SFX"; p.autoplay = true; p.position = pos
	add_child(p)
	return p

# ---------------------------------------------------------------- wind
func gust_amount(g: Dictionary) -> float:
	var ph := fmod(t + g.offset, g.period)
	var calm: float = g.period - 3.4
	if ph < calm: return 0.0
	ph -= calm
	if ph < 0.9: return ph / 0.9 * 0.3          # building: streaks and a whistle, barely a push
	if ph < 2.8: return 1.0
	return clampf(1.0 - (ph - 2.8) / 0.6, 0.0, 1.0)

func gust_named(n: String) -> Dictionary:
	for g in gusts:
		if g.name == n: return g
	return {}

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const P193 := preload("res://scripts/level/perf193/perf193.gd")
var _p193_gust := -1.0
static var W728 := not OS.get_cmdline_user_args().has("--no-w728")

const O775 := preload("res://scripts/level/o775/o775.gd")     # o775: idle work left out
const MID := Vector3(20, 14, -40)      # the pylon
var _st := 0                # physics ticks
var _sock_dt := 0.0
var _sock_wait := 0
var _third := 0

func _wind(dt: float) -> void:
	var p: CharacterBody3D = Game.player
	flag_gust = 0.0
	for g in gusts:
		var a := gust_amount(g)
		g.amount = a
		flag_gust = maxf(flag_gust, a)
		if g.parts: g.parts.emitting = a > 0.05
		if a > 0.05 and g.was <= 0.05: play_at("mast_wind_gust", g.snd, -2.0)
		g.was = a
		if traversing or p == null or a < 0.31: continue
		if W728 and not p.can_process(): continue     # w728: a cutscene holds Vesk (switched off, his body is out of the physics space): a push only logged an engine error every tick
		if p.get("riding") or p.get("swing_hook") != null: continue
		var pp := to_local(p.global_position)
		if pp.y < g.y0 or pp.y > g.y1 or not (g.rect as Rect2).has_point(Vector2(pp.x, pp.z)): continue
		var sheltered := false
		for s: Rect2 in g.shelters:
			if s.has_point(Vector2(pp.x, pp.z)): sheltered = true; break
		if sheltered: continue
		p.move_and_collide(g.dir * g.power * a * dt)
		if not gust_said and a > 0.9:
			gust_said = true; Game.say("sky_mast_gust_1"); Game.say("sky_mast_gust_2")
	if flag_gust != _p193_gust or not P193.ON:   # perf193: the flags' shader parameter only when it changes
		_p193_gust = flag_gust
		for m: ShaderMaterial in flag_mats: m.set_shader_parameter("gust", flag_gust)
	_sock_dt += dt
	if O775.ON:
		_sock_wait -= 1
		if _sock_wait > 0: return
		var away := O775.far(to_global(MID))
		_sock_wait = 1 if away < 50.0 else (4 if away < 130.0 else 8)
	dt = _sock_dt; _sock_dt = 0.0
	for s in socks:
		var a: float = 0.35
		var g := gust_named(s.gust)
		if not g.is_empty(): a = maxf(a, g.amount)
		else: a = maxf(a, flag_gust * 0.7)
		var piv: Node3D = s.pivot
		var want := atan2(s.dir.x, s.dir.z)
		piv.rotation.y = lerp_angle(piv.rotation.y, want + sin(t * 1.7 + s.phase) * 0.25 * (1.2 - a), 1.0 - exp(-3.0 * dt))
		var sock: Node3D = s.sock
		var droop := lerpf(1.1, 0.08, a) + sin(t * (5.0 + a * 9.0) + s.phase) * (0.05 + 0.1 * a)
		sock.rotation.x = lerpf(sock.rotation.x, droop, 1.0 - exp(-6.0 * dt))

# ---------------------------------------------------------------- sprockets
## f1011: Continue has read the save: those taken before are gone (mast_build.sprocket() made them on the title's blank data)
func reload_from_save() -> void:
	for i in range(sprockets.size() - 1, -1, -1):
		if not Game.is_collected("mast_sprocket", sprockets[i].id): continue
		(sprockets[i].node as Node3D).queue_free(); sprockets.remove_at(i)

func _sprockets(dt: float) -> void:
	if preload("res://scripts/level/perf495/perf495.gd").idle(self, sprockets, "node"): return     # perf495: none in reach or on screen
	var p: Node3D = Game.player
	for i in range(sprockets.size() - 1, -1, -1):
		var s: Dictionary = sprockets[i]
		var slow: bool = O775.ON and s.get("far", false)      # 45 m or more from Vesk: every fourth tick
		if slow and (_st + i) % 4 != 0: continue
		var n: Node3D = s.node
		n.rotation.y += dt * (10.4 if slow else 2.6)
		n.position.y = s.pos.y + sin(t * 2.4 + s.pos.x) * 0.12
		if p == null: continue
		var off := p.global_position.distance_to(n.global_position - Vector3(0, 0.6, 0))
		s.far = off > 45.0
		if off < 1.25:
			Game.collect("mast_sprocket", s.id)
			Game.add_nuts(10)
			Snd.play("nut_pickup", -6, 0.15, 0.04)
			FX.sparks(n.global_position, Color(1, 0.8, 0.35), 10, 4.0)
			n.queue_free(); sprockets.remove_at(i)

# ---------------------------------------------------------------- the dish
func _dish(dt: float) -> void:
	if level == null or level.dish_pivot == null: return
	var dp: Node3D = level.dish_pivot
	# each crank swings the dish a step: grind, sparks and a shudder
	if level.dish_target.distance_to(last_target) > 0.01:
		last_target = level.dish_target
		crank_count += 1
		play_at("mast_crank", to_local(dp.global_position), 2.0)
		var wdp: WeakRef = weakref(dp)     # fix165: weak (a lambda capturing a freed node errors when called)
		for k in 3:
			get_tree().create_timer(0.15 * k, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
				var d: Node3D = wdp.get_ref()
				if d == null: return     # story152: the scene was rebuilt (Quit to Title) under the timer
				FX.sparks(d.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(-2.0, -0.5), randf_range(-1.5, 1.5)), Color(1, 0.7, 0.3), 14, 5.0))
	var aligned: bool = level.dish_glow != null and level.dish_glow.emission.b > 0.8 and level.dish_glow.emission.r < 0.5
	if aligned and not powered:
		powered = true; power_t = 0.0
		play_at("mast_dish_powerup", to_local(dp.global_position), 4.0, 0.0)
		FX.shake(0.3)
	if powered:
		power_t += dt
		# the power climbs the lattice ring by ring, then the dish fires its beam into the sky
		for i in power_rings.size():
			var m: StandardMaterial3D = power_rings[i]
			var at := 0.1 if i >= 4 else 0.35 + i * 0.35
			var on := power_t > at
			m.emission = Color(0.3, 0.95, 1.0) if on else Color(1.0, 0.63, 0.19)
			var flash := clampf(1.0 - (power_t - at) * 2.0, 0.0, 1.0) if on else 0.0
			m.emission_energy_multiplier = 3.0 + 9.0 * flash + (1.0 + sin(t * 3.0 - i * 0.8) if on else 0.0)
		if power_t > 0.2 and power_t < 1.9 and fmod(power_t, 0.3) < dt and spark_spots.size() > 0:
			FX.sparks(spark_spots.pick_random(), Color(0.4, 0.95, 1.0), 16, 6.0)
		var fire := clampf((power_t - 1.9) / 0.5, 0.0, 1.0)
		if power_t >= 1.9 and power_t - dt < 1.9:
			FX.shake(0.8)
			var wdp2: WeakRef = weakref(dp)
			for k in 3:
				get_tree().create_timer(0.18 * k, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): var d: Node3D = wdp2.get_ref(); if d != null: FX.ring(d.global_position, Color(0.3, 0.95, 1.0), 2.5 + k * 1.5))
			FX.sparks(dp.global_position, Color(0.5, 1.0, 1.0), 30, 9.0)
			if hum:
				var tw := create_tween().set_parallel()
				tw.tween_property(hum, "pitch_scale", 1.0, 1.2); tw.tween_property(hum, "volume_db", -1.0, 0.8)
		if beam:
			beam.visible = fire > 0.0
			beam.scale = Vector3(lerpf(0.2, 1.0, fire), lerpf(0.2, 1.0, fire), fire)
			var pulse := 0.85 + 0.15 * sin(t * 5.0) + 0.6 * clampf(1.0 - (power_t - 1.9) * 1.5, 0.0, 1.0)
			for m: ShaderMaterial in beam_mats: m.set_shader_parameter("power", fire * pulse)
			for i in beam_rings.size():
				var r: MeshInstance3D = beam_rings[i]
				var u := fmod(t * 0.35 + i / float(beam_rings.size()), 1.0)
				r.position.z = 2.0 + u * 46.0
				var s := lerpf(0.9, 3.2, u)
				r.scale = Vector3(s, s, s) * fire
		if level.dish_light: level.dish_light.light_energy = 6.0 + 3.0 * sin(t * 5.0) * fire

# ---------------------------------------------------------------- sparks, beacons, screens
func _ambient(dt: float) -> void:
	_third = (_third + 1) % 3
	for i in range(_third if O775.ON else 0, beacons.size(), 3 if O775.ON else 1):      # (a third of them a frame)
		var b: Dictionary = beacons[i]
		var ph := fmod(t * b.rate + b.phase, 1.0)
		var on := ph < 0.18
		var e: float = b.base * (1.0 if on else 0.06) * (1.0 if not b.has("soft") else (0.5 + 0.5 * sin(t * 3.0 + b.phase * 6.0)))
		(b.mat as StandardMaterial3D).emission_energy_multiplier = e
		if b.light: (b.light as OmniLight3D).light_energy = 2.2 if on else 0.0
	var p: Node3D = Game.player
	if p and to_local(p.global_position).distance_to(Vector3(20, 14, -40)) < 45.0 and spark_spots.size() > 0:
		spark_t -= dt
		if spark_t <= 0.0:
			spark_t = randf_range(1.6, 4.2)
			var sp: Vector3 = spark_spots.pick_random()
			FX.sparks(to_global(sp), Color(0.45, 0.95, 1.0) if powered else Color(1, 0.65, 0.25), 8, 3.5)
			play_at("mast_spark", sp, -10.0, 0.15)
	for b in ([] if O775.ON and O775.behind(to_global(Vector3(20.6, 38, -40.6)), 16.0) else birds):
		var a: float = t * b.speed + b.phase
		var n: Node3D = b.node
		n.position = Vector3(20.6 + cos(a) * b.r, b.y + sin(t * 0.7 + b.phase) * 0.8, -40.6 + sin(a) * b.r)
		n.rotation.y = -a + (PI if b.speed > 0 else 0.0)
		n.rotation.z = -0.35 * signf(b.speed)
		var fl := sin(t * 9.0 + b.flap) * 0.6 if fmod(t * 0.3 + b.flap, 2.0) < 1.2 else 0.1
		b.wings[0].rotation.z = fl; b.wings[1].rotation.z = -fl
	# until it is aligned the dish pushes out Grudd's broadcast: slow orange pulses you can see from afar
	if not powered and level and level.dish_pivot and p and p.global_position.distance_to(level.dish_pivot.global_position) < 140.0:
		broadcast_t -= dt
		if broadcast_t <= 0.0:
			broadcast_t = 3.2
			FX.ring(level.dish_pivot.global_position, Color(1.0, 0.45, 0.1), 3.5)
	# the top beacon pings softly when you are near it
	if p and to_local(p.global_position).distance_to(Vector3(20.6, 40, -40.6)) < 34.0:
		ping_t -= dt
		if ping_t <= 0.0:
			ping_t = 1.0 / 0.75
			play_at("mast_beacon", Vector3(20.6, 49.1, -40.6), -16.0, 0.02)
	screen_t -= dt
	for i in (0 if O775.ON and not bars.is_empty() and O775.far((bars[0] as Node3D).global_position) > 70.0 else bars.size()):      # (hand-sized)
		var b: MeshInstance3D = bars[i]
		var h := 0.25 + 0.75 * absf(sin(t * (1.3 + i * 0.37) + i * 1.7)) * (1.0 if powered else 0.55 + 0.45 * float(int(t * 4.0 + i) % 3 == 0))
		var full: float = b.get_meta("h")
		preload("res://scripts/level/g809/g809.gd").moved(b)      # g809: the camera's props pass can put it under another parent
		b.scale.y = lerpf(b.scale.y, h * full, 1.0 - exp(-8.0 * dt))
		b.position.y = b.get_meta("y0") - full * 0.5 + b.scale.y * 0.5
		b.set_meta("at", b.position.y)
	if screen_t <= 0.0:
		screen_t = 0.45
		for l: Label3D in screen_labels:
			var kind: String = l.get_meta("kind")
			match kind:
				"signal":
					l.text = ("SIGNAL LOCKED\nRELAY ONLINE" if powered else "SIGNAL: ???\nDISH OFF-AXIS")
					l.modulate = Color(0.45, 1, 0.9) if powered else (Color(1, 0.55, 0.2) if int(t * 2.0) % 2 == 0 else Color(1, 0.3, 0.2))
				"freq":
					l.text = "FREQ %d.%02d\nGAIN %d%%" % [118 + int(t) % 7, randi() % 100, (96 + randi() % 4) if powered else (12 + randi() % 30)]
				"wind":
					var g: float = gust_named("c1").get("amount", 0.0)
					l.text = "WIND %d KN\n%s" % [int(14 + g * 38 + randf() * 3), "GUST!" if g > 0.3 else "STEADY"]
					l.modulate = Color(1, 0.4, 0.3) if g > 0.3 else Color(0.6, 0.95, 1)

## debug: --mast-helix-test walks Vesk from the dish deck up the spiral catwalk and prints how high he got
var helix_t := -1.0
func _helix_test(dt: float) -> void:
	var p: CharacterBody3D = Game.player
	if p == null: return
	if helix_t < 0.0:
		helix_t = 0.0
		p.global_position = to_global(Vector3(16.8, 20.1, -36.8)); p.velocity = Vector3.ZERO
	helix_t += dt
	var sp := Vector3(20.6, 0, -40.6)
	var lp := to_local(p.global_position)
	var d := Vector3(lp.x - sp.x, 0, lp.z - sp.z)
	var yaw: float
	if helix_t < 1.6 and d.length() > 2.4: yaw = atan2(-d.x, -d.z)
	else:
		var tng := Vector3(-d.z, 0, d.x).normalized()   # counter-clockwise in x/z = increasing angle
		var inward := -d.normalized() * (d.length() - 1.95) * 0.6
		var w := tng + inward
		yaw = atan2(w.x, w.z)
	Game.cam.yaw = yaw
	Input.action_press("move_forward")
	if fmod(helix_t, 0.25) < dt: print("[helix] t=%.1f pos=%s" % [helix_t, p.global_position])
	if helix_t > 16.0:
		print("[helix] done pos=%s" % p.global_position); get_tree().quit()

## debug: --mast-gust-test stands Vesk in the open on the east catwalk and prints where the wind puts him
var gust_test_t := -1.0
func _gust_test(dt: float) -> void:
	var p: CharacterBody3D = Game.player
	if p == null: return
	if gust_test_t < 0.0:
		gust_test_t = 0.0; p.global_position = to_global(Vector3(26.0, 12.9, -29.9)); p.respawn_pos = p.global_position
	gust_test_t += dt
	if fmod(gust_test_t, 0.5) < dt: print("[gust] t=%.1f amount=%.2f pos=%s" % [gust_test_t, gust_named("c1").get("amount", 0.0), p.global_position])
	if gust_test_t > 9.0 and gust_testing:      # t859: a verdict: the gust shoves him along, but not off the catwalk
		gust_testing = false
		var d := p.global_position - to_global(Vector3(26.0, 12.9, -29.9)); var push := Vector2(d.x, d.z).length()
		var ok := push > 0.3 and push < 4.0 and absf(d.y) < 1.0
		print("[gust] %s: shoved %.1f m, %.1f m lower" % ["ALL PASS" if ok else "FAILED", push, -d.y]); get_tree().quit(0 if ok else 1)

func _physics_process(dt: float) -> void:
	t += dt; _st += 1
	if gust_testing: _gust_test(dt)
	if helix_testing: _helix_test(dt)
	_wind(dt)
	_sprockets(dt)

## the pylon lift clanks off each time it leaves the top or the bottom
var lift_phase := 0.0
func _lift() -> void:
	if level == null: return
	for m in level.movers:
		if m.id != "mast_lift" or not m.powered: continue
		var ph := fmod(m.t / m.period, 1.0)
		if (ph < lift_phase and lift_phase > 0.9) or (ph >= 0.5 and lift_phase < 0.5):
			Snd.at("lift_move", m.body.global_position, -6.0)
			play_at("mast_crank", to_local(m.body.global_position), -8.0, 0.1)
		lift_phase = ph

func _process(dt: float) -> void:
	_lift()
	_dish(dt)
	_ambient(dt)
