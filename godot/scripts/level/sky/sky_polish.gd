extends Node3D
## The live half of the Dodger launch / Wind Turbines / Signal Mast polish (built by
## scripts/level/areas/x_sky_polish.gd, which has the overview and the flags). Checks run ~10 times a second:
##   - finds, each remembered in the save; a payout and its lines wait for a quiet moment (no cutscene, nobody
##     talking, no story fight, and in the turbines / mast jobs no bot within 25 m):
##       junk:crash_board  the "days since Dodger crashed" tally board by the launch crank (after the launch,
##                         wrench it: the tally wipes to a big chalk zero)
##       docks:cards       the turbine crew's card game, abandoned mid-hand on Pier B (walk up to it)
##       mast:radio        the dish deck's request-line radio (wrench it: the station changes every time; the
##                         first time Dodger rates the tune and the tip mug spills)
##   - life: a gull dozes on each turbine breaker box and flaps off when Vesk comes close or the breaker is thrown
## Lines are voiced (audio/voice/skp_*, art/voice_sky_polish.py, script.json "sky_polish"); a missing file shows as a
## subtitle with a chirp (junk_opening.gd say()). Props are built once; wobbles animate only while they move.

const Teach := preload("res://scripts/systems/teach.gd")
const G552 := preload("res://scripts/level/gag552/gag552.gd")
const Junk := preload("res://scripts/level/junkyard/junk_opening.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")
const Yard := preload("res://scripts/level/yard/yard_polish.gd")

var board_at := Vector3.INF
var board_yaw := 0.0
var cards_at := Vector3.INF
var cards_yaw := 0.0
var radio_at := Vector3.INF
var radio_yaw := 0.0
var gulls: Array = []               # [position, yaw] of the perched gulls (turbine breaker boxes)

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const KEY_BOARD := "junk:crash_board"
const KEY_CARDS := "docks:cards"
const KEY_RADIO := "mast:radio"
const STATIONS := ["mast_radio", "junkyard_radio", "cutscenes_radio_crackle"]

var _tick := 0.0
var _pending: Array = []            # [key, Callable]: payoffs waiting for a quiet moment
var _board: Node3D
var _tally: Node3D
var _zero: Node3D
var _cards_done := false
var _cards: Node3D
var _radio_n := 0
var _birds: Array = []              # { node, wing_l, wing_r, t (-1 perched), vel }
var _bird_anim := false
var _log := OS.get_cmdline_user_args().has("--sky-polish-log")
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if board_at != Vector3.INF: _make_board()
	if cards_at != Vector3.INF: _make_cards()
	if radio_at != Vector3.INF: _make_radio()
	_cards_done = cards_at == Vector3.INF or _data().get(KEY_CARDS, false)
	for g in gulls: _make_gull(g[0], g[1])
	if not _birds.is_empty(): Game.zone_entered.connect(_on_zone)
	F1011.add(self)
	if OS.get_cmdline_user_args().has("--sky-polish-test"): _self_test.call_deferred()

## f1011: Continue has read the save
func reload_from_save() -> void:
	if F1011.taken(KEY_CARDS): _cards_done = true
	if F1011.taken(KEY_BOARD) and is_instance_valid(_tally): _tally.visible = false; _zero.visible = true

static func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

## no cutscene, nobody talking, no story fight; in a switch job (turbines, mast) no bot close by either
static func _quiet() -> bool:
	if Game.input_locked or Teach.hard_fight() or Snd.talking(): return false
	var st = Game.story
	if st and st.active and Game.player:
		for b in st.alive:
			if is_instance_valid(b) and not b.dead and b.global_position.distance_to(Game.player.global_position) < 25.0: return false
	return true

func _say(who: String, text: String, id: String) -> void:
	Junk.say(who, text, id)

func _plog(s: String) -> void:
	if _log: print("[sky-polish] t=%.1f %s" % [_t, s])

## `--sky-polish-test` (headless, with --no-bots): visits each find in turn and prints what it paid and saved
func _self_test() -> void:
	Snd.line_started.connect(func(id, who, txt): print("[skp-test] line %s %s: %s" % [id, who, txt]))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	var pl: Node3D = Game.player
	Game.complete("dodger_launch")      # the board only takes the chalk once Dodger is flying
	for c in get_children():
		if not (c is Yard.Whack): continue
		var w: Yard.Whack = c
		var n0: int = Game.nuts()
		pl.global_position = w.global_position + Vector3(0, 0.2, 0) + w.global_transform.basis.z * 1.6; pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
		for i in w.need: w.damage(1.0, w.center(), Vector3.FORWARD); await get_tree().create_timer(0.4).timeout
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
		print("[skp-test] %s: wallet %d -> %d, keys %s" % [w.key, n0, Game.nuts(), _keys()])
	if _cards:
		var n0: int = Game.nuts()
		pl.global_position = _cards.global_position + _cards.global_transform.basis.z * 2.2 + Vector3(0, 0.2, 0); pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
		print("[skp-test] cards: wallet %d -> %d, keys %s" % [n0, Game.nuts(), _keys()])
	for b in _birds:      # each gull stands on open floor (the first thing a ray from above meets is the deck it is on)
		var g: Vector3 = (b.node as Node3D).global_position
		var q := PhysicsRayQueryParameters3D.create(g + Vector3(0, 4.0, 0), g - Vector3(0, 1.0, 0)); q.collision_mask = 1
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		print("[skp-test] gull at %s: floor %s" % [g.snapped(Vector3(0.1, 0.1, 0.1)), "none" if h.is_empty() else "%.2f" % h.position.y])
	var flown := 0
	if not _birds.is_empty():
		var b: Dictionary = _birds[0]
		pl.global_position = (b.node as Node3D).global_position + Vector3(1.5, -0.6, 0); pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
		for x in _birds: if x.t >= 0.0: flown += 1
	print("[skp-test] gulls %d, flown %d" % [_birds.size(), flown])
	var left := [KEY_BOARD, KEY_CARDS, KEY_RADIO].filter(func(k): return not _keys().has(k))      # t859: a verdict, not only a log
	print("[skp-test] %s" % ("ALL PASS: every find paid" if left.is_empty() else "FAIL: never paid %s" % [left]))
	get_tree().quit(0 if left.is_empty() else 1)

func _keys() -> Array:
	var out := []
	for k in [KEY_BOARD, KEY_CARDS, KEY_RADIO]: if _data().get(k, false): out.append(k)
	return out

# ---------------------------------------------------------------- the loop
func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null: return
	_t += dt
	if _bird_anim: _birds_tick(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1
	if not _pending.is_empty() and _quiet():
		var job: Array = _pending.pop_front()
		_data()[job[0]] = true
		_plog("pay " + str(job[0]))
		(job[1] as Callable).call()
	var p := pl.global_position
	if not _cards_done and _cards and p.distance_to(_cards.global_position) < 3.2 and _quiet():
		_cards_done = true
		_find_cards()
	for b in _birds:
		if b.t < 0.0 and p.distance_to((b.node as Node3D).global_position) < 4.5: _flush(b)

## a payoff: now if it is quiet, else when it is
func _pay(key: String, f: Callable) -> void:
	if _paid(key): return
	if _quiet(): _data()[key] = true; f.call()
	else: _pending.append([key, f])

func _paid(key: String) -> bool:
	if _data().get(key, false): return true
	for j in _pending: if j[0] == key: return true
	return false

func _whack(at: Vector3, yaw: float, size: Vector3, key: String, f: Callable) -> Yard.Whack:
	var w := Yard.Whack.new(); w.size = size; w.key = key; w.on_hit = f
	w.body = Node3D.new(); w.add_child(w.body)
	add_child(w); w.global_position = at; w.rotation.y = yaw
	return w

# ---------------------------------------------------------------- junkyard: the crash board
## A chalkboard on two legs: "days since Dodger crashed", kept in tally marks (no words: the marks say it)
func _make_board() -> void:
	var w := _whack(board_at, board_yaw, Vector3(1.5, 1.9, 0.4), KEY_BOARD, _board_hit)
	var b := w.body
	_board = b
	for s in [-0.62, 0.62]: K.bx(b, Vector3(s, 0.8, -0.06), Vector3(0.08, 1.6, 0.08), "rust")      # legs
	K.bx(b, Vector3(0, 1.35, 0), Vector3(1.4, 0.95, 0.06), "dark")                                 # the slate
	K.bx(b, Vector3(0, 1.85, 0.0), Vector3(1.5, 0.08, 0.1), "rust")                                # frame
	K.bx(b, Vector3(0, 0.85, 0.06), Vector3(1.5, 0.06, 0.14), "rust")                              # chalk ledge
	K.bx(b, Vector3(0.4, 0.9, 0.08), Vector3(0.14, 0.04, 0.04), "cream")                           # a stub of chalk
	# a little Dodger doodle top left: a circle head (eye left blank) and a rotor bar
	K.cy(b, Vector3(-0.45, 1.6, 0.035), 0.12, 0.01, "cream", Vector3(PI / 2, 0, 0), 12)
	K.bx(b, Vector3(-0.45, 1.76, 0.035), Vector3(0.34, 0.025, 0.01), "cream")
	G552.board(b)
	_tally = Node3D.new(); b.add_child(_tally)
	for g in 3:            # three groups of five: four strokes and the slash
		for k in 4: K.bx(_tally, Vector3(-0.15 + g * 0.34 + k * 0.055, 1.22, 0.035), Vector3(0.025, 0.24, 0.01), "cream")
		K.bx(_tally, Vector3(-0.07 + g * 0.34, 1.22, 0.036), Vector3(0.3, 0.025, 0.01), "cream", false, Vector3(0, 0, 0.7))
	_zero = Node3D.new(); b.add_child(_zero)
	var z := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.17; tm.outer_radius = 0.22; tm.rings = 18; tm.ring_segments = 4
	z.mesh = tm; z.material_override = K.mat("cream"); z.rotation.x = PI / 2; z.scale = Vector3(0.8, 1, 1.25); z.position = Vector3(0.15, 1.3, 0.04)
	_zero.add_child(z)
	var spent: bool = _data().get(KEY_BOARD, false)
	_tally.visible = not spent; _zero.visible = spent
	w.need = 1

func _board_hit(w: Yard.Whack, _n: int) -> void:
	Snd.at("job_card_hit" if Snd.has_sound("job_card_hit") else "melee_hit", w.center(), -8, 0.1, 0.0)
	FX.sparks(w.center() + Vector3(0, 0.2, 0.1), Color(0.95, 0.95, 0.9), 6, 2.0)     # a puff of chalk dust
	if _paid(KEY_BOARD) or not Game.is_complete("dodger_launch"): return
	_pay(KEY_BOARD, func():
		_tally.visible = false; _zero.visible = true
		FX.sparks(w.center() + Vector3(0, 0.3, 0.1), Color(1, 1, 1), 14, 2.5)
		_say("dodger", "Days since last crash: zero! New record. Wait.", "skp_board_1")
		_say("vesk", "Frame it.", "skp_board_2")
		if Game.combat: Game.combat.drop_nuts(w.center() + Vector3(0, 0.2, 0.3), 6)
		Game.hud.toast_small("CRASH BOARD RESET", Color(1.0, 0.85, 0.45)))

# ---------------------------------------------------------------- Pier B: the turbine crew's card game
func _make_cards() -> void:
	_cards = K.node(self, Vector3.ZERO, 0.0, "CrewCards")
	_cards.global_position = cards_at; _cards.rotation.y = cards_yaw
	var r := _cards
	K.bx(r, Vector3(0, 0.38, 0), Vector3(1.1, 0.76, 0.8), "rust", true)          # a cable drum on end, for a table
	K.bx(r, Vector3(0, 0.78, 0), Vector3(1.3, 0.05, 1.0), "deck")                  # the top board
	for s in [Vector3(-1.0, 0, 0.1), Vector3(0.95, 0, -0.2), Vector3(0.1, 0, 0.9)]:  # three crate stools
		K.bx(r, s + Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5), "yellow_obj", true)
	# the hands, face down where each player was sitting, and the pot in the middle
	for c in [[Vector3(-0.42, 0.81, 0.05), 0.3], [Vector3(0.4, 0.81, -0.12), -0.4], [Vector3(0.05, 0.81, 0.32), 1.4]]:
		for k in 3: K.bx(r, c[0] + Vector3(k * 0.03, k * 0.004, k * 0.02), Vector3(0.12, 0.005, 0.17), "red", false, Vector3(0, c[1] + k * 0.2, 0))
	K.bx(r, Vector3(0.12, 0.812, -0.32), Vector3(0.12, 0.005, 0.17), "cream", false, Vector3(0, 0.5, 0))   # one card turned up
	K.cy(r, Vector3(0.0, 0.86, 0.0), 0.11, 0.1, "brass", Vector3.ZERO, 10)         # the pot tin
	K.cy(r, Vector3(-0.5, 0.92, -0.3), 0.06, 0.24, "steel", Vector3.ZERO, 8)       # a thermos
	K.cy(r, Vector3(0.5, 0.84, 0.3), 0.05, 0.08, "cream", Vector3.ZERO, 8)         # a mug, gone cold
	G552.cards(r)

func _find_cards() -> void:
	_pay(KEY_CARDS, func():
		var c := _cards.global_position + Vector3(0, 1.0, 0)
		Snd.at("coin_burst" if Snd.has_sound("coin_burst") else "sprocket_burst", c, -6, 0.1, 0.0)
		_say("dodger", "The turbine crew's card game. They walked off mid-hand!", "skp_cards_1")
		_say("vesk", "Four aces in that one. Somebody was cheating anyway.", "skp_cards_2")
		if Game.combat: Game.combat.drop_nuts(c, 9)
		Game.hud.toast_small("THE POT IS YOURS", Color(1.0, 0.85, 0.45)))

# ---------------------------------------------------------------- the dish deck: the request-line radio
func _make_radio() -> void:
	var w := _whack(radio_at, radio_yaw, Vector3(0.8, 1.2, 0.5), KEY_RADIO, _radio_hit)
	var b := w.body
	K.bx(b, Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.45), "yellow_obj")           # a crate for a stand
	K.bx(b, Vector3(0, 0.85, 0), Vector3(0.66, 0.42, 0.3), "red")                 # the set
	K.cy(b, Vector3(-0.15, 0.85, 0.155), 0.13, 0.02, "dark", Vector3(PI / 2, 0, 0), 14)   # speaker grille
	K.cy(b, Vector3(0.18, 0.92, 0.155), 0.05, 0.03, "cream", Vector3(PI / 2, 0, 0), 10)   # tuning dial
	K.bx(b, Vector3(0.18, 0.76, 0.16), Vector3(0.18, 0.05, 0.01), "glow_amber")   # the band window
	K.bx(b, Vector3(0, 1.08, 0), Vector3(0.36, 0.04, 0.04), "dark")               # handle
	K.beam(b, Vector3(0.25, 1.05, -0.05), Vector3(0.45, 1.65, -0.1), 0.015, "steel")   # whip aerial
	K.cy(b, Vector3(-0.25, 1.1, 0.0), 0.06, 0.12, "cream", Vector3.ZERO, 8)       # the tip mug
	G552.radio(b)
	w.need = 1

func _radio_hit(w: Yard.Whack, _n: int) -> void:
	# every hit retunes: a burst of crackle, then a snatch of whatever the next station plays
	var c := w.center() + Vector3(0, 0.3, 0)
	Snd.at("cutscenes_radio_crackle" if Snd.has_sound("cutscenes_radio_crackle") else "melee_hit", c, -10, 0.1, 0.0)
	_radio_n += 1
	var s: String = STATIONS[_radio_n % STATIONS.size()]
	if Snd.has_sound(s): get_tree().create_timer(0.35, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(Snd.at.bind(s, c, -9, 0.0, 0.0))   # fix165: no captured node
	if _paid(KEY_RADIO): return
	_pay(KEY_RADIO, func():
		_say("dodger", "Request line! Smooth sky jazz. Four out of ten.", "skp_radio_1")
		_say("vesk", "Leave it on. Beats Grudd.", "skp_radio_2")
		if Game.combat: Game.combat.drop_nuts(w.center() + Vector3(-0.2, 0.6, 0.2), 7)
		Game.hud.toast_small("NOW PLAYING: SKY JAZZ", Color(1.0, 0.85, 0.45)))

# ---------------------------------------------------------------- life: gulls on the breaker boxes
func _make_gull(at: Vector3, yaw: float) -> void:
	var n := K.node(self, Vector3.ZERO, 0.0, "Gull")
	n.global_position = at; n.rotation.y = yaw
	K.bx(n, Vector3(0, 0.12, 0), Vector3(0.16, 0.16, 0.34), "cream")             # body
	K.bx(n, Vector3(0, 0.24, 0.14), Vector3(0.12, 0.12, 0.12), "cream")           # head
	K.bx(n, Vector3(0, 0.23, 0.23), Vector3(0.04, 0.035, 0.08), "yellow_obj")     # beak
	K.bx(n, Vector3(0, 0.15, -0.2), Vector3(0.12, 0.03, 0.1), "steel")            # tail
	var wl := K.node(n, Vector3(-0.08, 0.16, -0.02)); K.bx(wl, Vector3(-0.12, 0, 0), Vector3(0.26, 0.02, 0.2), "steel")
	var wr := K.node(n, Vector3(0.08, 0.16, -0.02)); K.bx(wr, Vector3(0.12, 0, 0), Vector3(0.26, 0.02, 0.2), "steel")
	wl.rotation.z = -1.3; wr.rotation.z = 1.3                                      # folded
	_birds.append({ node = n, wl = wl, wr = wr, t = -1.0, vel = Vector3.ZERO })

## a breaker thrown under a gull (or Vesk walking up): it flaps off
func _on_zone(id: String) -> void:
	if id != "turbines": return
	var st = Game.story
	for sw in (st.switches if st else []):
		if is_instance_valid(sw) and not sw.activated.is_connected(_on_breaker):
			sw.activated.connect(_on_breaker.bind(sw))

func _on_breaker(_n, sw: Node3D) -> void:
	for b in _birds:
		if b.t < 0.0 and (b.node as Node3D).global_position.distance_to(sw.global_position) < 6.0: _flush(b)

func _flush(b: Dictionary) -> void:
	var n: Node3D = b.node
	b.t = 0.0
	var away := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	b.vel = away * 3.0 + Vector3(0, 3.5, 0)
	if Snd.has_sound("gull_call"): Snd.at("gull_call", n.global_position, -10, 0.2, 0.5)
	_bird_anim = true

func _birds_tick(dt: float) -> void:
	var any := false
	for b in _birds:
		if b.t < 0.0 or b.t > 6.0: continue
		any = true
		b.t += dt
		var n: Node3D = b.node
		b.vel += Vector3(0, 0.6, 0) * dt
		n.global_position += b.vel * dt
		var f := sin(b.t * 22.0) * 0.9
		(b.wl as Node3D).rotation.z = f; (b.wr as Node3D).rotation.z = -f
		if b.t > 6.0: n.visible = false
	_bird_anim = any
