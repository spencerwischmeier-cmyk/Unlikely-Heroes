extends Node3D
## The live half of the Market Terrace / Roof Gardens polish (built by scripts/level/areas/w_terrace_polish.gd,
## which has the overview and the flags). Checks run ~10 times a second, only for what is still ahead:
##   - route lines: Dodger's glide tip waits for Vesk to reach tier 3 (the glide gap's edge), and the hook-swing
##     tip for the promenade's north end (they used to play as each fight ended, one stretch too early)
##   - Auntie Cog's steamer (terrace): a dumpling steamer left on its brazier between the south-row stalls. A
##     wrench hit pops the lid in a burst of steam; out of a fight Vesk eats one (a hull point back) and the tips
##     jar under it tips over (terrace:steamer)
##   - the pepper sack (Spice Bazaar): a giant sack of pepper by the Spice of Life stall. Every landing on it
##     puffs a pepper cloud; the first quiet one, Vesk sneezes and a coin purse shoots out of it (terrace:pepper)
##   - the topiary roller (Roof Gardens): a hedge clipped into a Scrap Roller. Three wrench hits clip it into a
##     duck; the clippings hide a gardener's tip (gardens:topiary)
##   - the koi feeder (conservatory dome): step on its pedal and pellets rain into the pond and the koi crowd
##     round the feeder (every time); the first quiet time a koi flips sprockets out of the pond (gardens:koi)
## Rewards and lines wait for a quiet moment (no story fight running, the cast not talking): a find triggered
## mid-fight shows its puff or snip at once and pays out after. Nearby citizens hop and wave along (the panic
## crowd's own reactions, plaza_polish.gd cheer()).
## Lines are voiced (audio/voice/tp_*, art/voice_terrace_polish.py, script.json "terrace_polish"); a line whose
## file is missing shows as a subtitle with a chirp instead (junk_opening.gd say()). No per-frame allocations:
## the props are built once, the koi only steer while they are being fed.

const Mats := preload("res://scripts/mats.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const Junk := preload("res://scripts/level/junkyard/junk_opening.gd")
const Plaza := preload("res://scripts/level/plaza/plaza_polish.gd")

var lines := true
var tier3 := Rect2()          # the glide tip plays here (y about 4.8)
var tier3_y := 4.8
var hooks := Rect2()          # the swing tip plays here (promenade, y 8.8)
var hooks_y := 8.8
var steamer_at := Vector3.INF
var steamer_yaw := 0.0
var sack_at := Vector3.INF
var topiary_at := Vector3.INF
var topiary_yaw := 0.0
var feeder_at := Vector3.INF  # the pedal (on the dome floor, beside the pond)
var pond_at := Vector3.INF

const F1011 := preload("res://scripts/level/f1011/f1011.gd")   # f1011 (`--no-f1011`): finds the save already has, after Continue
const KEY_STEAMER := "terrace:steamer"
const KEY_PEPPER := "terrace:pepper"
const KEY_TOPIARY := "gardens:topiary"
const KEY_KOI := "gardens:koi"
const SACK_R := 0.75
const SACK_H := 1.0

var _tick := 0.0
var _pending: Array = []      # Callables: payouts waiting for a quiet moment
var _glide_said := false
var _swing_said := false
var _topiary_seen := false
var _sack_on := false
var _sack: Node3D
var _sack_squash := 0.0
var _pedal_on := false
var _pedal: Node3D
var _koi_t := 0.0             # > 0: the koi are crowding the feeder (seconds left)
var _koi_from: Array = []     # [Vector3 c, float r] per koi, as they were
var _koi_to := Vector3.ZERO   # the feeder side of the pond (GardenLife local)
var _life: Node
var _steam_t := 0.0
var _steamer: Node3D
var _topiary: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var d := _data()
	if steamer_at != Vector3.INF:
		_steamer = Steamer.new(); _steamer.position = steamer_at; _steamer.rotation.y = steamer_yaw; _steamer.scale = Vector3.ONE * 1.25; _steamer.live = self; add_child(_steamer)
	if sack_at != Vector3.INF: _make_sack()
	if topiary_at != Vector3.INF:
		_topiary = Topiary.new(); _topiary.position = topiary_at; _topiary.rotation.y = topiary_yaw; _topiary.scale = Vector3.ONE * 1.2; _topiary.live = self; add_child(_topiary)
		_topiary_seen = d.get(KEY_TOPIARY, false)
	if feeder_at != Vector3.INF: _make_feeder()
	_glide_said = not lines or tier3.size.x <= 0.0
	_swing_said = not lines or hooks.size.x <= 0.0
	_draw_range.call_deferred()
	F1011.add(self)
	if OS.get_cmdline_user_args().has("--terrace-polish-test"): _self_test.call_deferred()

## f1011: Continue has read the save
func reload_from_save() -> void:
	if _steamer and F1011.taken(KEY_STEAMER): _steamer.spent = true; _steamer.lid.visible = false
	if _topiary and F1011.taken(KEY_TOPIARY): _topiary_seen = true; _topiary.spent = true; _topiary.roller.visible = false; _topiary.duck.visible = true

## the props are small: they stop drawing (and casting shadows) past 60 m, like the area's other small pieces
func _draw_range() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 60.0; mi.visibility_range_end_margin = 4.0

static func _data() -> Dictionary:
	return Game.data.collected if Game.data and Game.data.get("collected") is Dictionary else {}

## no story fight on, no cutscene, nobody in the cast mid-line
static func _quiet() -> bool:
	if Game.input_locked or Teach.hard_fight(): return false
	if not Snd.voice_queue.is_empty(): return false
	return not (Snd.voice_player and Snd.voice_player.playing)

## a payout for later (or now, when it is already quiet: the next tick)
func later(f: Callable) -> void:
	_pending.append(f)

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null: return
	if _koi_t > 0.0: _koi_tick(dt)
	if _sack_squash > 0.0: _sack_tick(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1
	var p := pl.global_position
	var p2 := Vector2(p.x, p.z)
	if not _pending.is_empty() and _quiet():
		var f: Callable = _pending.pop_front()
		f.call()
		return
	if not _glide_said and tier3.has_point(p2) and absf(p.y - tier3_y) < 1.2:
		_glide_said = true
		if Game.is_complete("terrace") and not Game.is_complete("gardens"): Game.say("sky_terrace_clear_1")
	if not _swing_said and hooks.has_point(p2) and absf(p.y - hooks_y) < 1.5:
		_swing_said = true
		if Game.is_complete("gardens") and not Game.is_complete("mast_climb"): Game.say("swing_hint")
	# the steamer breathes a little steam while Vesk is about (until it is spent)
	if _steamer and not _steamer.spent:
		_steam_t -= 0.1
		if _steam_t <= 0.0:
			_steam_t = randf_range(1.6, 2.6)
			if p.distance_squared_to(steamer_at) < 900.0: FX.puff(_steamer.global_position + Vector3(0, 1.8, 0), Color(0.95, 0.95, 0.95))
	if _sack: _sack_check(pl, p)
	if _topiary and not _topiary_seen and not _topiary.spent and _topiary.hits == 0 and p.distance_squared_to(topiary_at) < 49.0 and absf(p.y - topiary_at.y) < 2.0 and _quiet():
		_topiary_seen = true
		Junk.say("dodger", "Someone clipped a hedge into a Scrap Roller. Give it a haircut!", "tp_topiary_1")
	if _pedal: _pedal_check(pl, p)

# ---------------------------------------------------------------- the pepper sack
func _make_sack() -> void:
	_sack = Node3D.new(); add_child(_sack); _sack.global_position = sack_at
	var burlap := Mats.cloth(Color(0.72, 0.58, 0.38))
	var twine := Mats.std(Color(0.5, 0.38, 0.22), 0.0, 0.9)
	var pepper := Mats.std(Color(0.2, 0.15, 0.12), 0.0, 0.95)
	# a Node3D "Body" (the landing squash scales it): a sagging burlap sack with a rolled neck, a twine band and
	# a heap of black pepper showing at the top
	var body := Node3D.new(); body.name = "Body"; _sack.add_child(body)
	_part(body, _cyl_mesh(0.62, 0.74, 0.8, 16), burlap, Vector3(0, 0.42, 0))
	_part(body, _sphere_mesh(), burlap, Vector3(0, 0.3, 0), Vector3(1.6, 0.6, 1.6))       # the bulge at the bottom
	_part(body, _cyl_mesh(0.66, 0.6, 0.2, 16), burlap, Vector3(0, 0.9, 0))                  # rolled-down neck
	_part(body, _cyl_mesh(0.63, 0.63, 0.06, 16), twine, Vector3(0, 0.76, 0))
	_part(body, _sphere_mesh(), pepper, Vector3(0, 0.98, 0), Vector3(1.1, 0.32, 1.1))
	# a hand-lettered tag would be a sign: a plain red ribbon on the band reads "hot" without one
	_part(body, _box_mesh(Vector3(0.22, 0.3, 0.02)), Mats.paint(Color(0.8, 0.18, 0.14)), Vector3(0, 0.62, 0.7), Vector3.ONE, Vector3(0.12, 0, 0))
	# a squat, walkable top
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = SACK_R; sh.height = SACK_H
	cs.shape = sh; sb.position.y = SACK_H * 0.5; sb.add_child(cs); _sack.add_child(sb)

func _sack_check(pl: Node3D, p: Vector3) -> void:
	var on := Vector2(p.x - sack_at.x, p.z - sack_at.z).length() < SACK_R + 0.15 and p.y > sack_at.y + SACK_H - 0.25 and p.y < sack_at.y + SACK_H + 0.6 \
		and (pl as CharacterBody3D).is_on_floor()
	if on and not _sack_on:
		_sack_squash = 0.5
		var top := sack_at + Vector3(0, SACK_H + 0.3, 0)
		FX.dust(top - Vector3(0, 0.2, 0), 10, 1.3)
		FX.puff(top, Color(0.42, 0.34, 0.28))
		Snd.at("land", top, -6, 0.1, 0.0)
		if Snd.has_sound("hz_vent_hiss"): Snd.at("hz_vent_hiss", top, -16, 0.1, 0.0)
		if not _data().get(KEY_PEPPER, false):
			_data()[KEY_PEPPER] = true
			later(_pepper_pay)
	_sack_on = on

func _pepper_pay() -> void:
	var c := sack_at + Vector3(0, SACK_H + 0.4, 0)
	FX.puff(c, Color(0.42, 0.34, 0.28)); FX.puff(c + Vector3(0, 0.5, 0), Color(0.5, 0.4, 0.32))
	Junk.say("vesk", "Who keeps pepper in a sack that big?", "tp_pepper_1")
	Junk.say("dodger", "Bless you! Ooh, and it sneezed out somebody's savings.", "tp_pepper_2")
	Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
	if Game.combat: Game.combat.drop_nuts(c, 12)
	Plaza.cheer(sack_at, 12.0, ["hop", "shout", "wave"])

## the sack squashes under a landing and springs back (only while it moves)
func _sack_tick(dt: float) -> void:
	_sack_squash = maxf(0.0, _sack_squash - dt)
	var u := _sack_squash / 0.5
	var k := sin(u * PI * 3.0) * u * 0.14
	var body: Node3D = _sack.get_node("Body")
	body.scale = Vector3(1.0 + k, 1.0 - k, 1.0 + k)

func _part(parent: Node3D, m: Mesh, mat: Material, p: Vector3, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = p; mi.scale = sc; mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _cyl_mesh(top: float, bot: float, h: float, seg: int) -> CylinderMesh:
	var cm := CylinderMesh.new(); cm.top_radius = top; cm.bottom_radius = bot; cm.height = h; cm.radial_segments = seg; cm.rings = 1
	return cm

static func _sphere_mesh() -> SphereMesh:
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 16; sm.rings = 8
	return sm

static func _box_mesh(sz: Vector3) -> BoxMesh:
	var bm := BoxMesh.new(); bm.size = sz
	return bm

# ---------------------------------------------------------------- the koi feeder
func _make_feeder() -> void:
	var root := Node3D.new(); add_child(root); root.global_position = feeder_at
	var to := pond_at - feeder_at; to.y = 0.0
	root.rotation.y = atan2(to.x, to.z)
	var brass := Mats.brass()
	var red := Mats.paint(Color(0.78, 0.2, 0.16))
	var cream := Mats.paint(Color(0.95, 0.9, 0.78))
	# a slim post leaning over the pond with a red hopper on top and a spout
	var post := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.05; pm.bottom_radius = 0.07; pm.height = 1.2; pm.radial_segments = 8; pm.rings = 1
	post.mesh = pm; post.material_override = brass; post.position = Vector3(0, 0.6, 0.35); root.add_child(post)
	var hop := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.22; hm.bottom_radius = 0.1; hm.height = 0.34; hm.radial_segments = 12; hm.rings = 1
	hop.mesh = hm; hop.material_override = red; hop.position = Vector3(0, 1.36, 0.35); root.add_child(hop)
	var lid := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.top_radius = 0.06; lm.bottom_radius = 0.24; lm.height = 0.1; lm.radial_segments = 12; lm.rings = 1
	lid.mesh = lm; lid.material_override = cream; lid.position = Vector3(0, 1.58, 0.35); root.add_child(lid)
	var spout := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.04; sm.bottom_radius = 0.04; sm.height = 0.4; sm.radial_segments = 8; sm.rings = 1
	spout.mesh = sm; spout.material_override = brass; spout.position = Vector3(0, 1.22, 0.6); spout.rotation.x = 1.1; root.add_child(spout)
	# the foot pedal: a cream plate with a red rim, flush with the floor (step on it)
	_pedal = Node3D.new(); root.add_child(_pedal)
	var plate := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.62, 0.06, 0.5)
	plate.mesh = bm; plate.material_override = cream; plate.position.y = 0.05; _pedal.add_child(plate)
	var rim := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.7, 0.03, 0.58)
	rim.mesh = rm; rim.material_override = red; rim.position.y = 0.02; _pedal.add_child(rim)
	var lv := MeshInstance3D.new(); var vm := BoxMesh.new(); vm.size = Vector3(0.05, 0.05, 0.3)
	lv.mesh = vm; lv.material_override = brass; lv.position = Vector3(0, 0.08, 0.3); _pedal.add_child(lv)
	_life = Game.level.get_node_or_null("GardenLife") if Game.level else null
	if _life: _koi_to = (_life as Node3D).to_local(pond_at.lerp(feeder_at, 0.55))

func _pedal_check(pl: Node3D, p: Vector3) -> void:
	var on := Vector2(p.x - feeder_at.x, p.z - feeder_at.z).length() < 0.5 and absf(p.y - feeder_at.y) < 0.4
	if on and not _pedal_on:
		_pedal.position.y = -0.04
		var sp := feeder_at.lerp(pond_at, 0.45) + Vector3(0, 0.9, 0)
		FX.sparks(sp, Color(0.85, 0.62, 0.32), 10, 2.5)
		Snd.at("os_bell" if Snd.has_sound("os_bell") else "checkpoint", feeder_at + Vector3(0, 1.2, 0), -10, 0.05, 0.0)
		Snd.at("mk_awning_boing_1" if Snd.has_sound("mk_awning_boing_1") else "land", feeder_at, -14, 0.1, 0.0)
		_feed()
		if not _data().get(KEY_KOI, false):
			_data()[KEY_KOI] = true
			later(_koi_pay)
	elif not on and _pedal_on:
		_pedal.position.y = 0.0
	_pedal_on = on

func _koi_pay() -> void:
	_feed()
	Junk.say("dodger", "Look at them go! Hey, that one's spitting sprockets. Good fishy.", "tp_koi_1")
	var c := pond_at.lerp(feeder_at, 0.4) + Vector3(0, 0.5, 0)
	FX.sparks(c, Color(0.6, 0.85, 1.0), 10, 3.0)
	Snd.at("sprocket_burst", c, -8, 0.1, 0.0)
	if Game.combat: Game.combat.drop_nuts(c, 8)
	Plaza.cheer(pond_at, 10.0, ["wave", "hop"])

## the koi crowd round the feeder side of the pond for a while, then drift back to their circles
func _feed() -> void:
	if _life == null: return
	var koi: Array = _life.get("koi") if _life.get("koi") is Array else []
	if koi.is_empty(): return
	if _koi_t <= 0.0:
		_koi_from.resize(koi.size())
		for i in koi.size(): _koi_from[i] = [koi[i].c, koi[i].r]
	_koi_t = 7.0

func _koi_tick(dt: float) -> void:
	_koi_t = maxf(0.0, _koi_t - dt)
	var koi: Array = _life.koi
	# in over a second, held, out over the last two
	var k := clampf((7.0 - _koi_t) / 1.0, 0.0, 1.0) * clampf(_koi_t / 2.0, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	for i in mini(koi.size(), _koi_from.size()):
		var f: Array = _koi_from[i]
		koi[i].c = (f[0] as Vector3).lerp(Vector3(_koi_to.x, (f[0] as Vector3).y, _koi_to.z), k)
		koi[i].r = lerpf(f[1], 0.3 + 0.08 * i, k)
		if _koi_t <= 0.0: koi[i].c = f[0]; koi[i].r = f[1]

# ---------------------------------------------------------------- self test
## `--terrace-polish-test` (headless, with --no-bots): visits each find in turn and prints what it paid and saved
func _self_test() -> void:
	var line_log := func(id, who, txt): print("[tp-test] line %s %s: %s" % [id, who, txt])
	Snd.line_started.connect(line_log)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	var pl: CharacterBody3D = Game.player
	for st in [["sack", sack_at + Vector3(0, SACK_H + 0.8, 0)], ["feeder", feeder_at + Vector3(0, 0.3, 0)], ["topiary", topiary_at + Vector3(-3.0, 0.3, 0)]]:
		if (st[1] as Vector3).x == INF: continue
		var n0: int = Game.nuts()
		pl.global_position = st[1]; pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 5.0): return
		print("[tp-test] %s at %s floor %s: wallet %d -> %d, keys %s" % [st[0], pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), pl.is_on_floor(), n0, Game.nuts(), _keys()])
	for tg in [_steamer, _topiary, _topiary, _topiary]:
		if tg == null: continue
		pl.global_position = tg.global_position + Vector3(-2.0, 0.3, 0); pl.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
		var n0: int = Game.nuts(); var h0: int = Game.combat.hull if Game.combat else 0
		tg.damage(1.0, tg.center(), Vector3.FORWARD)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
		print("[tp-test] hit %s: wallet %d -> %d, hull %d -> %d, keys %s" % [tg.name, n0, Game.nuts(), h0, Game.combat.hull if Game.combat else 0, _keys()])
	var left := [KEY_STEAMER, KEY_PEPPER, KEY_TOPIARY, KEY_KOI].filter(func(k): return not _keys().has(k))      # t859: a verdict, not only a log
	print("[tp-test] %s" % ("ALL PASS: every find paid" if left.is_empty() else "FAIL: never paid %s" % [left]))
	get_tree().quit(0 if left.is_empty() else 1)

func _keys() -> Array:
	var out := []
	for k in [KEY_STEAMER, KEY_PEPPER, KEY_TOPIARY, KEY_KOI]: if _data().get(k, false): out.append(k)
	return out

# ---------------------------------------------------------------- Auntie Cog's steamer
## A charcoal brazier with a stack of three steamer baskets. One wrench hit (or shot) pops the lid; the snack and
## the tips jar pay out once, when it is quiet. Afterwards a hit only rattles the stack.
class Steamer extends StaticBody3D:
	var dead := false
	var spent := false
	var live: Node
	var stack: Node3D
	var lid: Node3D
	var wob := 0.0
	var lid_v := Vector3.ZERO
	var lid_flying := false

	func _ready() -> void:
		name = "Steamer"
		collision_layer = 1 | 4; collision_mask = 0
		spent = (live._data() as Dictionary).get(KEY_STEAMER, false)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(0.9, 1.4, 0.9)
		cs.shape = sh; cs.position.y = 0.7; add_child(cs)
		var iron := Mats.std(Color(0.16, 0.15, 0.15), 0.6, 0.55)
		var ember := Mats.glow(Color(1.0, 0.45, 0.15), 2.2)
		var bamboo := Mats.wood(Color(0.86, 0.72, 0.46))
		var band := Mats.wood(Color(0.6, 0.44, 0.26))
		# the brazier: a squat iron bowl on three legs, embers glowing in it
		_cyl(self, Vector3(0, 0.55, 0), 0.42, 0.3, 0.3, iron, 14)
		_cyl(self, Vector3(0, 0.66, 0), 0.36, 0.36, 0.04, ember, 14)
		for i in 3:
			var a := TAU * i / 3.0
			var leg := _cyl(self, Vector3(cos(a) * 0.3, 0.2, sin(a) * 0.3), 0.04, 0.04, 0.42, iron, 6)
			leg.rotation.z = cos(a) * 0.15; leg.rotation.x = -sin(a) * 0.15
		stack = Node3D.new(); stack.position.y = 0.72; add_child(stack)
		for i in 3:
			_cyl(stack, Vector3(0, 0.1 + i * 0.2, 0), 0.38, 0.38, 0.18, bamboo, 16)
			_cyl(stack, Vector3(0, 0.02 + i * 0.2, 0), 0.39, 0.39, 0.04, band, 16)
		lid = Node3D.new(); lid.position.y = 0.62; stack.add_child(lid)
		_cyl(lid, Vector3(0, 0.06, 0), 0.25, 0.39, 0.12, bamboo, 16)
		_cyl(lid, Vector3(0, 0.15, 0), 0.06, 0.06, 0.06, band, 8)
		lid.visible = not spent
		add_to_group("targets"); add_to_group("crate")      # crate: never a lock-on target in a fight
		set_process(false)

	func _cyl(parent: Node3D, p: Vector3, top: float, bot: float, h: float, m: Material, seg: int) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = top; cm.bottom_radius = bot; cm.height = h; cm.radial_segments = seg; cm.rings = 1
		mi.mesh = cm; mi.material_override = m; mi.position = p; parent.add_child(mi)
		return mi

	func center() -> Vector3:
		return global_position + Vector3(0, 1.0, 0)

	func damage(_amount: float, point: Vector3, dir: Vector3) -> bool:
		wob = 1.0; set_process(true)
		FX.hit_sparks(point, dir, Color(1, 0.8, 0.5), 4)
		Snd.at("melee_hit", point, -12, 0.15, 0.05)
		var top := global_position + Vector3(0, 1.8, 0)
		FX.puff(top, Color(0.95, 0.95, 0.95))
		if spent: return false
		spent = true
		(live._data() as Dictionary)[KEY_STEAMER] = true
		lid_flying = true; lid_v = Vector3(randf_range(-1.0, 1.0), 6.5, randf_range(-1.0, 1.0))
		FX.puff(top + Vector3(0, 0.4, 0), Color(1, 1, 1)); FX.puff(top + Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.95))
		Snd.at("os_hiss" if Snd.has_sound("os_hiss") else "dash", top, -6, 0.1, 0.0)
		live.later(_pay)
		return false

	func _pay() -> void:
		var top := global_position + Vector3(0, 1.4, 0)
		Junk.say("dodger", "Auntie Cog left her steamer on! Shame to let them go cold.", "tp_steamer_1")
		Junk.say("vesk", "Mm. Hull's patched. Don't tell Auntie.", "tp_steamer_2")
		if Game.combat:
			Game.combat.heal(1)
			Game.combat.drop_nuts(top, 8)
		FX.sparks(top, Color(1, 0.85, 0.4), 10, 3.0)
		Snd.at("sprocket_burst", top, -6, 0.1, 0.0)
		Plaza.cheer(global_position, 12.0, ["wave", "hop", "shout"])

	func _process(dt: float) -> void:
		wob = maxf(0.0, wob - dt * 2.5)
		stack.rotation = Vector3(sin(wob * 22.0) * 0.06 * wob, 0, cos(wob * 17.0) * 0.05 * wob)
		if lid_flying:
			lid_v.y -= 18.0 * dt
			lid.position += lid_v * dt
			lid.rotation.x += dt * 9.0
			if lid.position.y < -0.5: lid_flying = false; lid.visible = false
		if wob <= 0.0 and not lid_flying: set_process(false)

# ---------------------------------------------------------------- the topiary roller
## A hedge clipped into a Scrap Roller (ball body, two wheel tufts, an eye bump). Each wrench hit (or shot)
## snips a chunk off in a burst of leaves; the third leaves a duck, and the clippings hide a tip.
class Topiary extends StaticBody3D:
	var dead := false
	var spent := false
	var hits := 0
	var live: Node
	var roller: Node3D
	var duck: Node3D
	var chunks: Array = []
	var wob := 0.0

	func _ready() -> void:
		name = "Topiary"
		collision_layer = 1 | 4; collision_mask = 0
		spent = (live._data() as Dictionary).get(KEY_TOPIARY, false)
		var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.85; sh.height = 1.9
		cs.shape = sh; cs.position.y = 0.95; add_child(cs)
		var hedge := Mats.leaf(Color(0.28, 0.58, 0.3))
		var hedge2 := Mats.leaf(Color(0.34, 0.66, 0.32))
		var pot := Mats.paint(Color(0.72, 0.4, 0.26))
		var beak := Mats.paint(Color(0.95, 0.62, 0.18))
		_ball(self, Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 1.5), pot, true)       # the clay planter
		roller = Node3D.new(); add_child(roller)
		chunks.append(_ball(roller, Vector3(0, 1.15, 0), Vector3(1.5, 1.4, 1.5), hedge))           # body
		chunks.append(_ball(roller, Vector3(-0.72, 0.8, 0), Vector3(0.45, 0.8, 0.8), hedge2))      # wheel tufts
		chunks.append(_ball(roller, Vector3(0.72, 0.8, 0), Vector3(0.45, 0.8, 0.8), hedge2))
		_ball(roller, Vector3(0, 1.35, 0.66), Vector3(0.5, 0.4, 0.3), hedge2)                       # the eye bump
		_ball(roller, Vector3(0, 1.36, 0.8), Vector3(0.26, 0.22, 0.1), Mats.paint(Color(0.85, 0.16, 0.12)))   # red geranium "eye"
		_ball(roller, Vector3(0, 1.15, 0), Vector3(1.56, 0.14, 1.56), Mats.leaf(Color(0.2, 0.42, 0.22)))      # a darker clipped seam
		_ball(roller, Vector3(0, 1.92, 0), Vector3(0.2, 0.35, 0.2), hedge2)                         # antenna sprig
		duck = Node3D.new(); add_child(duck)
		_ball(duck, Vector3(0, 0.85, -0.1), Vector3(1.3, 0.85, 1.6), hedge)                         # body
		_ball(duck, Vector3(0, 1.1, -0.85), Vector3(0.4, 0.5, 0.35), hedge2)                         # tail flick
		_ball(duck, Vector3(0, 1.55, 0.45), Vector3(0.62, 0.62, 0.62), hedge2)                       # head
		var bk := _ball(duck, Vector3(0, 1.5, 0.82), Vector3(0.3, 0.12, 0.3), beak)                  # beak
		bk.mesh = _beak_mesh()
		for sx in [-0.22, 0.22]: _ball(duck, Vector3(sx, 1.66, 0.7), Vector3(0.09, 0.09, 0.06), Mats.std(Color(0.1, 0.1, 0.1), 0.0, 0.4))
		roller.visible = not spent; duck.visible = spent
		add_to_group("targets"); add_to_group("crate")
		set_process(false)

	static var _sphere: SphereMesh
	static var _beak: BoxMesh
	func _beak_mesh() -> Mesh:
		if _beak == null: _beak = BoxMesh.new(); _beak.size = Vector3(1, 1, 1)
		return _beak

	func _ball(parent: Node3D, p: Vector3, s: Vector3, m: Material, cyl := false) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		if cyl:
			var cm := CylinderMesh.new(); cm.top_radius = 0.5; cm.bottom_radius = 0.38; cm.height = 1.0; cm.radial_segments = 14; cm.rings = 1
			mi.mesh = cm
		else:
			if _sphere == null: _sphere = SphereMesh.new(); _sphere.radius = 0.5; _sphere.height = 1.0; _sphere.radial_segments = 14; _sphere.rings = 7
			mi.mesh = _sphere
		mi.material_override = m; mi.position = p; mi.scale = s; parent.add_child(mi)
		return mi

	func center() -> Vector3:
		return global_position + Vector3(0, 1.1, 0)

	func damage(_amount: float, point: Vector3, dir: Vector3) -> bool:
		wob = 1.0; set_process(true)
		FX.sparks(point, Color(0.4, 0.8, 0.35), 10, 4.0)
		Snd.at("melee_hit", point, -14, 0.15, 0.05)
		if spent: return false
		hits += 1
		if hits < 3:
			# a chunk comes off: a wheel tuft, then the other
			var c: MeshInstance3D = chunks[hits]
			c.visible = false
			FX.sparks(c.global_position, Color(0.35, 0.75, 0.3), 14, 3.5)
			return false
		spent = true
		(live._data() as Dictionary)[KEY_TOPIARY] = true
		live._topiary_seen = true
		roller.visible = false; duck.visible = true
		var c := center()
		FX.sparks(c, Color(0.4, 0.8, 0.35), 24, 5.0); FX.ring(c, Color(0.6, 1.0, 0.5), 0.8)
		live.later(_pay)
		return false

	func _pay() -> void:
		var c := center() + Vector3(0, 0.4, 0)
		Junk.say("vesk", "There. Now it's a duck.", "tp_topiary_2")
		Snd.at("sprocket_burst", c, -6, 0.1, 0.0)
		if Game.combat: Game.combat.drop_nuts(c, 10)
		Plaza.cheer(global_position, 12.0, ["hop", "wave", "shout"])

	func _process(dt: float) -> void:
		wob = maxf(0.0, wob - dt * 2.5)
		var s := 1.0 + sin(wob * 25.0) * 0.06 * wob
		roller.scale = Vector3(s, 2.0 - s, s); duck.scale = roller.scale
		if wob <= 0.0: set_process(false)
