extends Node
## Sky zones: the runtime of the two reworked "activate" story zones (layout: level/areas/w_skyzones.gd).
##   WIND TURBINES  each breaker starts a spin-up (`hold` seconds) instead of counting at once. A squad drops
##                  onto that pier as it starts; a bot standing on the breaker jams it (the lights flicker red,
##                  the spin-up slips back). Progress reads off the turbine itself: a run of lamps chases along
##                  the cable from the breaker and up the tower as it fills, the rotor winds up and its hum rises.
##                  The third turbine's surge arcs out and scraps every guard left on the docks.
##   SIGNAL MAST    the cranks count at once; each one lights the lattice rings a step and raises the dish hum,
##                  and draws its `squads` entry in (to the deck). Aligning the dish zaps what is left.
## The story (story.gd) hands thrown switches here through the zone's `driver` key. `--no-skyzones` turns it
## all off (the zones then play as before). `--skyzones-log` prints each step.
## Late polish (`--no-late-polish` turns it off): Dodger calls the first jammed breaker, points on to the next
## pier after the first turbine comes online, and sends Vesk up the spire catwalk for the last crank. Each
## breaker gets a painted keep-clear ring the size of the jam radius, lit with the turbine's state (amber while
## it spins up, flashing red when a bot jams it, cyan once online), so "keep bots off the breaker" has a shape.
## Sky polish (`--no-sky-polish` / `--no-sky-fight-polish`, level/areas/x_sky_polish.gd): a squad called in by a
## breaker waits (up to 6 s) for a story line (the arrival talk, Dodger's call-outs) to finish, and the turbine's
## spin-up idles at a third until its squad is down on the pier, so the jam fight still happens when the first
## breaker is thrown during the arrival lines.

const Device := preload("res://scripts/device.gd")

const JAM_R := 2.8              # a bot this close to a spinning breaker jams it
const BULB_GAP := 0.55
const C_OFF := Color(0.13, 0.11, 0.09)
const C_CHARGE := Color(1.0, 0.68, 0.2)
const C_ON := Color(0.35, 0.95, 1.0)
const C_JAM := Color(1.0, 0.18, 0.12)

var off := false
var log_on := OS.get_cmdline_user_args().has("--skyzones-log")
var t := 0.0
var tb: Array = []              # per turbine: { i, sw, z, state: idle|spin|online, prog, hold, jam, jam_t, said, mm, pts, snd, base, top }
var built := false
var upd_t := 0.0
var demo := false
var polish := not OS.get_cmdline_user_args().has("--no-late-polish")
var said_jam := false
var sky_polish := not (OS.get_cmdline_user_args().has("--no-sky-polish") or OS.get_cmdline_user_args().has("--no-sky-fight-polish") \
	or OS.get_cmdline_user_args().has("--no-spread"))
const SQUAD_TALK_WAIT := 6.0     # sky polish: a squad waits at most this long for the cast to finish a line
const SPIN_IDLE := 0.33          # sky polish: a spin-up idles here until its squad has dropped in

static var _bulb: SphereMesh
static var _bulb_mat: StandardMaterial3D
static var _cable_mat: StandardMaterial3D
static var _unit: BoxMesh
static var _ring: TorusMesh
var ring_mm: MultiMesh

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	off = a.has("--no-skyzones")
	for s in a: if s.begins_with("--traverse"): off = true
	if off: set_physics_process(false); return
	Game.zone_cleared.connect(_on_cleared)
	Snd.line_started.connect(func(id, _who, _txt): _line = String(id))
	_setup.call_deferred()
	preload("res://scripts/level/f1011/f1011.gd").add(self)

## f1011: Continue has read the save: the turbines have power, so do their lamp runs
func reload_from_save() -> void:
	if not Game.is_complete("turbines"): return
	for s in tb: if s.state == "idle": _online(s, true)

func _log(s: String) -> void:
	if log_on: print("[skyzones] ", s)

func _zone(id: String) -> Dictionary:
	if Game.level == null or not "zones" in Game.level: return {}
	for z in Game.level.zones: if z.id == id: return z
	return {}

# ---------------------------------------------------------------- the turbines' lamp runs
func _setup() -> void:
	var L: Node = Game.level
	var z := _zone("turbines")
	if L == null or z.is_empty() or z.get("driver", "") != "SkyZones" or not "turbines" in L: return
	var list: Array = L.turbines
	var sws: Array = z.switches
	if _bulb == null:
		_bulb = SphereMesh.new(); _bulb.radius = 0.09; _bulb.height = 0.18; _bulb.radial_segments = 8; _bulb.rings = 4
		preload("res://scripts/level/lock522/lock522.gd").round_ball(_bulb)     # lock522
		_bulb_mat = StandardMaterial3D.new(); _bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bulb_mat.vertex_color_use_as_albedo = true
		_cable_mat = StandardMaterial3D.new(); _cable_mat.albedo_color = Color(0.12, 0.12, 0.13); _cable_mat.roughness = 0.8
		_unit = BoxMesh.new(); _unit.size = Vector3.ONE
	for i in mini(3, mini(list.size(), sws.size())):
		var n: Node3D = list[i].node
		var rotor: Node3D = list[i].rotor
		var sp: Vector3 = sws[i].pos
		var tp := n.global_position
		var flat := Vector3(sp.x - tp.x, 0, sp.z - tp.z)
		var dir := flat.normalized() if flat.length() > 0.1 else Vector3.FORWARD
		var base := Vector3(tp.x, sp.y, tp.z) + dir * 0.75
		var top_y: float = (rotor.global_position.y if rotor else tp.y + 7.4) - 1.2
		var foot := sp + Vector3(0, 0.06, 0) - dir * 0.5
		var pts: Array = []
		var run := foot.distance_to(base)
		for k in int(run / BULB_GAP) + 1: pts.append(foot.lerp(base, k * BULB_GAP / maxf(run, 0.01)) + Vector3(0, 0.08, 0))
		var rise := top_y - base.y
		for k in range(1, int(rise / BULB_GAP) + 1): pts.append(base + Vector3(0, k * BULB_GAP, 0))
		# the cable the lamps ride on
		var root := Node3D.new(); root.name = "SkyTurbineRun%d" % i; L.add_child(root)
		_box(root, (foot + base) * 0.5 + Vector3(0, 0.04, 0), Vector3(0.09, 0.08, run), dir)
		_box(root, base + Vector3(0, rise * 0.5, 0) - dir * 0.04, Vector3(0.08, rise, 0.08), dir)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _bulb
		mm.instance_count = pts.size()
		for k in pts.size():
			mm.set_instance_transform(k, Transform3D(Basis(), pts[k]))
			mm.set_instance_color(k, C_OFF)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _bulb_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi)
		tb.append({ i = i, sw = null, z = z, state = "idle", prog = 0.0, hold = float(sws[i].get("hold", 5.0)), jam = false, jam_t = 0.0,
			said = false, mm = mm, pts = pts, snd = null, node = n, top = Vector3(tp.x, top_y + 1.2, tp.z), spot = sp })
	built = true
	if polish and not tb.is_empty(): _rings(L)
	for a in OS.get_cmdline_user_args():     # --skyzones-demo=<0..1>: turbine 1 frozen mid spin-up, turbine 2 online (screenshots)
		if a.begins_with("--skyzones-demo=") and tb.size() >= 2:
			demo = true; tb[0].state = "spin"; tb[0].prog = float(a.substr(16)); _online(tb[1], true)
	if Game.is_complete("turbines"):
		for s in tb: _online(s, true)
	_log("turbine lamp runs: %s" % str(tb.map(func(s): return s.pts.size())))

func _box(parent: Node3D, pos: Vector3, size: Vector3, dir: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _unit; mi.material_override = _cable_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).scaled_local(size), pos)

# ---------------------------------------------------------------- story hooks (story.gd driver)
func begin(z: Dictionary) -> void:
	_log("begin %s" % z.id)
	if z.id == "turbines":
		for s in tb: if s.state != "online": s.state = "idle"; s.prog = 0.0

## a switch was hit: the turbines take it over (spin-up); the mast counts at once but calls in its squad
func thrown(z: Dictionary, sw: Node3D) -> bool:
	var i := int(sw.get_meta("index"))
	var st: Node = Game.story
	if z.id == "turbines" and i < tb.size():
		var s: Dictionary = tb[i]
		s.sw = sw; s.state = "spin"; s.prog = 0.0; s.z = z
		if st and st.get("debug_auto"): s.hold = 0.4
		Snd.at("docks_crane_motor", s.top, -4, 0.05)
		Snd.at("hz_magnet_charge", s.spot, -6, 0.05)
		if Game.hud: Game.hud.toast_small("TURBINE %d SPINNING UP - KEEP BOTS OFF THE BREAKER" % (i + 1), C_CHARGE)
		var sq: Dictionary = z.switches[i].get("squad", {})
		s.waiting = false
		if not sq.is_empty():
			s.waiting = sky_polish and not (st and st.get("debug_auto"))
			_squad(z, sq, 0.7, s)
		_log("turbine %d thrown, hold %.1f" % [i, s.hold])
		return true
	if z.id == "mast":
		var done: int = (st.switched if st else 0) + 1
		var total: int = z.switches.size()
		for sq in z.get("squads", []): if int(sq.get("after", -1)) == done: _squad(z, sq, 1.2)
		_mast_step(done, total)
		_log("mast crank %d (%d/%d)" % [i, done, total])
	return false

## a story line (the cast's "sky_..." lines, not the crowd's or Dodger's barks) is playing or waiting its turn
var _line := ""
func _story_talk() -> bool:
	if Snd.talking() and _line.begins_with("sky_"): return true
	for id in Snd.voice_queue: if String(id).begins_with("sky_"): return true
	return false

func _squad(z: Dictionary, sq: Dictionary, delay: float, tb_s := {}) -> void:
	var st: Node = Game.story
	if st == null or st.get("debug_auto"): return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, delay): return
	# sky polish: a breaker's squad not over the cast's lines (the arrival talk; the mast's deck guards wait for
	# theirs in story.gd, and its cranks' squads keep their beat)
	var waited := 0.0
	while sky_polish and not tb_s.is_empty() and waited < SQUAD_TALK_WAIT and _story_talk():
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
		waited += 0.25
	if waited > 0.0: _log("squad waited %.1f s for the talk" % waited)
	if not tb_s.is_empty(): tb_s.waiting = false
	if not st.active or st.index >= st.zones.size() or st.zones[st.index] != z: return
	var L: Node = Game.level
	var r: Rect2 = L.islands.get(sq.get("island", ""), Rect2())
	if r.size.x <= 0.0: return
	var y: float = float(sq.get("y", L.heights.get(sq.island, 0.0)))
	st._spawn_in(r, y, sq)
	if randf() < 0.5: Snd.bark("dodger", "spawn")
	_log("squad on %s: %s" % [sq.island, str(sq)])

# ---------------------------------------------------------------- per frame
func _physics_process(dt: float) -> void:
	t += dt
	_mast_catch()
	if not built or tb.is_empty(): return
	var st: Node = Game.story
	var running := false
	for s in tb:
		if s.state == "spin":
			running = true
			if not demo: _spin(s, dt, st)
	# lamp colours: every frame while a spin-up runs, a few times a second otherwise (and only nearby)
	upd_t -= dt
	var pl: Node3D = Game.player
	if pl == null: return
	var near := false
	for s in tb: if (s.top as Vector3).distance_to(pl.global_position) < 80.0: near = true
	if not near: return
	if not running and upd_t > 0.0: return
	upd_t = 0.25 if Device.phone() else 0.08
	for s in tb: _paint(s)

func _spin(s: Dictionary, dt: float, st: Node) -> void:
	# jammed while a bot leans on the breaker
	var jam := false
	if st:
		for b in st.alive:
			if not is_instance_valid(b) or b.dead: continue
			var d: Vector3 = b.global_position - s.spot
			if Vector2(d.x, d.z).length() < JAM_R and absf(d.y) < 2.2: jam = true; break
	s.jam = jam
	if jam:
		s.prog = maxf(0.0, s.prog - dt * 0.12)
		s.jam_t -= dt
		if s.jam_t <= 0.0:
			s.jam_t = 0.45
			FX.sparks(s.spot + Vector3(0, 1.2, 0), C_JAM, 8, 4.0)
			Snd.at("crane_jam_sputter", s.spot, -6, 0.1, 1.0)
		if not s.said and Game.hud:
			s.said = true; Game.hud.toast_small("BREAKER JAMMED - KNOCK THAT BOT OFF IT", C_JAM)
			if polish and not said_jam: said_jam = true; Snd.voice("sky_turbines_jam_1")
	else:
		s.prog = minf(1.0, s.prog + dt / maxf(0.1, s.hold))
		if s.get("waiting", false): s.prog = minf(s.prog, SPIN_IDLE)
	var L: Node = Game.level
	if L and s.i < L.turbines.size(): L.turbines[s.i].spin = lerpf(0.08, 7.0, pow(s.prog, 1.5)) * (0.6 if jam else 1.0)
	var snd := _snd(s)
	if snd: snd.pitch_scale = lerpf(0.55, 1.05, s.prog); Snd.set_db(snd, lerpf(-16.0, -8.0, s.prog))
	if s.prog >= 1.0: _online(s)

func _snd(s: Dictionary) -> AudioStreamPlayer3D:
	if s.snd and is_instance_valid(s.snd): return s.snd
	s.snd = (s.node as Node3D).get_node_or_null("SndLoop")
	return s.snd

func _online(s: Dictionary, quiet := false) -> void:
	s.state = "online"; s.prog = 1.0
	var L: Node = Game.level
	if L and s.i < L.turbines.size(): L.turbines[s.i].spin = 9.0
	_paint(s)
	if quiet: return
	FX.ring(s.top, C_ON, 1.6)
	FX.sparks(s.top, C_ON, 22, 7.0)
	FX.shake(0.25)
	Snd.at("hz_magnet_ready", s.top, -2, 0.03)
	var snd := _snd(s)
	if snd: snd.pitch_scale = 1.0; Snd.set_db(snd, -9.0)
	var n := tb.filter(func(x): return x.state == "online").size()
	if Game.hud and n < tb.size(): Game.hud.toast_small("TURBINE %d ONLINE  (%d/%d)" % [s.i + 1, n, tb.size()], C_ON)
	if polish and n == 1 and tb.size() > 1: Snd.voice("sky_turbines_next_1")
	_log("turbine %d online" % s.i)
	var st: Node = Game.story
	if st and s.sw and is_instance_valid(s.sw): st.switch_done(s.z, s.sw)

## the keep-clear rings: one MultiMesh (3 flat tori) on the bulbs' vertex-colour material, so no new material
func _rings(L: Node) -> void:
	if _ring == null:
		_ring = TorusMesh.new(); _ring.inner_radius = JAM_R - 0.3; _ring.outer_radius = JAM_R; _ring.rings = 32; _ring.ring_segments = 3
		preload("res://scripts/level/lock522/lock522.gd").round_ring(_ring, 8)     # lock522
	ring_mm = MultiMesh.new(); ring_mm.transform_format = MultiMesh.TRANSFORM_3D; ring_mm.use_colors = true; ring_mm.mesh = _ring
	ring_mm.instance_count = tb.size()
	for s in tb:
		ring_mm.set_instance_transform(s.i, Transform3D(Basis().scaled(Vector3(1, 0.25, 1)), (s.spot as Vector3) + Vector3(0, 0.06, 0)))
		ring_mm.set_instance_color(s.i, C_OFF)
	var mi := MultiMeshInstance3D.new(); mi.name = "SkyBreakerRings"; mi.multimesh = ring_mm; mi.material_override = _bulb_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mi)

func _paint_ring(s: Dictionary) -> void:
	if ring_mm == null: return
	var c := C_OFF
	match s.state:
		"idle":
			if Game.story and Game.story.active and Game.story.current_id() == "turbines": c = C_OFF.lerp(C_CHARGE, 0.35 + 0.25 * sin(t * 3.0))
		"spin":
			c = (C_JAM if fmod(t * preload("res://scripts/level/a11y495/a11y495.gd").rate(6.0, 1.0), 2.0) < 1.0 else C_OFF) if s.jam else C_CHARGE * (0.75 + 0.25 * sin(t * 8.0))
		"online":
			c = C_ON * 0.6
	c.a = 1.0
	ring_mm.set_instance_color(s.i, c)

func _paint(s: Dictionary) -> void:
	_paint_ring(s)
	var mm: MultiMesh = s.mm
	var n: int = mm.instance_count
	match s.state:
		"idle":
			# a slow amber blip at the breaker end says "start here" while the zone is on
			var on: bool = Game.story and Game.story.active and Game.story.current_id() == "turbines"
			for k in n:
				var c := C_OFF
				if on and k < 3: c = C_OFF.lerp(C_CHARGE, 0.5 + 0.5 * sin(t * 4.0 - k * 1.2))
				mm.set_instance_color(k, c)
		"spin":
			var lit: float = s.prog * n
			for k in n:
				var c := C_OFF
				if k < lit:
					var chase := 0.55 + 0.45 * sin(k * 0.9 - t * 14.0)
					c = C_CHARGE * chase
					if k >= int(lit) - 1: c = Color(1, 0.95, 0.75)      # the head of the run
				if s.jam and fmod(t * preload("res://scripts/level/a11y495/a11y495.gd").rate(9.0, 0.0) + k, 2.0) < 1.0: c = C_JAM if k < lit + 2 else C_OFF
				c.a = 1.0
				mm.set_instance_color(k, c)
		"online":
			for k in n:
				var c := C_ON * (0.7 + 0.3 * sin(k * 0.6 - t * 5.0)); c.a = 1.0
				mm.set_instance_color(k, c)

# ---------------------------------------------------------------- the mast
## While the dish is being aligned, a fall off the deck or the spire catwalk is caught like a fall into the sky:
## Vesk is put back on the deck (and loses the usual hull pip) instead of landing at the foot of the mast
## and doing the whole climb again.
var mast_high := 0.0
func _mast_catch() -> void:
	var st: Node = Game.story
	var pl: CharacterBody3D = Game.player
	var L: Node = Game.level
	if st == null or pl == null or L == null or not st.active or st.current_id() != "mast": return
	var top: Vector3 = L.mast_top
	var p := pl.global_position
	if Vector2(p.x - top.x, p.z - top.z).length() > 20.0: return
	if p.y > 19.5 and pl.is_on_floor(): mast_high = t
	if p.y < 14.0 and t - mast_high < 4.0 and pl.velocity.y < -6.0:
		var spot := Vector3(top.x, 20.1, top.z)
		var bd := INF
		for c in L.checkpoints:
			var d: float = (c.pos as Vector3).distance_to(spot)
			if absf(c.pos.y - 20.1) < 0.6 and d < bd: bd = d; spot = c.pos
		mast_high = -9.0
		pl.respawn_pos = spot; pl.respawn()
		Game.player_fell.emit()
		if Game.combat: Game.combat.hurt_player(1, null, true)
		FX.ring(spot + Vector3(0, 0.1, 0), C_ON, 1.0)
		_log("caught a fall off the mast: back on the deck")

func _mast_fx() -> Node:
	return Game.level.get_node_or_null("MastFX") if Game.level else null

func _mast_step(done: int, total: int) -> void:
	var fx := _mast_fx()
	var L: Node = Game.level
	if fx and "power_rings" in fx and not fx.powered:
		var rings: Array = fx.power_rings
		var lower := mini(4, rings.size())
		var lit := int(ceil(float(lower) * done / maxf(1.0, total)))
		for i in lit:
			var m: StandardMaterial3D = rings[i]
			m.emission = C_ON; m.emission_energy_multiplier = 6.0
			if i == lit - 1 and L and L.get("mast_top") != null: FX.ring(Vector3(L.mast_top.x, 8.0 + i * 3.0, L.mast_top.z), C_ON, 1.4)
		if fx.hum: create_tween().tween_property(fx.hum, "pitch_scale", lerpf(0.72, 0.95, float(done) / total), 0.8)
	Snd.play("mast_relay_click", -4, 0.0)
	const T495 := preload("res://scripts/level/text495/text495.gd")
	var spire: bool = not T495.on or T495.last_switch() == 2      # text495: the spire crank can be turned first
	if polish and done == total - 1 and total > 1 and spire: Snd.voice("sky_mast_spire_1")
	if Game.hud and done < total:
		Game.hud.toast_small(("DISH %d/%d - SIGNAL CRACKLING" if done == 1 else "DISH %d/%d - LAST CRANK IS UP THE SPIRE" if spire else "DISH %d/%d - LAST CRANK IS ON THE DECK") % [done, total], C_ON)

# ---------------------------------------------------------------- pay-off: the surge scraps the leftovers
func _on_cleared(id: String) -> void:
	if id != "turbines" and id != "mast": return
	var z := _zone(id)
	if z.get("driver", "") != "SkyZones": return
	var st: Node = Game.story
	var from: Vector3
	if id == "turbines":
		FX.shake(0.5)
		for s in tb: FX.ring(s.top, C_ON, 2.4)
		Snd.play("hz_volt_blast", -3, 0.0)
	elif Game.level and Game.level.get("dish_pivot"):
		from = Game.level.dish_pivot.global_position
	if st == null: return
	var left: Array = (st.alive as Array).filter(func(b): return is_instance_valid(b) and not b.dead)
	_log("%s cleared: surge scraps %d leftovers" % [id, left.size()])
	for b in left:
		var src := from
		if id == "turbines":
			var best := INF
			for s in tb:
				var d: float = (s.top as Vector3).distance_to(b.global_position)
				if d < best: best = d; src = s.top
		_zap(src, b)

func _zap(src: Vector3, b: Node3D) -> void:
	for k in 6:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.06): return
		if not is_instance_valid(b): return
		var p := src.lerp(b.center(), (k + 1) / 6.0) + Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		FX.sparks(p, C_ON, 5, 3.0)
	if is_instance_valid(b) and not b.dead:
		Snd.at("hz_short_zap", b.global_position, -4)
		b.die(false)
		preload("res://scripts/level/f850/f850.gd").paid()     # f850: what it drops is in the save too, the zone's own save was 0.4 s ago
