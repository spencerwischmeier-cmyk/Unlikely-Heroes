extends Node3D
## life43: ambient life for Dock Plaza and the Cargo Docks (the first hubs after the Junkyard). Reusable: the places
## are data (life_data.gd, one list per level) and each "spot" is a small routine of a known kind:
##   chat    two citizens talking (calm) or huddled (panic)         vendor  a cart keeper, awning flapping
##   sweep   someone sweeping (calm only)                            ladder  a worker on a step ladder, hammering
##   kids    a child chasing a pet round a loop (calm only)          fisher  an angler who ignores the panic
##   hoist   a cargo hoist swinging crates off the pier edge         ferry   a sky ferry that arrives, moors, loads, leaves
##   flag    a flag in the wind (shader cloth)                       snd     a 3D ambient sound point (gulls etc)
## Story state hooks into what already exists instead of a new system: calm = the quiet morning (Panic node hidden),
## the Crane Bot down (Panic.calm), or the area's zone done (Game.is_complete(zone), the same zone ids liberation.gd
## uses, so Continue restores it); `--liberate=plaza,docks|all` works too. While the city panics, spots without
## `calm` stay but crouch or carry on in character, the rest stay out.
## Cheap: a spot is only BUILT when Vesk comes within its wake distance and FREED when he goes well past it, a few
## routines tick per frame at most, citizens are the existing models/animations (models/citizens), props are
## code-built single meshes on one shared material (life_props.gd), flags are a vertex shader, sounds are existing
## SFX through 6 pooled players. Phones skip the `lite = false` spots and wake nearer (Device.reach()); no lights,
## no instance uniforms. No new ElevenLabs audio.
## Flags: --no-life43 (all off; built in scripts/level/areas/y_life43.gd), --life43-calm / --life43-panic (force the
## state, for shots), --life43-debug (prints what is awake every 5 s).

const Device := preload("res://scripts/device.gd")
const Props := preload("res://scripts/level/life/life_props.gd")
const Data := preload("res://scripts/level/life/life_data.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")   # life77: the people stand in the "ambient_citizens" group
const SPECIES := {"frog": "cit_frog", "bird": "cit_bird", "mole": "cit_mole", "goat": "cit_goat"}

var groups: Array = []
const L763 := preload("res://scripts/level/l763/l763.gd")   # l795
var t := 0.0
var _chk := 0.5
var _scenes := {}
var _calm_cache := {}
var _force := ""          # "calm" / "panic" (debug)
var _debug := false
var _lib: Array = []      # --liberate= areas
var _panic: Node
var _ray := PhysicsRayQueryParameters3D.new()
var _sfx_players: Array = []
var _sfx_i := 0
var _sfx_cache := {}
var _dbg_t := 5.0
var _built_at := 0.0
const WAIT_S := 0.15
const X513 := preload("res://scripts/level/life513/life513.gd")
var _reach: float = Device.reach()

func setup(spots: Array) -> void:
	var args := OS.get_cmdline_user_args()
	_debug = args.has("--life43-debug")
	if args.has("--life43-calm"): _force = "calm"
	if args.has("--life43-panic"): _force = "panic"
	for a in args:
		if a.begins_with("--liberate="): _lib = a.substr(11).split(",")
	_ray.collision_mask = 1; _ray.hit_from_inside = true
	add_spots(spots)

## add more places (a later level's area file can call this with its own list)
func add_spots(spots: Array) -> void:
	for s in spots:
		if s.get("lite", true) == false and Device.phone(): continue
		groups.append({d = s, root = null, built_calm = null, failed = false, p = {}, at = s.at})

# ------------------------------------------------------------------ state
func calm_for(zone: String) -> bool:
	if _force != "": return _force == "calm"
	if _panic == null or not is_instance_valid(_panic): _panic = get_parent().get_node_or_null("Panic") if get_parent() else null
	if _panic != null:
		if not (_panic as Node3D).visible: return true            # the quiet morning, before the signal
		if _panic.get("calm"): return true                        # the Crane Bot is down
	elif not OS.get_cmdline_user_args().has("--no-panic"):
		pass
	for a in _lib:
		if a == "all" or (a == "plaza" and zone == "plaza") or (a == "docks" and zone == "turbines"): return true
	return Game.is_complete(zone)

func _player_pos() -> Vector3:
	var p: Node3D = Game.player
	return p.global_position if p and is_instance_valid(p) else Vector3(1e6, 0, 1e6)

func _process(dt: float) -> void:
	t += dt
	_chk -= dt
	if _chk <= 0.0:
		_chk = 0.35
		_refresh()
	for g in groups:
		if g.root != null and g.get("tick", true): _tick(g, dt)
	if _debug:
		_dbg_t -= dt
		if _dbg_t <= 0.0:
			_dbg_t = 5.0
			var n := 0
			for g in groups: if g.root != null: n += 1
			print("[life43] awake %d of %d spots, calm plaza %s docks %s" % [n, groups.size(), calm_for("plaza"), calm_for("turbines")])

func _refresh() -> void:
	var pp := _player_pos()
	_calm_cache.clear()
	var ready := preload("res://scripts/level/cont505/cont505.gd").ticks(self) > 30
	for g in groups:
		var d: Dictionary = g.d
		var r: float = d.get("r", 45.0) * _reach
		var dist := pp.distance_to(g.at)
		var z: String = d.get("zone", "")
		if not _calm_cache.has(z): _calm_cache[z] = calm_for(z)
		var calm: bool = _calm_cache[z]
		var want: bool = dist < r and (calm or not d.get("calm", false))
		if g.root == null:
			if want and ready and not g.failed and preload("res://scripts/level/l949/l949.gd").scene_ok(g, dist, t):      # l949: not in view
				if preload("res://scripts/level/hitch241/hitch241.gd").busy():   # hitch241: the rest next frame
					# life513: another pass can start that clock first in every frame for up to a minute after a load, and then
					# no spot was ever built: people, cart and flags beside Vesk stayed missing. One gets through every WAIT_S.
					_chk = 0.0
					if t - _built_at < WAIT_S or not X513.on(): continue
				_built_at = t
				_build(g, calm)
		else:
			if dist > r + 22.0 or (d.get("calm", false) and not calm): _free(g)
			elif g.built_calm != calm: _state(g, calm)

func _free(g: Dictionary) -> void:
	if g.root: g.root.queue_free()
	g.root = null; g.p = {}

# ------------------------------------------------------------------ placing
## nearest clear floor (flat, nothing within `clear`, floor all round) to `at`; Vector3.INF if none
func _find(at: Vector3, clear: float) -> Vector3:
	var sp := get_world_3d().direct_space_state
	for ring in range(0, 7):
		var n := 1 if ring == 0 else 8
		for i in n:
			var a := TAU * i / 8.0 + ring * 0.4
			var c := at + Vector3(cos(a), 0, sin(a)) * ring * 1.4
			var gy := _ground(sp, c, at.y)
			if is_nan(gy): continue
			c.y = gy
			var ok := true
			# open sky overhead: building walls are one-sided meshes a ray from inside passes through, a roof is not
			_ray.from = c + Vector3(0, 0.2, 0); _ray.to = c + Vector3(0, 6.0, 0)
			if not sp.intersect_ray(_ray).is_empty(): continue
			for k in 8:
				var b := TAU * k / 8.0
				var dir := Vector3(cos(b), 0, sin(b))
				_ray.from = c + Vector3(0, 0.7, 0); _ray.to = c + Vector3(0, 0.7, 0) + dir * clear
				if not sp.intersect_ray(_ray).is_empty(): ok = false; break
				if is_nan(_ground(sp, c + dir * clear * 0.8, gy)): ok = false; break
			if ok: return c
	return Vector3.INF

func _ground(sp: PhysicsDirectSpaceState3D, c: Vector3, y: float) -> float:
	_ray.from = Vector3(c.x, y + 2.0, c.z); _ray.to = Vector3(c.x, y - 0.8, c.z)
	var h := sp.intersect_ray(_ray)
	if h.is_empty() or h.normal.y < 0.85 or absf(h.position.y - y) > 0.4: return NAN
	return h.position.y

# ------------------------------------------------------------------ citizens
func _scene(sp: String) -> PackedScene:
	var n: String = SPECIES.get(sp, "cit_frog")
	if not _scenes.has(n):
		var p := "res://models/citizens/%s.glb" % n
		_scenes[n] = load(p) if ResourceLoader.exists(p) else null
	return _scenes[n]

func _person(parent: Node3D, sp: String, s := 1.0) -> Dictionary:
	var holder := Node3D.new(); parent.add_child(holder)
	holder.scale = Vector3.ONE * s
	var sc := _scene(sp)
	var p := {node = holder, ap = null, clip = "", t = randf() * 2.0, rate = randf_range(0.92, 1.1), sp = sp}
	if sc == null: return p
	var m: Node3D = sc.instantiate(); holder.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	p.ap = ap
	preload("res://scripts/level/o776/o776.gd").mine(ap, holder)      # o776: rests off screen
	if ap:
		for n in ap.get_animation_list():
			var an := ap.get_animation(n)
			if an.loop_mode != Animation.LOOP_LINEAR: an.loop_mode = Animation.LOOP_LINEAR
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _reach >= 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preload("res://scripts/level/citlook495/citlook495.gd").spot(holder, sp, parent.global_position + Vector3(parent.get_child_count(), 0, 0))   # citlook495
	preload("res://scripts/level/citlook496/citlook496.gd").spot(holder, sp, parent.global_position + Vector3(parent.get_child_count(), 0, 0))   # citlook496
	return p

func _clip(p: Dictionary, c: String, speed := 1.0) -> void:
	var ap: AnimationPlayer = p.ap
	if ap == null: return
	if float(p.get("h77", 0.0)) > Life77.now(): return      # life77 is holding this person (greeting, cheering, ducking)
	ap.speed_scale = speed * p.rate
	if p.clip == c: return
	p.clip = c
	if ap.has_animation(c) and not preload("res://scripts/level/left492/left492.gd").hold(p, ap, c, 0.25): ap.play(c, 0.25); preload("res://scripts/level/repeat271/repeat271.gd").phase(ap, c)   # repeat271

func _pick(list: Array) -> String:
	return list[randi() % list.size()]

# ------------------------------------------------------------------ build one spot
func _build(g: Dictionary, calm: bool) -> void:
	var d: Dictionary = g.d
	var k: String = d.k
	var pos: Vector3 = d.at
	var clear: float = {hoist = 5.0, chat = 1.6, vendor = 2.0, sweep = 1.6, ladder = 1.3, kids = 0.5, flag = 0.7}.get(k, 0.0)
	if k == "hoist" and X689.ON: pos = X689.PUT
	elif not d.get("fixed", false) and clear > 0.0 and k != "kids":
		pos = _find(d.at, clear)
		if pos == Vector3.INF:
			g.failed = true
			if _debug: print("[life43] no clear floor for %s near %s" % [k, d.at])
			return
	var root := Node3D.new(); root.name = "Life_" + k
	add_child(root); root.global_position = pos
	root.rotation.y = d.get("yaw", 0.0)
	g.root = root; g.at = pos
	g.p = {}
	var ok := true
	if _debug: print("[life43] build %s at %s (wanted %s) calm %s" % [k, pos, d.at, calm])
	match k:
		"chat": _b_chat(g, d)
		"vendor": _b_vendor(g, d)
		"sweep": _b_sweep(g, d)
		"ladder": _b_ladder(g, d)
		"kids": ok = _b_kids(g, d)
		"fisher": _b_fisher(g, d)
		"hoist": _b_hoist(g, d)
		"ferry": _b_ferry(g, d)
		"flag": _b_flag(g, d)
		"snd": g.p.next = randf_range(2.0, 8.0)
	if ok: Life77.tag_spot(g)
	if ok and k == "fisher": (g.p.who.node as Node).add_to_group("l1006_posts")      # l1006: the crowd keeps off him
	if not ok:
		g.failed = true; root.queue_free(); g.root = null; return
	_state(g, calm)

func _state(g: Dictionary, calm: bool) -> void:
	g.built_calm = calm
	var p: Dictionary = g.p
	match g.d.k:
		"chat":
			for a in p.who:
				a.t = randf_range(0.2, 1.5)
				if not calm: _clip(a, "cower")
		"vendor", "ladder":
			(p.who as Dictionary).t = 0.1
			if not calm: _clip(p.who, "cower")
			p.phase = 0.0

# ------------------------------------------------------------------ tick
func _tick(g: Dictionary, dt: float) -> void:
	var p: Dictionary = g.p
	var calm: bool = g.built_calm
	match g.d.k:
		"chat": _t_chat(p, calm, dt)
		"vendor": _t_vendor(g, p, calm, dt)
		"sweep": _t_sweep(p, dt)
		"ladder": _t_ladder(g, p, calm, dt)
		"kids": _t_kids(p, dt)
		"fisher": _t_fisher(p, dt)
		"hoist": _t_hoist(g, p, dt)
		"ferry": _t_ferry(g, p, calm, dt)
		"snd":
			p.next -= dt
			if p.next <= 0.0:
				var ev: Array = g.d.get("every", [10.0, 20.0])
				p.next = randf_range(ev[0], ev[1])
				_sfx(g.d.sfx, g.root.global_position, g.d.get("db", -8.0), 70.0)

# --- chat
func _b_chat(g: Dictionary, d: Dictionary) -> void:
	var sp: Array = d.sp
	var a := _person(g.root, sp[0]); var b := _person(g.root, sp[1], 0.95)
	a.node.position = Vector3(-0.62, 0, 0); a.node.rotation.y = PI / 2 - 0.15
	b.node.position = Vector3(0.62, 0, 0); b.node.rotation.y = -PI / 2 + 0.15
	g.p.who = [a, b]

func _t_chat(p: Dictionary, calm: bool, dt: float) -> void:
	if not calm:
		for a in p.who: _clip(a, L763.hiding(self, a, t))      # l795
		return
	for a in p.who:
		a.t -= dt
		preload("res://scripts/level/l796/l796.gd").short(self, a, dt)      # l796: a wave is a wave, not five seconds of it
		if a.t <= 0.0:
			a.t = randf_range(2.2, 4.6)
			_clip(a, _pick(["idle", "look", "idle", "wave", "look"]), 1.0)

# --- vendor
func _b_vendor(g: Dictionary, d: Dictionary) -> void:
	var cart := Props.cart(); g.root.add_child(cart)
	var aw := Props.awning(); g.root.add_child(aw)
	aw.position = Vector3(0, 2.3, 0.15)
	var v := _person(g.root, d.get("sp", "mole")); v.node.position = Vector3(0, 0, -0.85); v.node.rotation.y = 0.0
	g.p.who = v; g.p.awning = aw; g.p.next = randf_range(3.0, 9.0); g.p.phase = 0.0

func _t_vendor(g: Dictionary, p: Dictionary, calm: bool, dt: float) -> void:
	var aw: Node3D = p.awning
	aw.rotation.z = sin(t * 2.1 + g.at.x) * 0.035 + sin(t * 5.3) * 0.01
	aw.rotation.x = sin(t * 1.4 + g.at.z) * 0.03 + 0.2
	if not calm: _clip(p.who, L763.hiding(self, p.who, t)); return      # l795
	var v: Dictionary = p.who
	v.t -= dt
	preload("res://scripts/level/l796/l796.gd").short(self, v, dt)      # l796
	if v.t <= 0.0:
		v.t = randf_range(2.5, 5.0)
		_clip(v, _pick(["idle", "wave", "idle", "look"]))
	p.next -= dt
	if p.next <= 0.0:
		p.next = randf_range(9.0, 16.0)
		_sfx(_pick(["mk_stall_1", "mk_stall_2", "mk_stall_3", "mk_stall_4", "mk_stall_5", "mk_kettle"]), g.root.global_position + Vector3(0, 1.4, 0), -6.0, 40.0)

# --- sweeper
func _b_sweep(g: Dictionary, d: Dictionary) -> void:
	var w := _person(g.root, d.get("sp", "frog"))
	var piv := Node3D.new(); w.node.add_child(piv); piv.position = Vector3(0, 0.85, 0.5)
	var br := Props.broom(); piv.add_child(br); br.rotation.x = -0.55
	br.position = Vector3(0, 0, 0)
	preload("res://scripts/level/g652/g652.gd").broom(w, piv, br)      # g652: on the floor, in both hands
	_clip(w, "carry" if w.node.has_meta("g652") else "idle")
	g.p.who = w; g.p.piv = piv; g.p.x = 0.0; g.p.dir = 1.0
	g.p.lane = preload("res://scripts/level/g652/g652.gd").lane(g.root, 1.8)      # g703

func _t_sweep(p: Dictionary, dt: float) -> void:
	if p.get("w652", false): return      # w652: resting on the broom
	var w: Dictionary = p.who
	p.x += p.dir * 0.28 * dt
	var ln: Vector2 = p.lane
	if p.x < ln.x: p.dir = 1.0; p.x = ln.x
	elif p.x > ln.y: p.dir = -1.0; p.x = ln.y
	w.node.position.x = p.x
	w.node.rotation.y = lerp_angle(w.node.rotation.y, PI / 2 * p.dir, 1.0 - exp(-4.0 * dt))
	(p.piv as Node3D).rotation.y = sin(t * 3.3) * 0.5
	(p.piv as Node3D).rotation.x = sin(t * 6.6) * 0.05

# --- ladder worker
func _b_ladder(g: Dictionary, d: Dictionary) -> void:
	var l := Props.ladder(); g.root.add_child(l); l.scale = Vector3.ONE * 0.62
	var w := _person(g.root, d.get("sp", "bird"), 0.9); w.node.position = Vector3(0, 1.25, 0.0)
	g.p.who = w; g.p.phase = 0.0; g.p.beat = 0.0; g.p.mode = 0

func _t_ladder(g: Dictionary, p: Dictionary, calm: bool, dt: float) -> void:
	if not calm: _clip(p.who, L763.hiding(self, p.who, t)); return      # l795
	var w: Dictionary = p.who
	p.phase -= dt
	if p.phase <= 0.0:
		p.mode = 1 - p.mode
		if p.mode == 1: p.phase = randf_range(3.0, 4.5); p.beat = 0.0; _clip(w, "wave", 1.5)
		else: p.phase = randf_range(2.5, 4.0); _clip(w, _pick(["idle", "look"]))
	if p.mode == 1:
		p.beat -= dt
		if p.beat <= 0.0:
			p.beat = 0.62
			_sfx(_pick(["os_hammer", "crew_hammer"]), g.root.global_position + Vector3(0, 2.0, 0), -9.0, 36.0)

# --- kids and pet
func _b_kids(g: Dictionary, d: Dictionary) -> bool:
	var sp := get_world_3d().direct_space_state
	var c: Vector3 = d.at
	var rad: float = d.get("rad", 6.0)
	var gy := _ground(sp, c, c.y)
	var good := false
	# the loop is walked round the spot: every sample must be floor with nothing in the way (shrinks until it fits)
	for tries in 4:
		good = true
		for i in 16:
			var a := TAU * i / 16.0
			var q := c + Vector3(cos(a), 0, sin(a)) * rad
			if is_nan(_ground(sp, q, c.y)) or is_nan(_ground(sp, c + Vector3(cos(a), 0, sin(a)) * (rad - 1.0), c.y)): good = false; break
			_ray.from = Vector3(q.x, c.y + 0.7, q.z); _ray.to = Vector3(c.x, c.y + 0.7, c.z) + Vector3(cos(a), 0, sin(a)) * (rad - 1.0)   # notice195: after _ground, which reuses _ray
			if not sp.intersect_ray(_ray).is_empty(): good = false; break
		if good: break
		rad -= 1.0
		if rad < 3.0: break
	if not good: return false
	g.root.global_position = c; g.root.rotation = Vector3.ZERO
	var kid := _person(g.root, d.get("sp", "mole"), 0.62)
	preload("res://scripts/level/citlook496/citlook496.gd").kid(kid.node, d.get("sp", "mole"))   # citlook496
	_clip(kid, "run", 0.95)
	var pet := Props.pet(); g.root.add_child(pet)
	var tl := Props.tail(); pet.add_child(tl); tl.position = Vector3(0, 0.3, -0.3)
	g.p = {who = kid, pet = pet, tail = tl, a = preload("res://scripts/level/l1065/l1065.gd").start(c, rad, randf() * TAU), rad = rad, dir = 1.0 if randf() < 0.5 else -1.0, flip = randf_range(14.0, 24.0), y = gy}
	return true

func _t_kids(p: Dictionary, dt: float) -> void:
	p.flip -= dt
	if p.flip <= 0.0: p.flip = randf_range(14.0, 24.0); p.dir = -p.dir
	var w: float = 2.8 / p.rad * p.dir
	p.a += w * dt
	var kid: Node3D = (p.who as Dictionary).node
	var pet: Node3D = p.pet
	var rad: float = p.rad
	var a: float = p.a
	kid.position = Vector3(cos(a) * rad, 0, sin(a) * rad)
	kid.rotation.y = atan2(-sin(a) * p.dir, cos(a) * p.dir)
	var pa: float = a + 1.9 / rad * p.dir
	pet.position = Vector3(cos(pa) * (rad + 0.3), absf(sin(t * 10.0)) * 0.1, sin(pa) * (rad + 0.3))
	pet.rotation.y = atan2(-sin(pa) * p.dir, cos(pa) * p.dir)
	pet.rotation.z = sin(t * 10.0) * 0.06
	(p.tail as Node3D).rotation.z = sin(t * 18.0) * 0.6

# --- fisher (carries on fishing whatever the city is doing)
func _b_fisher(g: Dictionary, d: Dictionary) -> void:
	var f := _person(g.root, d.get("sp", "goat"))
	var piv := Node3D.new(); f.node.add_child(piv); piv.position = Vector3(0.28, 0.85, 0.3)
	var rod := Props.rod(); piv.add_child(rod)
	rod.rotation.x = 0.0; rod.position = Vector3.ZERO
	piv.rotation.x = -0.55
	preload("res://scripts/level/g652/g652.gd").rod(f, piv)      # g652: in both hands
	var tip := Node3D.new(); piv.add_child(tip); tip.position = Vector3(0, 0, 2.0)
	var ln := Props.line(); tip.add_child(ln)
	var bk := Props.bucket(); g.root.add_child(bk); bk.position = Vector3(-0.75, 0, 0.1)
	_clip(f, "idle")
	g.p = {who = f, piv = piv, line = ln, next = randf_range(6.0, 12.0), hop = 0.0}

func _t_fisher(p: Dictionary, dt: float) -> void:
	var f: Dictionary = p.who
	(p.piv as Node3D).rotation.x = -0.55 + sin(t * 0.9) * 0.03 + (0.25 if p.hop > 0.0 else 0.0)
	(p.line as Node3D).rotation.z = sin(t * 1.7) * 0.05
	p.next -= dt
	if p.hop > 0.0:
		p.hop -= dt
		if p.hop <= 0.0: _clip(f, "idle")
	elif p.next <= 0.0:
		p.next = randf_range(9.0, 16.0)
		if randf() < 0.5: p.hop = 1.4; _clip(f, "hop")
		else: _clip(f, _pick(["look", "idle"]))

# --- cargo hoist: a yard crane that swings a crate from one pile to another (piles 4.2 m either side of the mast)
const X689 := preload("res://scripts/level/hoist689/hoist689.gd")      # its shapes on PC, and where it stands
const HOIST_T := 24.0
func _b_hoist(g: Dictionary, d: Dictionary) -> void:
	var mast := Props.hoist_mast(); g.root.add_child(mast)
	var boom := Node3D.new(); g.root.add_child(boom); boom.position = Vector3(0, 4.2, 0)
	var bm := Props.hoist_boom(); boom.add_child(bm)
	var rope_n := Node3D.new(); boom.add_child(rope_n); rope_n.position = Vector3(0, 0, -4.2)
	var rope := Props.rope(1.0); rope_n.add_child(rope)
	var crate := _crate(); rope_n.add_child(crate)
	var pile := _crate(); g.root.add_child(pile); pile.position = Vector3(-4.2, 0.0, 0.0)
	var pile_b := _crate(); g.root.add_child(pile_b); pile_b.position = Vector3(4.2, 0.0, 0.0); pile_b.rotation.y = 0.5
	var stack := _crate(); g.root.add_child(stack); stack.position = Vector3(-4.2, 0.0, 1.5); stack.rotation.y = 0.3
	var sig := _person(g.root, d.get("sp", "frog")); sig.node.position = Vector3(0, 0, 3.0); sig.node.rotation.y = PI
	g.p = {boom = boom, rope = rope, rope_n = rope_n, crate = crate, pile = pile, pile_b = pile_b, sig = sig, ph = randf_range(0, HOIST_T), last = -1}
	_clip(sig, "idle")
	X689.dress(mast, bm, g.p)

func _crate() -> Node3D:
	var n := Node3D.new()
	var sc: PackedScene = load("res://models/kit/crate_small.glb") if ResourceLoader.exists("res://models/kit/crate_small.glb") else null
	if sc:
		var m: Node3D = sc.instantiate(); n.add_child(m); m.position.y = 0.52 if not X689.ON else 0.023      # the model stands on its origin: 0.52 left it in the air
		for mi in m.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _t_hoist(g: Dictionary, p: Dictionary, dt: float) -> void:
	p.ph = fmod(p.ph + dt, HOIST_T)
	var s: float = p.ph
	# 0-3 lower at pile A, 3-4 hook on, 4-6.5 raise, 6.5-10.5 swing across, 10.5-13.5 lower at pile B, 13.5-15 let go,
	# 15-18 raise, 18-22 swing back, 22-24 wait (pile A is restocked and pile B is carted off as the loop restarts)
	var ang := PI / 2.0        # boom yaw: +PI/2 = over pile A (local -x), -PI/2 = over pile B (local +x)
	var rl := 1.2              # rope length (3.15 puts a crate on the ground)
	var carrying := false
	var step := 0
	var a_on := true
	var b_on := false
	if s < 3.0: step = 1; rl = lerpf(1.2, 3.15, ease(s / 3.0, 0.6))
	elif s < 4.0: step = 2; rl = 3.15; carrying = s > 3.5; a_on = s <= 3.5
	elif s < 6.5: step = 3; rl = lerpf(3.15, 1.2, (s - 4.0) / 2.5); carrying = true; a_on = false
	elif s < 10.5: step = 4; ang = lerpf(PI / 2, -PI / 2, smoothstep(0.0, 1.0, (s - 6.5) / 4.0)); carrying = true; a_on = false
	elif s < 13.5: step = 5; ang = -PI / 2; rl = lerpf(1.2, 3.15, smoothstep(0.0, 1.0, (s - 10.5) / 3.0)); carrying = true; a_on = false
	elif s < 15.0: step = 6; ang = -PI / 2; rl = 3.15; a_on = false; b_on = true
	elif s < 18.0: step = 7; ang = -PI / 2; rl = lerpf(3.15, 1.2, smoothstep(0.0, 1.0, (s - 15.0) / 3.0)); a_on = false; b_on = true
	elif s < 22.0: step = 8; ang = lerpf(-PI / 2, PI / 2, smoothstep(0.0, 1.0, (s - 18.0) / 4.0)); a_on = false; b_on = true
	else: step = 9; a_on = true; b_on = true
	(p.pile as Node3D).visible = a_on
	(p.pile_b as Node3D).visible = b_on and step < 9
	(p.boom as Node3D).rotation.y = ang
	var rn: Node3D = p.rope_n
	rn.rotation.x = sin(t * 1.9) * (0.05 if step == 4 else 0.015)
	(p.rope as Node3D).scale.y = rl
	var cr: Node3D = p.crate
	cr.visible = carrying
	cr.position = Vector3(0, -rl - 0.05, 0)
	X689.hang(p, rl)
	if step != p.last:
		p.last = step
		var at: Vector3 = (p.boom as Node3D).global_position
		if step == 4 or step == 8: _sfx("docks_crane_motor", at, -8.0, 60.0)
		elif step == 1: _sfx("docks_rope_creak", at + Vector3(0, -2, 0), -8.0, 40.0)
		elif step == 6: _sfx("yard_crate_land", (p.pile_b as Node3D).global_position, -9.0, 40.0)
		_clip(p.sig, "wave" if step in [1, 3, 4, 8] else "idle", 1.0)

# --- flags
func _b_flag(g: Dictionary, d: Dictionary) -> void:
	var pole := Props.pole(); g.root.add_child(pole)
	var fl := Props.flag(d.get("col", Color(0.9, 0.3, 0.25))); g.root.add_child(fl)
	fl.position = Vector3(0.68, 3.2, 0)
	g.root.rotation.y = 0.3 + g.at.x * 0.05 if not Props.F690.ON else Props.F690.yaw()
	g.tick = false

# --- the sky ferry: arrives, moors beside the pier, a gangplank drops, people swap, it leaves again
const FERRY_T := 92.0
func _b_ferry(g: Dictionary, d: Dictionary) -> void:
	var ship := Node3D.new(); g.root.add_child(ship)
	var sc: PackedScene = load("res://models/dockskit/dk_blimp.glb") if ResourceLoader.exists("res://models/dockskit/dk_blimp.glb") else null
	if sc == null: g.failed = true
	else:
		var hull: Node3D = sc.instantiate(); ship.add_child(hull); preload("res://scripts/level/stall584/stall584.gd").fit(hull, "dk_blimp")
		for mi in hull.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plank := Props.plank(); g.root.add_child(plank); plank.visible = false
	var rail := Node3D.new(); ship.add_child(rail)
	var people := []
	for i in 4:
		var pe := _person(g.root, ["frog", "goat", "bird", "mole"][i])
		pe.node.visible = false
		people.append(pe)
	g.p = {ship = ship, plank = plank, people = people, ph = 20.0, last = 0, hh = 2.6}
	_clip(people[0], "run"); 
	g.tick = true

func _t_ferry(g: Dictionary, p: Dictionary, calm: bool, dt: float) -> void:
	p.ph = fmod(p.ph + dt, FERRY_T)
	var s: float = p.ph
	var ship: Node3D = p.ship
	var moor := Vector3(0, 3.2, 11.5)
	var arrive := 16.0; var stay := 30.0; var leave := 16.0
	var pos := Vector3(0, -200, 0)
	var vis := true
	if s < arrive:
		var u := s / arrive
		pos = Vector3(-95, 22.0, 75.0).lerp(moor, smoothstep(0.0, 1.0, u)) 
		ship.rotation.y = lerp_angle(atan2(moor.x - (-95.0), moor.z - 75.0), PI / 2, smoothstep(0.55, 1.0, u))
	elif s < arrive + stay:
		pos = moor + Vector3(0, sin(t * 1.3) * 0.12, sin(t * 0.9) * 0.1)
		ship.rotation.y = PI / 2 + sin(t * 0.7) * 0.01
	elif s < arrive + stay + leave:
		var u := (s - arrive - stay) / leave
		pos = moor.lerp(Vector3(105, 20.0, 85.0), u * u)
		ship.rotation.y = lerp_angle(PI / 2, atan2(105.0 - moor.x, 85.0 - moor.z), smoothstep(0.0, 0.4, u))
	else: vis = false
	ship.visible = vis
	ship.position = pos
	if _debug and fmod(t, 5.0) < dt: print("[life43] ferry s=%.1f ship %s visible %s" % [s, ship.global_position, vis])
	ship.rotation.z = sin(t * 0.8) * 0.02
	# phase events
	var ph := 0
	if s < arrive: ph = 1
	elif s < arrive + 3.0: ph = 2          # settling
	elif s < arrive + stay - 3.0: ph = 3   # gangplank out, people swap
	elif s < arrive + stay + leave: ph = 4
	if ph != p.last:
		p.last = ph
		var at: Vector3 = g.root.global_position + Vector3(0, 6, 8)
		if ph == 1: _sfx("docks_ship_horn", at, -3.0, 160.0)
		elif ph == 3: _sfx("docks_rope_creak", g.root.global_position + Vector3(0, 1, 4), -5.0, 50.0)
		elif ph == 4 and s > arrive + stay - 3.0: _sfx("docks_ship_horn", at, -2.0, 160.0)
	var plank: Node3D = p.plank
	var out := ph == 3
	plank.visible = out
	if out:
		var u := clampf((s - arrive - 3.0) / 3.0, 0.0, 1.0)
		var from := Vector3(0, 0.12, 5.5); var to := Vector3(0, 0.9, moor.z - 2.2)
		var len := from.distance_to(to)
		plank.position = from.lerp(to, 0.5)
		plank.look_at_from_position(plank.position, to, Vector3.UP)
		plank.scale = Vector3(1, 1, len * u + 0.01)
		plank.position = from.lerp(from.lerp(to, u), 0.5) + Vector3(0, 0.0, 0)
	# people: 0 and 1 step off and walk onto the pier, 2 and 3 walk on (the clock is the phase time)
	var people: Array = p.people
	var fast := not calm
	var t0 := arrive + 6.0
	for i in 4:
		var pe: Dictionary = people[i]
		var node: Node3D = pe.node
		var st: float = (s - t0 - (i % 2) * 2.8) / (5.5 if not fast else 3.2)
		var off_ship: bool = i < 2
		var vis_p: bool = ph == 3 and st >= 0.0 and st <= 1.0
		node.visible = vis_p
		if not vis_p: continue
		var a := Vector3(0, 0.1, 5.5); var b := Vector3(0, 0.9, moor.z - 2.2)
		var lo := Vector3(0.5 * (1 if i % 2 == 0 else -1), 0.1, 2.2)
		var from2 := b if off_ship else lo
		var to2 := lo if off_ship else b
		# the stretch along the plank, then a step or two ashore; the pier side is where they appear / vanish
		var q := from2.lerp(to2, st)
		if off_ship: q = b.lerp(a, minf(st * 1.5, 1.0)).lerp(lo, maxf(0.0, (st - 0.65) / 0.35))
		else: q = lo.lerp(a, minf(st * 1.5, 1.0)).lerp(b, maxf(0.0, (st - 0.35) / 0.65)) if st > 0.35 else lo.lerp(a, st / 0.35)
		node.position = q
		var dir := (to2 - from2); node.rotation.y = atan2(dir.x, dir.z)
		var sc := 1.0
		if st < 0.1: sc = st / 0.1
		elif st > 0.9: sc = (1.0 - st) / 0.1
		node.scale = Vector3.ONE * maxf(sc, 0.01)
		_clip(pe, "run" if fast else "sneak", 1.0 if fast else 0.8)

# ------------------------------------------------------------------ sound
func _stream(n: String) -> AudioStream:
	if _sfx_cache.has(n): return _sfx_cache[n]
	var s: AudioStream = null
	for ext in ["ogg", "mp3"]:
		var p := "res://audio/sfx/%s.%s" % [n, ext]
		if ResourceLoader.exists(p): s = load(p); break
	_sfx_cache[n] = s
	return s

## one-shot positional sound through a small pool of players (no node churn)
func _sfx(n: String, pos: Vector3, db: float, max_d: float) -> void:
	if _player_pos().distance_to(pos) > max_d: return
	var s := _stream(n)
	if s == null: return
	if _sfx_players.is_empty():
		for i in 6:
			var ap := AudioStreamPlayer3D.new(); ap.bus = "World"; ap.unit_size = 10.0
			add_child(ap); _sfx_players.append(ap)
	var ap: AudioStreamPlayer3D = _sfx_players[_sfx_i % _sfx_players.size()]
	_sfx_i += 1
	ap.stream = s; ap.volume_db = db; ap.max_distance = max_d; ap.pitch_scale = randf_range(0.96, 1.05)
	ap.global_position = pos
	ap.play()
