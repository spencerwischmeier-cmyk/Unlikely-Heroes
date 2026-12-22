extends Node
## The Fix-It Fund: a cheap, late, one-time sprocket sink (2026-12-04 economy pass). Once the dish on the Signal
## Mast is aligned, both Gizmart kiosks list two donations to the grateful city. They are not power: nothing
## in combat or movement changes. They are there so a thorough player's spare sprockets buy something fun.
##   HARBOUR FIREWORKS  a show goes up over Vesk as soon as the shop closes; from then on every cleared story
##                      zone gets a few rockets, and the Crane Bot's defeat gets a finale
##   BRONZE VESK        a bronze statue of Vesk (mid wrench swing) on a plinth in the Dock Plaza, with a plaque.
##                      Paid for by Vesk. The city insists it was its idea.
## Owned like an upgrade (Game.unlock -> Game.data.unlocked), so it is saved and New Game clears it. Prices follow
## the difficulty like the upgrades' (systems/upgrades.gd PRICE_MULT). Gizmart (gizmart.gd) lists and sells them.
## Cheap: the statue is built once (shares Vesk's loaded meshes, one bronze material, no instance uniforms) and
## its animation is frozen; a rocket is one small mesh with a shared material, the bursts use FX's pooled
## particles, and the rocket count follows Device.scale() on phones.
## Flags: `--no-fixit-fund` (off: no rows, no statue, no rockets even if owned), `--fund-shot` (own both and fire a
## show at once, for screenshots with --panic-cam / --shot), `--fund-test` (headless: gates, buying through the
## shop, the statue and a show, then quits; use with --no-title. It turns the cutscenes off itself, so
## --no-cutscenes is optional).
## Voiced (2026-12-04, art/voice_fixit_fund.py: audio/voice/fund_*.ogg, script.json "fixit_fund"); `--no-fund-voice`
## plays them as subtitles with a chirp, as before.

const ITEMS := {
	"fund_fireworks": { name = "HARBOR FIREWORKS", price = 700, kind = "Gift", icon = "star", color = Color(1.0, 0.55, 0.85), after = "mast",
		desc = "A donation to the Fix-It Fund. Skyharbor celebrates every win you give it, loudly, in the sky." },
	"fund_statue": { name = "BRONZE VESK", price = 1300, kind = "Gift", icon = "vesk", color = Color(0.95, 0.7, 0.35), after = "mast",
		desc = "A donation to the Fix-It Fund. A grateful city puts up a statue of its hero. You're the hero. You're paying." },
}
const Upg := preload("res://scripts/systems/upgrades.gd")
const Junk := preload("res://scripts/level/junkyard/junk_opening.gd")
const Device := preload("res://scripts/device.gd")
const COLORS := [Color(1.0, 0.45, 0.75), Color(0.45, 0.85, 1.0), Color(1.0, 0.85, 0.3), Color(0.55, 1.0, 0.5), Color(1.0, 0.5, 0.3)]
## where the statue may stand in the Dock Plaza (first clear one wins; checked from above with --liberate=all):
## south-west of the fountain, between the south exit lane's painted lines and the cafe corner, clear of the
## west lane, the vault approach and Gizmart's front (the plaza has no fights left once the fund opens)
const STATUE_SPOTS := [Vector3(-6.5, 0, 38.0), Vector3(-7.5, 0, 36.5), Vector3(-1.0, 0, 19.5)]

var statue: Node3D
var _rocket_mesh: SphereMesh
var _rocket_mats := {}
var _show_pending := 0
var rockets_fired := 0
var statue_spot := Vector3.ZERO

static func is_off() -> bool:
	return OS.get_cmdline_user_args().has("--no-fixit-fund") or Upg.is_off()

static func price(id: String) -> int:
	var p: float = preload("res://scripts/level/econ495/econ495.gd").gift(id, ITEMS[id].price) * Upg.PRICE_MULT[clampi(Game.difficulty, 0, 2)]
	return int(round(p / 10.0)) * 10

## listed in a kiosk right now (owned ones stay listed)
static func available(id: String) -> bool:
	if is_off() or not ITEMS.has(id): return false
	if Game.has(id): return true
	var after: String = ITEMS[id].get("after", "")
	return after == "" or Game.is_complete(after)

static func on(id: String) -> bool:
	return not is_off() and Game.has(id)

func _ready() -> void:
	if is_off(): return
	_stock.call_deferred()
	Game.item_unlocked.connect(_on_unlocked)
	Game.zone_cleared.connect(_on_zone_cleared)
	Game.boss_defeated.connect(func(_n): if on("fund_fireworks"): _show(16, 2.0))
	Game.zone_cleared.connect(_restock_toast)
	var args := OS.get_cmdline_user_args()
	if args.has("--fund-shot"):
		for id in ITEMS: Game.data.unlocked[id] = true
		get_tree().create_timer(1.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): _build_statue(); _show(14, 0.0))
	elif args.has("--fund-test"):
		# as with --no-cutscenes: the opening cutscene holds Game.input_locked for its whole length, and a show
		# rightly waits for the lock, so a run without --no-cutscenes would time out on it (Cutscenes is set up first)
		var cs: Node = get_parent().get_node_or_null("Cutscenes")
		if cs and cs.get("start_args") is Dictionary: cs.start_args["no-cutscenes"] = true
		_test.call_deferred()
	else:
		_restore.call_deferred()

## put the rows in both kiosks' stock (the kiosks read it when they open)
func _stock() -> void:
	if Game.level == null or not (Game.level.get("shop_spots") is Array): return
	for s in Game.level.shop_spots:
		for id in ITEMS:
			if not (s.stock as Array).has(id): (s.stock as Array).append(id)

func _restore() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return   # (after the level and the save are in)
	if on("fund_statue"): _build_statue()

## f792: Continue has just read the save (1 s after the build is still the title, with nothing owned yet)
func reload_from_save() -> void:
	if preload("res://scripts/level/f792/f792.gd").ON and on("fund_statue"): _build_statue()

func _restock_toast(zone: String) -> void:
	var names := []
	for id in ITEMS: if ITEMS[id].get("after", "") == zone and not Game.has(id): names.append(ITEMS[id].name)
	if names.is_empty() or Game.hud == null or not Game.hud.has_method("toast_small"): return
	var show := func():
		if preload("res://scripts/level/text495/text495.gd").on: Game.hud.toast("FIX-IT FUND OPEN AT GIZMART", ", ".join(names), Color(1.0, 0.75, 0.45), 2.6)   # text495: ran off the screen as a title
		else: Game.hud.toast_small("FIX-IT FUND OPEN AT GIZMART: " + ", ".join(names), Color(1.0, 0.75, 0.45))
		return 1.9
	get_tree().create_timer(9.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): preload("res://scripts/systems/teach.gd").request("fund_" + zone, show, { prio = 3, ttl = 40.0, persist = false }))

static func _vid(id: String) -> String:
	return "" if OS.get_cmdline_user_args().has("--no-fund-voice") else id

func _on_unlocked(id: String) -> void:
	if not ITEMS.has(id) or is_off(): return
	match id:
		"fund_fireworks":
			Junk.say("dodger", "Gizmart says the fireworks are on the house. Well. On you.", _vid("fund_fireworks_1"))
			_show(10, 0.6)   # waits for the shop to close
		"fund_statue":
			_build_statue()
			Junk.say("vesk", "A statue. Of me. That I paid for.", _vid("fund_statue_1"))
			Junk.say("dodger", "It's got your good side! Both of them!", _vid("fund_statue_2"))
			if Game.hud and Game.hud.has_method("toast"): Game.hud.toast("BRONZE VESK UNVEILED", "In the Dock Plaza. Pigeons already booked.", Color(0.95, 0.7, 0.35), 4.0, "star")

func _on_zone_cleared(id: String) -> void:
	if not on("fund_fireworks") or id == "yard": return
	# health496: the zone list is the level's (Story.zones is the same array once the story starts; under --no-bots the
	# story never starts, and --fund-test then saw no zones at all and failed "a cleared zone gets rockets")
	var zs: Array = Game.story.get("zones") if Game.story != null else []
	if zs.is_empty() and Game.level != null and Game.level.get("zones") is Array: zs = Game.level.zones
	for z in zs:
		if z.get("id", "") == id and z.get("kind", "") != "reach": _show(3, 1.5); return

# ---------------------------------------------------------------- fireworks
## n rockets over where Vesk is looking, after `delay` s of play (never under the shop or a pause)
func _show(n: int, delay: float) -> void:
	_show_pending += 1
	if (delay > 0.0) and not await preload("res://scripts/level/flake265/flake265.gd").wait(self, delay, false): return
	while get_tree().paused or (Game.input_locked and not OS.get_cmdline_user_args().has("--fund-shot")):
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3, false): return
	_show_pending -= 1
	var count := Device.scale(n, 2) if Device.tier() != "pc" else n
	for i in count:
		_rocket(i)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, randf_range(0.25, 0.55), false): return

func _rocket(i: int) -> void:
	var p: Node3D = Game.player
	if p == null: return
	var fwd := Vector3(0, 0, -1)
	var cam := get_viewport().get_camera_3d()
	if cam: fwd = -cam.global_transform.basis.z
	fwd.y = 0; fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3(0, 0, -1)
	var side := Vector3(-fwd.z, 0, fwd.x)
	var from := p.global_position + fwd * randf_range(22.0, 34.0) + side * randf_range(-16.0, 16.0)
	var top := from + Vector3(randf_range(-2.0, 2.0), randf_range(20.0, 28.0), randf_range(-2.0, 2.0))
	var col: Color = COLORS[(i + randi() % 2) % COLORS.size()]
	if _rocket_mesh == null:
		_rocket_mesh = SphereMesh.new(); _rocket_mesh.radius = 0.18; _rocket_mesh.height = 0.36; _rocket_mesh.radial_segments = 8; _rocket_mesh.rings = 4
	var mi := MeshInstance3D.new(); mi.mesh = _rocket_mesh; mi.material_override = _mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preload("res://scripts/level/cele533/cele533.gd").rocket(mi, col)   # cele533
	add_child(mi); mi.global_position = from
	rockets_fired += 1
	# (audio20: a firework's own launch whistle and burst crackle, art/sfx_audio20.py; else the factory whistle)
	if Snd.has_sound("fw_launch"): Snd.at("fw_launch", from, -6, 0.12, 0.0)
	else: Snd.at("cutscenes_factory_whistle" if Snd.has_sound("cutscenes_factory_whistle") else "jet", from, -14, 0.25, 0.0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", top, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_burst(top, col)
		mi.queue_free())

func _burst(at: Vector3, col: Color) -> void:
	FX._emit(at, FX._spark_mesh, FX._bill(col, 3.0), 44, 1.5, Vector2(7.0, 11.0), Vector3(0, -3.5, 0), Vector2(4.0, 7.0))
	FX._emit(at, FX._fire_mesh, FX._bill(col.lightened(0.4), 2.0), 1, 0.3, Vector2.ZERO, Vector3.ZERO, Vector2(7.0, 7.0))
	if randf() < 0.5: FX._emit(at, FX._spark_mesh, FX._bill(Color(1, 0.95, 0.8), 3.0), 18, 1.0, Vector2(3.0, 5.0), Vector3(0, -2.0, 0), Vector2(3.0, 5.0))
	if Snd.has_sound("fw_burst"): Snd.at("fw_burst", at, -4, 0.15, 0.0); Snd.at("explode_small", at, -20, 0.2, 0.0)
	else: Snd.at("explode_small", at, -12, 0.2, 0.0)

func _mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if not _rocket_mats.has(k):
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col.lightened(0.3)
		_rocket_mats[k] = m
	return _rocket_mats[k]

# ---------------------------------------------------------------- the statue
func _build_statue() -> void:
	if statue != null and is_instance_valid(statue): return
	if Game.level == null or not ResourceLoader.exists(preload("res://scripts/hero_pick.gd").model()): return
	statue_spot = _statue_spot()
	statue = Node3D.new(); statue.name = "FundStatue"
	Game.level.add_child(statue)
	statue.global_position = statue_spot
	statue.rotation.y = atan2(-statue_spot.x, 30.0 - statue_spot.z)   # faces the fountain
	var stone := StandardMaterial3D.new(); stone.albedo_color = Color(0.72, 0.68, 0.62); stone.roughness = 0.9
	var bronze := StandardMaterial3D.new(); bronze.albedo_color = Color(0.78, 0.55, 0.28); bronze.metallic = 0.7; bronze.roughness = 0.3
	# the plinth (solid) and a step
	var body := StaticBody3D.new(); statue.add_child(body)
	for b in [[Vector3(2.2, 0.3, 2.2), 0.15], [Vector3(1.6, 1.1, 1.6), 0.85]]:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = b[0]; mi.mesh = bm; mi.material_override = stone
		mi.position.y = b[1]; statue.add_child(mi)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = b[0]; cs.shape = sh; cs.position.y = b[1]; body.add_child(cs)
	# Vesk, mid swing, in bronze
	var hero: Node3D = load(preload("res://scripts/hero_pick.gd").model()).instantiate()
	hero.scale = Vector3.ONE * 1.5
	hero.position.y = 1.4
	hero.rotation.y = PI     # (the model faces +Z: turn him to face the way the plaque does)
	statue.add_child(hero)
	for mi: MeshInstance3D in hero.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = bronze
	var anim: AnimationPlayer = hero.find_child("AnimationPlayer", true, false)
	if anim:
		var pose := "melee" if anim.has_animation("melee") else ("gun" if anim.has_animation("gun") else "")
		if pose != "":
			anim.play(pose); anim.seek(anim.get_animation(pose).length * 0.35, true); anim.pause()
		anim.active = false   # frozen: no per-frame animation cost
	# the plaque
	var tag := Label3D.new(); tag.text = "OUR HERO\nVESK\n(he paid for this)"
	tag.font_size = 40; tag.pixel_size = 0.006; tag.outline_size = 8
	tag.modulate = Color(0.95, 0.8, 0.5); tag.outline_modulate = Color(0.18, 0.12, 0.06)
	tag.position = Vector3(0, 0.85, 0.81)
	statue.add_child(tag)
	_clear_footprint(statue_spot)

## small loose props (dropped signs, carts, luggage: no collision) standing where the plinth now is get tidied away
func _clear_footprint(at: Vector3) -> void:
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		# (cheap tests first: the level has thousands of pieces, only a few stand near the plinth)
		if not g.visible: continue
		var o := g.global_position
		if absf(o.x - at.x) > 12.0 or absf(o.z - at.z) > 12.0 or statue.is_ancestor_of(g): continue
		var gb := g.global_transform * g.get_aabb()
		if gb.size.x > 3.0 or gb.size.z > 3.0 or gb.size.y > 3.0: continue
		var c := gb.get_center()
		if Vector2(c.x - at.x, c.z - at.z).length() >= 1.7 or c.y >= at.y + 2.5: continue
		var path := str(g.get_path())
		if path.contains("Crowd") or path.contains("Traffic") or path.contains("Evac"): continue
		g.visible = false

## the first statue spot with a clear 2.4 m square of floor at plaza height
func _statue_spot() -> Vector3:
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var box := BoxShape3D.new(); box.size = Vector3(2.4, 2.6, 2.4)
	for s: Vector3 in STATUE_SPOTS:
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = box
		q.transform = Transform3D(Basis(), s + Vector3(0, 1.6, 0)); q.collision_mask = 1
		if not space.intersect_shape(q, 1).is_empty(): continue
		var ray := PhysicsRayQueryParameters3D.create(s + Vector3(0, 3, 0), s + Vector3(0, -2, 0), 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(hit.position.y) > 0.4: continue
		return Vector3(s.x, hit.position.y, s.z)
	return STATUE_SPOTS[0]

# ---------------------------------------------------------------- headless test
func _test() -> void:
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://fund_test.json"
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	var lines := []
	var check := func(ok: bool, what: String) -> void: lines.append("%s %s" % ["PASS" if ok else "FAIL", what])
	if g == null: print("[fund-test] FAIL: no Gizmart"); get_tree().quit(1); return
	# a cutscene that got going anyway is skipped, and the test waits (up to 10 s) for the input lock to go
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs and cs.get("playing") != "" and cs.has_method("_skip") and not cs.get("skipping"): cs._skip()
	var waited := 0.0
	while Game.input_locked and waited < 10.0:
		await get_tree().create_timer(0.25).timeout; waited += 0.25
	if Game.input_locked: lines.append("FAIL input still locked after %.0f s (cutscene '%s')" % [waited, cs.get("playing") if cs else "?"])
	for id in ITEMS: Game.data.unlocked.erase(id)
	Game.data.completed.erase("%s:mast" % Game.data.level)
	Game.difficulty = 1
	var stocked := true
	for s in Game.level.shop_spots: stocked = stocked and (s.stock as Array).has("fund_statue")
	check.call(stocked, "both kiosks stock the fund")
	check.call(not available("fund_fireworks") and not available("fund_statue"), "hidden before the mast")
	Game.complete("mast")
	check.call(available("fund_fireworks") and available("fund_statue"), "listed after the mast")
	g.open_i = 0
	g._fill(Game.level.shop_spots[0].stock)
	check.call(g.rows.any(func(r): return r.id == "fund_statue"), "the shop shows the rows")
	Game.data.nuts = price("fund_fireworks") - 10
	g._buy("fund_fireworks")
	check.call(not Game.has("fund_fireworks"), "can't buy short of sprockets")
	for id in ITEMS:
		Game.data.nuts = price(id)
		g._buy(id)
		check.call(Game.has(id) and Game.nuts() == 0, "%s bought for %d" % [id, price(id)])
	# the shop still holds the input lock: the show waits for it (no rockets under the shop)
	Game.input_locked = true
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	check.call(rockets_fired == 0, "the show waits while the shop is open")
	g.open_i = -1
	Game.input_locked = false
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	check.call(rockets_fired >= 2, "a show went up after the buy (%d rockets)" % rockets_fired)
	check.call(statue != null and is_instance_valid(statue) and statue.is_inside_tree(), "the statue stands at %s" % str(statue_spot))
	var before := rockets_fired
	_on_zone_cleared("yard_row")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	check.call(rockets_fired > before, "a cleared zone gets rockets")
	before = rockets_fired
	_on_zone_cleared("mast_climb"); _on_zone_cleared("yard")     # a reach zone, and the boss (it has its own finale)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	check.call(rockets_fired == before and _show_pending == 0, "no rockets for a reach zone or the boss zone")
	var hb: int = Game.combat.hull_bonus if Game.combat else 0
	check.call(hb == 0 and Game.combat.magnet == 1.0, "no effect on combat")
	var fails := lines.filter(func(l): return l.begins_with("FAIL")).size()
	for l in lines: print("[fund-test] ", l)
	print("[fund-test] %s: %d checks, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", lines.size(), fails])
	get_tree().quit(0 if fails == 0 else 1)
