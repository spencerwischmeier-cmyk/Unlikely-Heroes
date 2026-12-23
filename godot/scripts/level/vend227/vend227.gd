extends Node
## vend227 (H34, `--no-vend227` = off): market vendors at work. The stall vendors of the Market Terrace and Spice Bazaar (life48's
## "stall" people: the mole at the fruit stall, the goat at the spice stall, the frog at the cloth stall) and the Dock Plaza cart
## keeper (life43's "vendor" spot) stood still behind their counters, only waving when Vesk passed. Now each runs a small work loop
## with the clips and props it already has (no new lines, props or animations). It runs once their stall is open again: the market
## area freed (liberation.gd) or the city calm; while the market still panics they stay as they were. The loop:
##   WIPE     wipes the counter: arms out over it (the carry clip), working slowly from one end of the counter to the other
##   ARRANGE  arranges the goods: steps along the counter, looks down at it, reaches (carry), steps back
##   REST     stands easy, looks about (idle / look), the odd glance at the lane
##   WAVE     a passer-by walking past in front (a crowd citizen within ~6 m) gets a quick wave, turning to them
##   CALL     now and then calls out over the lane (the shout clip) with a clink from the stall (the existing mk_stall sounds);
##            in a freed area a mole vendor may say the existing "Shop's open again!" line, inside voice176's citizen budget
##            and never twice within two minutes.
## What already happens still wins: life48's own greeting when Vesk walks up, ducking (cower) when a bot is near, cheering after a
## fight, life77's holds (greetings, celebrations), notice195's reactions; during a fight nearby or while the city panics at the
## plaza cart (life43's own calm check) they stop working. Movement is a small offset (under 0.5 m along the counter) added as a
## delta, so life77's flinch offsets still add up. Vendors carry `vend227` (node meta and record key) so other passes (idle223's
## idle variety) can leave them to this one.
## Cost: a handful of vendors, one small step each per frame while Vesk is within ACT m; passers-by looked up 2 times a second.
## Flags: --no-vend227 (off), --vend227-log (prints the loop states), --vend227-test (headless check), --vend227-shots=<prefix>
## (frames; add --vend227-still for the before frames: vendors found but the loop never runs).

const Life77 := preload("res://scripts/level/life77/life77.gd")
const D105 := preload("res://scripts/level/docks105/fight_clear.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const R234 := preload("res://scripts/level/return234/return234.gd")   # return234: counters open staggered after a live liberation
const ACT := 45.0
const SCARE_R := 14.0
const PASS_R := 6.0
const WAVE_CD := 22.0
const CALL_GAP := [40.0, 75.0]     # per vendor
const CALL_ALL := 25.0             # between any two calls
const VOICE_CD := 120.0
const STALL_SFX := ["mk_stall_1", "mk_stall_2", "mk_stall_3", "mk_stall_4"]

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-vend227")

var log_on := OS.get_cmdline_user_args().has("--vend227-log")
var vendors: Array = []           # { src: "l48"|"l43", it (life48 record) | g (life43 group), n: Node3D, ... loop state }
var stats := {wipe = 0, arrange = 0, rest = 0, wave = 0, call = 0, voice = 0, paused = 0}
var t := 0.0
var _scan_t := 0.0
var _pass_t := 0.0
var _call_all := 0.0
var _bots: Array = []
var _bot_t := 0.0
var rng := RandomNumberGenerator.new()
var _sfx: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D

func _ready() -> void:
	rng.randomize()
	process_priority = -5            # before life48 / life43 read the base clip and facing

func _process(dt: float) -> void:
	t += dt
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 1.0
		_scan()
	var pl: Node3D = Game.player
	if pl == null or vendors.is_empty(): return
	var pp := pl.global_position
	_bot_t -= dt
	if _bot_t <= 0.0:
		_bot_t = 0.4
		_bots.clear()
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead"): _bots.append((b as Node3D).global_position)
	_pass_t -= dt
	var look_pass := _pass_t <= 0.0
	if look_pass: _pass_t = 0.5
	_call_all -= dt
	var fight := D105.fighting() and _bots_near(pp, 40.0)
	for v in vendors:
		if not is_instance_valid(v.n): continue
		var d: float = (v.n as Node3D).global_position.distance_to(pp)
		if d > ACT: continue
		_step(v, dt, pp, d, fight, look_pass)

# ------------------------------------------------------------------ finding the vendors (cheap: a few nodes, once a second)
func _scan() -> void:
	var L = Game.level
	if L == null: return
	var l48 := L.get_node_or_null("Life48")
	if l48 != null and l48.get("items") != null:
		for it in l48.items:
			if it.get("k", "") != "person" or it.get("kind", "") != "stall" or it.has("vend227"): continue
			if not is_instance_valid(it.n): continue
			it.vend227 = true
			(it.n as Node3D).set_meta(&"vend227", true)
			vendors.append(_rec("l48", it.n, it.yaw, it))
			if log_on: print("[vend227] life48 stall vendor at ", (it.pos as Vector3).snapped(Vector3(.1, .1, .1)))
	var l43 := L.get_node_or_null("Life43")
	if l43 != null and l43.get("groups") != null:
		for g in l43.groups:
			if String(g.d.get("k", "")) != "vendor": continue
			var live: bool = g.root != null and is_instance_valid(g.root) and (g.p as Dictionary).has("who")
			var have := -1
			for i in vendors.size(): if vendors[i].src == "l43" and vendors[i].g == g: have = i
			if live and have < 0:
				var w: Dictionary = g.p.who
				if not is_instance_valid(w.node): continue
				w.vend227 = true
				(w.node as Node3D).set_meta(&"vend227", true)
				var r := _rec("l43", w.node, (w.node as Node3D).rotation.y, w)
				r.g = g; r.life = l43
				vendors.append(r)
				if log_on: print("[vend227] life43 cart vendor at ", (g.root as Node3D).global_position.snapped(Vector3(.1, .1, .1)))
			elif not live and have >= 0:
				vendors.remove_at(have)      # the spot was freed (Vesk went far): it is built again later

func _rec(src: String, n: Node3D, yaw: float, rec: Dictionary) -> Dictionary:
	return { src = src, n = n, yaw0 = yaw, yaw_w = n.global_rotation.y, rec = rec, g = null, life = null, st = "rest", st_t = rng.randf_range(1.0, 4.0), x = 0.0, x_to = 0.0,
		off = Vector3.ZERO, face = 0.0, clip = "idle", wave_cd = rng.randf_range(4.0, 10.0), call_t = rng.randf_range(10.0, 30.0),
		voice_t = 0.0, sp = _species(n, rec), work = false, n_states = 0 }

## life43 records carry their species; life48's are known through life77's tag on the node
func _species(n: Node3D, rec: Dictionary) -> String:
	if rec.has("sp"): return String(rec.sp)
	if n.has_meta("c77"): return String((n.get_meta("c77") as Dictionary).get("sp", ""))
	return ""

# ------------------------------------------------------------------ the loop
func _step(v: Dictionary, dt: float, pp: Vector3, d: float, fight: bool, look_pass: bool) -> void:
	var n: Node3D = v.n
	var at := n.global_position
	var busy := _busy(v, pp, d, fight)
	v.wave_cd -= dt
	v.call_t -= dt
	if busy:
		if v.work: stats.paused += 1
		v.work = false
		v.x_to = 0.0
		_offset(v, dt)          # drift back to the spot
		_release(v)
		return
	v.work = true
	v.st_t -= dt
	if preload("res://scripts/level/life495/life495.gd").vend(self, v, dt): return      # life495: serving the browser at the counter
	if look_pass and v.st != "wave" and v.st != "call" and v.wave_cd <= 0.0:
		var who := _passer(at, float(v.yaw_w))
		if who != Vector3.INF:
			_enter(v, "wave", 1.7)
			v.face = clampf(angle_difference(float(v.yaw_w), atan2(who.x - at.x, who.z - at.z)), -1.4, 1.4)
			v.wave_cd = WAVE_CD + rng.randf() * 10.0
	if v.st != "wave" and v.st != "call" and v.call_t <= 0.0 and _call_all <= 0.0 and d < 26.0:
		_enter(v, "call", 1.5)
		_call(v, at)
	if v.st_t <= 0.0: _next(v)
	match v.st:
		"wipe":
			v.clip = "carry"
			# work along the counter and back (slowly), facing it
			v.x_to = sin(t * 0.55 + float(v.yaw0) * 3.0) * 0.38
			v.face = sin(t * 1.7) * 0.12
		"arrange":
			v.clip = "look" if fmod(v.st_t, 2.2) > 1.1 else "carry"
			v.face = 0.0
		"rest":
			v.clip = "idle" if fmod(t + float(v.yaw0), 7.0) < 4.5 else "look"
			v.x_to = move_toward(v.x_to, 0.0, dt * 0.2)
		"wave":
			v.clip = "wave"
		"call":
			v.clip = "shout"
			v.face = 0.0
	_offset(v, dt)
	_apply(v, dt)

## something else owns this vendor right now
var _still := OS.get_cmdline_user_args().has("--vend227-still")      # dev: the "before" frames (the loop never runs)
func _busy(v: Dictionary, pp: Vector3, d: float, fight: bool) -> bool:
	if fight or _still: return true
	var at := (v.n as Node3D).global_position
	if _bots_near(at, SCARE_R): return true
	if d < 4.0: return true                                # Vesk at the counter: life48 greets / looks, life134 steps aside
	if v.src == "l48":
		var it: Dictionary = v.rec
		if t >= float(v.get("open_t", 0.0)):
			v.open_t = t + 2.0
			v.open = _freed(at) or _calm()
		if not v.open: return true                         # the market still panics (stalls knocked over): no counter to work
		if Life77.held(it) or String(it.get("cheer", "")) != "" or float(it.get("greet", 0.0)) > 0.0: return true
	else:
		var g: Dictionary = v.g
		if g == null or g.root == null or not bool(g.get("built_calm", false)): return true
		if float(v.rec.get("h77", 0.0)) > Life77.now(): return true
	return false

func _next(v: Dictionary) -> void:
	var r := rng.randf()
	if v.st == "rest": _enter(v, "wipe" if r < 0.55 else "arrange", rng.randf_range(4.0, 7.0))
	else: _enter(v, "rest" if r < 0.6 else ("arrange" if v.st == "wipe" else "wipe"), rng.randf_range(2.5, 5.0))
	if v.st == "arrange": v.x_to = rng.randf_range(-0.42, 0.42)

func _enter(v: Dictionary, st: String, dur: float) -> void:
	v.st = st; v.st_t = dur; v.n_states += 1
	stats[st] += 1
	if log_on: print("[vend227] %s %s %.1f s" % [v.src, st, dur])

## the small walk along the counter, as a delta (life77's flinch offsets keep adding on top)
func _offset(v: Dictionary, dt: float) -> void:
	v.x = move_toward(v.x, v.x_to, dt * 0.35)
	var yaw: float = v.yaw0                           # (in the parent's space, as the node's position is)
	var side := Vector3(cos(yaw), 0, -sin(yaw))         # the vendor's own left/right
	var want: Vector3 = side * float(v.x)
	if v.src == "l43" and preload("res://scripts/level/g652/g652.gd").ON:           # g652: clear of the cart, and up to it to work on the counter
		v.z = move_toward(float(v.get("z", -0.2)), -0.08 if v.work and v.st in ["wipe", "arrange"] else -0.2, dt * 0.35)
		want += Vector3(sin(yaw), 0, cos(yaw)) * float(v.z)
	var n: Node3D = v.n
	n.position += want - (v.off as Vector3)
	v.off = want

func _apply(v: Dictionary, dt: float) -> void:
	if v.src == "l48":
		var it: Dictionary = v.rec
		it.base = v.clip
		it.yaw = float(v.yaw0) + float(v.face)              # life48 eases its facing toward it.yaw
	else:
		var w: Dictionary = v.rec
		w.t = 1.0                                        # life43's own idle/wave pick waits while the loop runs
		v.life._clip(w, v.clip)
		var n: Node3D = v.n
		n.rotation.y = lerp_angle(n.rotation.y, float(v.yaw0) + float(v.face), 1.0 - exp(-4.0 * dt))

## hand the vendor back as it was (base clip idle, facing the counter)
func _release(v: Dictionary) -> void:
	if v.src == "l48":
		var it: Dictionary = v.rec
		it.base = "idle"; it.yaw = v.yaw0
	else:
		var n: Node3D = v.n
		n.rotation.y = lerp_angle(n.rotation.y, float(v.yaw0), 0.1)
	if v.st == "wave" or v.st == "call": v.st = "rest"; v.st_t = 2.0

func _bots_near(p: Vector3, r: float) -> bool:
	for b in _bots:
		if (b as Vector3).distance_to(p) < r: return true
	return false

## a citizen walking past in front of the counter (crowd people or anyone in the ambient groups), or INF
func _passer(at: Vector3, yaw: float) -> Vector3:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var cr := Game.level.get_node_or_null("Crowd") if Game.level else null
	if cr != null and cr.get("people") != null:
		for p in cr.people:
			if p.state != "walk" or not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
			var q: Vector3 = p.pos
			var dv := q - at; dv.y = 0.0
			var dl := dv.length()
			if dl < 1.5 or dl > PASS_R or absf(q.y - at.y) > 1.5: continue
			if dv.dot(fwd) / dl > 0.3: return q
	return Vector3.INF

# ------------------------------------------------------------------ calling out
func _call(v: Dictionary, at: Vector3) -> void:
	v.call_t = rng.randf_range(CALL_GAP[0], CALL_GAP[1])
	_call_all = CALL_ALL
	if _sfx == null:
		_sfx = AudioStreamPlayer3D.new(); _sfx.bus = "World"; _sfx.unit_size = 6.0; _sfx.max_distance = 30.0
		add_child(_sfx)
	var id: String = STALL_SFX[rng.randi() % STALL_SFX.size()]
	var path := "res://audio/sfx/%s.ogg" % id
	if ResourceLoader.exists(path):
		_sfx.stream = load(path); _sfx.volume_db = -9.0; _sfx.pitch_scale = rng.randf_range(0.95, 1.05)
		_sfx.global_position = at + Vector3(0, 1.0, 0) + Vector3(sin(float(v.yaw_w)), 0, cos(float(v.yaw_w))) * 0.7
		_sfx.play()
	# the one existing vendor line: a mole shopkeeper in a freed area
	if v.sp != "mole" or t < float(v.voice_t) or not _freed(at): return
	var vid := "lib_mole_thanks_1"
	if not ResourceLoader.exists(Snd.vpath(vid)) or not preload("res://scripts/level/l858/l858.gd").rested(vid): return     # l858: not when it was just heard
	var st: AudioStream = load(Snd.vpath(vid))
	if not V176.world_ok("citizen", minf(st.get_length(), 3.0)): return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new(); _voice.bus = "World"; _voice.unit_size = 7.0; _voice.max_distance = 36.0
		_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(_voice)
	if _voice.playing: return
	_voice.stream = st; _voice.volume_db = -5.0; _voice.pitch_scale = rng.randf_range(0.97, 1.04)
	_voice.global_position = at + Vector3(0, 1.4, 0)
	_voice.play()
	v.voice_t = t + VOICE_CD; preload("res://scripts/level/l858/l858.gd").said(vid)
	if load("res://scripts/level/l1082/l1082.gd").ON: preload("res://scripts/level/l978/l978.gd").spoke(_voice, vid)     # l1082: the others know
	stats.voice += 1
	var pl: Node3D = Game.player
	var txt: String = Snd.subtitle(vid) if Snd.has_method("subtitle") else ""
	if txt != "" and pl and preload("res://scripts/level/a11y500/a11y500.gd").heard(_voice, pl.global_position.distance_to(_voice.global_position), -5.0): Snd.line_started.emit(vid, "shopkeeper", txt)   # a11y500: was < 12 m

## the city has calmed down (the Crane Bot is down), as life43 / panic.gd see it
func _calm() -> bool:
	var pn := Game.level.get_node_or_null("Panic") if Game.level else null
	return pn == null or not (pn as Node3D).visible or bool(pn.get("calm"))

func _freed(at: Vector3) -> bool:
	var lib := Game.main.get_node_or_null("Liberation") if Game.main else null
	if lib == null or not lib.has_method("area_at") or not lib.has_method("is_liberated"): return false
	var a: String = lib.area_at(at)
	return a != "" and lib.is_liberated(a) and R234.open_ok(a, int(at.x * 13.0 + at.z * 7.0))
