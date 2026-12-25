extends Node
## Liberated areas come alive (2026-11-29). Once Vesk frees an area (its story zone is done: AREAS below), the
## panic there winds down so the player can see and hear the progress:
##   - fires go out (the flames stop, their lights fade), the smoke over them thins to a pale wisp and the big
##     smoke columns fade to a haze; broken neon steadies; half the dropped luggage gets picked up
##   - lamps, which sputter at half power while the bots run the area, pop back on one after another
##   - wrecked stalls are set back up (a stall pops up where the wreck lay, its keeper comes back to it)
##   - citizens creep out of hiding (a few new people cower, then sneak back in), the people who live there
##     stroll instead of run, stop panicking out loud, and now and then wave, hop or cheer at Vesk as he passes
##     (one at a time, never the same person twice in a row, sometimes a neighbour joins in)
##   - the area's music settles into its calm theme (audio_director.calm_areas) and the crowd walla turns
##     relieved (crowd_audio.lib_k); the panic crowd beds there go quiet
##   - once per area a grateful citizen jogs up with a sprocket tip and a hint about a secret or side job
##     (voice lines audio/voice/lib_<who>_*, art/voice_liberation.py, subtitles in script.json "liberation")
## State comes straight from the save (Game.is_complete of each area's zone), so Continue and checkpoints restore
## it; on a restore everything is put in its end state at once, without the show. The tip is remembered in
## Game.data.collected ("skyharbor:tip:<area>"), so New Game clears it with the rest.
## Cheap: the world is scanned once; afterwards only the lamps near Vesk flicker (not at all on phones/web),
## the crowd is looked at a few times a second and new citizens are scaled with Device.scale().
## Flags: --no-liberation (off), --liberate=plaza,docks|all (debug: those areas start liberated, for shots),
## --liberation-test=1|2 (headless check: 1 clears every zone, checks each area's state flips and a tip pays
## out, saves; 2 reloads that save and checks everything is restored and no tip repeats: run =2 with the same
## --save=<name> as =1, or it loads a different save, finds nothing liberated and fails), --liberation-debug,
## --liberation-shot (hides the HUD for screenshots; use with --panic-cam=x,y,z,tx,ty,tz and --shot).
const S498 := preload("res://scripts/level/spike498/spike498.gd")

const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const AD := preload("res://scripts/systems/audio_director.gd")
const ChaosS := preload("res://scripts/level/layout/chaos.gd")
const Device := preload("res://scripts/device.gd")

## area -> the zone that frees it, islands its people come back out onto, the grateful citizen (voice) and the
## tip (sprocket pickups, 10 each). Area names are audio_director's, so the music and the map agree.
const AREAS := {
	"junkyard": {zone = "dodger_launch", islands = ["junkyard"], who = "goat", tip = 3, title = "THE JUNKYARD"},
	"plaza": {zone = "plaza", islands = ["plaza"], who = "bird", tip = 3, title = "DOCK PLAZA"},
	"docks": {zone = "turbines", islands = ["pier_a", "berth"], who = "frog", tip = 4, title = "CARGO DOCKS"},
	"terrace": {zone = "terrace", islands = ["terrace", "bazaar"], who = "mole", tip = 3, title = "MARKET TERRACE"},
	"gardens": {zone = "gardens", islands = ["gardens", "promenade"], who = "goat", tip = 3, title = "ROOF GARDENS"},
	"mast": {zone = "mast", islands = ["gallery"], who = "bird", tip = 4, title = "SIGNAL MAST"},
	"yard": {zone = "yard", islands = [], who = "", tip = 0, title = "CRANE YARD"},
}
const SPECIES := {"frog": "cit_frog", "bird": "cit_bird", "mole": "cit_mole", "goat": "cit_goat"}
const BARK := {"cit_frog": "frog", "cit_bird": "bird", "cit_mole": "mole", "cit_goat": "goat"}
const L827 := preload("res://scripts/level/l827/l827.gd")
const L763 := preload("res://scripts/level/l763/l763.gd")   # l763: the tipper stops where the floor ends, and gets their own patch back
const WHO := {"frog": "dockhand", "bird": "traveler", "mole": "shopkeeper", "goat": "tourist"}
const G710 := preload("res://scripts/level/g710/g710.gd")      # g710: people keep out of the stalls set back up
const STALLS := ["res://models/market/mk_stall_fruit.glb", "res://models/market/mk_stall_pots.glb", "res://models/market/mk_stall_spice.glb"]
const LUGGAGE := ["Chaos_suitcase_teal", "Chaos_suitcase_coral", "Chaos_suitcase_mustard", "Chaos_duffel"]
const R234 := preload("res://scripts/level/return234/return234.gd")   # return234: a live return spread over a minute, out of view
const BROWN := 0.45             # lamp power while the bots hold an area

var on := true
var debug := false
var test := 0
var lite := Device.lite()
var lib := {}                   # area -> true
var lib_t := {}                 # area -> time it was liberated (this session)
var pending := []               # [area, live] waiting for the crowd to be ready
var scanned := false
var scan_t := 1.2
var t := 0.0
var poll_t := 0.0
var L: Node3D
var crowd: Node
var island_area := {}
# what each area holds: area -> Array
var fires := {}                 # GPUParticles3D flames and embers
var smokes := {}                # GPUParticles3D smoke over the fires
var hazes := {}                 # heat-haze quads
var columns := {}               # FogVolume smoke columns
var flames := {}                # { c: Chaos node, f: its fires entry }
var signs := {}                 # { c: Chaos node, s: its signs entry }
var luggage := {}               # [MultiMesh, instance index]
var wrecks := {}                # [MultiMesh, instance index, Transform3D]
var beds := {}                  # panic crowd beds (AudioStreamPlayer3D)
var lamps: Array = []           # { l: Light3D, base: float, area, k: current power, ph, sput }
var lamp_probe: Array = []      # candidates, with their energy at the first look (dropped if something else animates them)
var lamp_t := 0.0
var panic_on := false
var cheer_gap := 3.0
var voice_cd := 0.0
var last_anim := ""
var voice: AudioStreamPlayer3D
var tipping := {}               # the tip in progress: { area, p, t, paid }
var tip_check := 2.0
const O742 := preload("res://scripts/level/o742/o742_tips.gd")
var _gave_up: Array = []        # o742: citizens whose tip came to nothing (Vesk moved on)
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	on = not args.has("--no-liberation")
	debug = args.has("--liberation-debug")
	for a in args:
		if a.begins_with("--liberation-test="): test = int(a.substr(18))
	if not on: set_process(false); return
	rng.randomize()
	voice = AudioStreamPlayer3D.new(); voice.bus = "World"; voice.unit_size = 7.0; voice.max_distance = 45.0
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(voice)
	Game.objective_done.connect(_on_done)
	if test == 2: Game.load_save()

## a zone was finished just now (cleared, skipped past or a set piece passed): its area comes back to life, with the show
func _on_done(id: String) -> void:
	for a in AREAS:
		if AREAS[a].zone == id and not lib.has(a): _liberate(a, true)

# ------------------------------------------------------------------ the world, scanned once
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
var _h241 := false
func _scan() -> void:
	scanned = true
	L = Game.level
	if L == null: return
	_map_islands()
	_h241 = true   # hitch241: the scan is spread over frames; nothing else runs until it is done
	var n3: Array = []; var li3: Array = []
	if S498.ON:      # spike498: the two searches a slice a frame
		var w := S498.Walk.new(L, "Node3D")
		while not w.step(G780.slice()):
			if not await G780.turn(self): return
			if not is_instance_valid(L): return
		n3 = w.out
	else: n3 = L.find_children("*", "Node3D", true, false)
	for c in n3:
		if (H241.busy(G780.budget())) and not await G780.turn(self): return
		if is_instance_valid(c) and c.get_script() == ChaosS: _scan_chaos(c)
	# lamps: every light that isn't a fire's, the sky city's or animated by its own system (checked on a second look)
	if S498.ON:
		var w := S498.Walk.new(L, "Light3D")
		while not w.step(G780.slice()):
			if not await G780.turn(self): return
			if not is_instance_valid(L): return
		li3 = w.out
	else: li3 = L.find_children("*", "Light3D", true, false)
	for l in li3:
		if (H241.busy(G780.budget())) and not await G780.turn(self): return
		if not is_instance_valid(l): continue
		var li := l as Light3D
		if li is DirectionalLight3D or li.light_energy <= 0.05 or _under_chaos_or_sky(li): continue
		var a := area_at(li.global_position)
		if a == "" or a == "yard": continue      # the arena keeps its floodlights for the boss
		lamp_probe.append({ l = li, base = li.light_energy, area = a })
	var panic: Node = L.get_node_or_null("Panic")
	if panic and panic.get("beds") != null:
		for b in panic.beds:
			var a := area_at((b as Node3D).position)
			if a != "": (beds.get_or_add(a, []) as Array).append(b)
	_h241 = false
	if G780.early(): _reread = true; poll_t = 1.0; _poll(); G780.done()      # g780: the areas freed before get their end state now, not up to 1 s later
	if debug:
		for a in AREAS:
			print("[liberation] %s fires %d smoke %d columns %d flames %d signs %d luggage %d wrecks %d beds %d" % [a, fires.get(a, []).size(),
				smokes.get(a, []).size(), columns.get(a, []).size(), flames.get(a, []).size(), signs.get(a, []).size(),
				luggage.get(a, []).size(), wrecks.get(a, []).size(), beds.get(a, []).size()])

func _under_chaos_or_sky(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != L:
		if p.get_script() == ChaosS or p.name == "SkyWorld" or p.name == "Panic": return true
		p = p.get_parent()
	return false

func _scan_chaos(c: Node3D) -> void:
	var sm: Dictionary = ChaosS._smoke_mats
	for ch in c.get_children():
		if ch is GPUParticles3D:
			var gp := ch as GPUParticles3D
			var a := area_at(gp.global_position)
			if a == "": continue
			var q := gp.draw_pass_1 as QuadMesh
			var m: Material = q.material if q else null
			if m == null: continue
			if m == ChaosS._fire_mat or m == sm.get("fire_hd") or m == sm.get("ember"): (fires.get_or_add(a, []) as Array).append(gp)
			elif m == sm.get("dark") or m == sm.get("dark_hd") or m == sm.get("light") or m == sm.get("light_hd"): (smokes.get_or_add(a, []) as Array).append(gp)
		elif ch is FogVolume:
			var a := area_at((ch as Node3D).global_position - Vector3(0, (ch as FogVolume).size.y * 0.5, 0))
			if a != "" and (ch as FogVolume).material is ShaderMaterial and String(((ch as FogVolume).material as ShaderMaterial).shader.resource_path).contains("smoke_column"):
				(columns.get_or_add(a, []) as Array).append(ch)
		elif ch is MeshInstance3D and (ch as MeshInstance3D).material_override != null and (ch as MeshInstance3D).material_override == sm.get("haze"):
			var a := area_at((ch as Node3D).global_position)
			if a != "": (hazes.get_or_add(a, []) as Array).append(ch)
		elif ch is MultiMeshInstance3D:
			var mmi := ch as MultiMeshInstance3D
			var kind := String(mmi.name)
			var is_lug := LUGGAGE.has(kind)
			var is_wreck := kind == "Chaos_stall_wreck"
			if not (is_lug or is_wreck) or mmi.multimesh == null: continue
			var xfs: Array = mmi.get_meta("xfs", [])
			for i in mini(xfs.size(), mmi.multimesh.instance_count):
				var xf: Transform3D = mmi.global_transform * (xfs[i] as Transform3D)
				var a := area_at(xf.origin)
				if a == "": continue
				if is_lug and i % 2 == 0: (luggage.get_or_add(a, []) as Array).append([mmi.multimesh, i])
				if is_wreck: (wrecks.get_or_add(a, []) as Array).append([mmi.multimesh, i, xf])
	for f in c.get("fires"):
		var a := area_at((f.light as Node3D).global_position)
		if a != "": (flames.get_or_add(a, []) as Array).append({ c = c, f = f })
	for s in c.get("signs"):
		var a := area_at((s.label as Node3D).global_position)
		if a != "": (signs.get_or_add(a, []) as Array).append({ c = c, s = s })

func _map_islands() -> void:
	var isl: Dictionary = L.islands
	var unknown := []
	for n in isl:
		var a: String = AD._area_by_name(n)
		if a == "": unknown.append(n)
		else: island_area[n] = a
	for n in unknown:
		var c: Vector2 = (isl[n] as Rect2).get_center()
		var best := INF; var ba := ""
		for k in island_area:
			var d := c.distance_to((isl[k] as Rect2).get_center())
			if d < best: best = d; ba = island_area[k]
		island_area[n] = ba

## which area a point belongs to: the island it is over (nearest floor height first), else the nearest island within 40 m
func area_at(p: Vector3) -> String:
	if L == null: return ""
	var best := ""; var bs := INF
	var q := Vector2(p.x, p.z)
	for n in L.islands:
		var r: Rect2 = L.islands[n]
		var d: float = AD._rect_dist(r, q)
		var dy: float = absf(p.y - float(L.heights.get(n, 0.0)))
		var s: float = d + (0.0 if dy < 6.0 else dy * 0.7) + (0.0 if d < 3.0 else 4.0)
		if s < bs: bs = s; best = n
	if bs > 40.0: return ""
	return island_area.get(best, "")

# ------------------------------------------------------------------ liberation
func is_liberated(a: String) -> bool:
	return lib.has(a)

func _liberate(a: String, live: bool) -> void:
	if lib.has(a): return
	lib[a] = true; lib_t[a] = t
	if debug: print("[liberation] %s liberated (%s)" % [a, "live" if live else "restored"])
	if Snd.director and Snd.director.get("calm_areas") != null: Snd.director.calm_areas[a] = true
	for b in beds.get(a, []):
		var p := b as AudioStreamPlayer3D
		if live: create_tween().tween_property(p, "volume_db", -60.0, 5.0).finished.connect(p.stop)
		else: p.stop()
	var pp: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	# the fires, nearest first when it happens in front of Vesk
	var fl: Array = fires.get(a, [])
	if live: fl = fl.duplicate(); fl.sort_custom(func(x, y): return (x as Node3D).global_position.distance_to(pp) < (y as Node3D).global_position.distance_to(pp))
	for i in fl.size():
		var gp := fl[i] as GPUParticles3D
		if not live: gp.emitting = false; gp.visible = false; continue
		var wg: WeakRef = weakref(gp)     # fix165: weak (a lambda that captures a node errors "capture was freed" if a reload frees it first)
		get_tree().create_timer(0.6 + i * 0.18, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
			var g: GPUParticles3D = wg.get_ref()
			if g == null: return
			g.emitting = false
			if g.global_position.distance_to(Game.player.global_position if Game.player else g.global_position) < 30.0 and i % 3 == 0:
				Snd.at("os_hiss", g.global_position, -10.0))
	for h in hazes.get(a, []): (h as Node3D).visible = false
	for e in flames.get(a, []):
		var c: Node = e.c
		var f: Dictionary = e.f
		(c.fires as Array).erase(f)       # chaos.gd stops flickering it
		var li := f.light as OmniLight3D
		if live: create_tween().tween_property(li, "light_energy", 0.0, 2.5).finished.connect(func(): li.visible = false)
		else: li.visible = false
	for s in smokes.get(a, []): thin(s as GPUParticles3D)
	for fv in columns.get(a, []):
		var m := (fv as FogVolume).material as ShaderMaterial
		var d0: float = m.get_shader_parameter("density") if m.get_shader_parameter("density") != null else 1.6
		if live: create_tween().tween_method(func(v: float): m.set_shader_parameter("density", v), d0, d0 * 0.22, 9.0)
		else: m.set_shader_parameter("density", d0 * 0.22)
		m.set_shader_parameter("emit_strength", 0.03)
	for e in signs.get(a, []):
		(e.c.signs as Array).erase(e.s)
		(e.s.label as Label3D).modulate = e.s.col
	for g in luggage.get(a, []): _hide_instance(g[0], g[1])
	for w in wrecks.get(a, []): _reopen_stall(a, w, live)
	# the lamps come back on (one after another when it happens live)
	lamps = lamps.filter(func(x): return is_instance_valid(x.l))     # a gate or barrier that went away took its lamp along
	var mine: Array = lamps.filter(func(x): return x.area == a)
	if live: mine.sort_custom(func(x, y): return (x.l as Node3D).global_position.distance_to(pp) < (y.l as Node3D).global_position.distance_to(pp))
	for i in mine.size():
		var lm: Dictionary = mine[i]
		if not live: lm.k = 1.0; _apply_lamp(lm); continue
		lm.sput = 99.0      # no more sputtering
		get_tree().create_timer(1.2 + i * 0.12, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
			if not is_instance_valid(lm.l): return
			lm.k = 1.25; _apply_lamp(lm)          # a little pop of over-brightness, then settle
			create_tween().tween_method(func(v: float): lm.k = v; _apply_lamp(lm), 1.25, 1.0, 0.6)
			if i < 4 and (lm.l as Node3D).global_position.distance_to(Game.player.global_position if Game.player else Vector3.ZERO) < 35.0:
				Snd.at("mast_relay_click", (lm.l as Node3D).global_position, -6.0))
	pending.append([a, live])
	if live and Game.hud and Game.hud.has_method("toast_small") and AREAS[a].title != "":
		get_tree().create_timer(3.6, not preload("res://scripts/level/f973/f973.gd").ON).timeout.connect(func(): if Game.hud: Game.hud.toast_small("%s %s BREATHING AGAIN" % [AREAS[a].title, preload("res://scripts/level/text495/text495.gd").area_verb(AREAS[a].title)], Color(0.6, 1.0, 0.7)))

## smoke over a dead fire: fewer puffs, paler, a wisp
static func thin(s: GPUParticles3D) -> void:
	s.amount_ratio = 0.3
	var pm := s.process_material as ParticleProcessMaterial
	if pm and pm.color_ramp is GradientTexture1D:
		var gr := (pm.color_ramp as GradientTexture1D).gradient
		if gr and gr.get_point_count() == 3:
			gr.colors = PackedColorArray([Color(0.8, 0.79, 0.77, 0), Color(0.72, 0.71, 0.7, 0.35), Color(0.95, 0.95, 0.95, 0)])

## a wrecked stall is set back up: the wreck goes, a stall pops up in its place (no collision, like the wreck)
var _stall_scenes := {}
func _reopen_stall(a: String, w: Array, live: bool) -> void:
	var mm: MultiMesh = w[0]
	var xf: Transform3D = w[2]
	_hide_instance(mm, w[1])
	var path: String = STALLS[(int(absf(xf.origin.x * 7.0 + xf.origin.z * 3.0))) % STALLS.size()]
	if not ResourceLoader.exists(path): return
	if not _stall_scenes.has(path): _stall_scenes[path] = load(path)
	var n: Node3D = (_stall_scenes[path] as PackedScene).instantiate()
	L.add_child(n)
	n.global_position = xf.origin
	n.rotation.y = G780.facing(xf)
	ChaosS._fit(n, 2.6)
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 120.0
		if lite: (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("stall_for", a)
	G710.opened(n)
	if live and R234.stall(self, n, xf.origin): pass
	elif live:
		var s := n.scale
		n.scale = Vector3(s.x, s.y * 0.05, s.z)
		var tw := create_tween(); tw.tween_interval(2.0 + randf() * 1.5)
		tw.tween_property(n, "scale", s, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# its keeper comes back to it
	(pending as Array).append(["keeper", a, xf.origin, live])

var hidden := {}                # "<multimesh id>:<index>" -> true
func _hide_instance(mm: MultiMesh, i: int) -> void:
	hidden["%d:%d" % [mm.get_instance_id(), i]] = true
	D506.put(mm, i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), mm.get_instance_transform(i).origin))

func _apply_lamp(lm: Dictionary) -> void:
	if is_instance_valid(lm.l): (lm.l as Light3D).light_energy = lm.base * lm.k

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	t += dt
	if not scanned:
		if G780.look_now(): scan_t = 0.0      # g780: a Continue looks at once, while the title still covers
		scan_t -= dt
		if scan_t <= 0.0 and (Engine.get_process_frames() > 30 or preload("res://scripts/level/o1073/o1073.gd").ON and G780.look_now()) and Game.level and Game.level.is_inside_tree(): _scan()
		return
	if _h241: return
	if _reread and t > 2.0:      # g780: a lamp still settling when an early look saw it is judged from here, as when the look came at 1.2 s
		_reread = false
		for c in lamp_probe: if is_instance_valid(c.l): c.base = (c.l as Light3D).light_energy
		lamp_probe = lamp_probe.filter(func(c): return c.base > 0.05)
	if lamp_probe.size() > 0 and t > 3.0: _settle_lamps()
	poll_t -= dt
	if poll_t <= 0.0:
		poll_t = 1.0
		_poll()
	if crowd == null or not is_instance_valid(crowd): _find_crowd()
	if crowd and crowd.get("ready_") == true:
		if not pending.is_empty(): _flush_pending()
		_tag_people()
		_cheers(dt)
		_tips(dt)
	if not lite: _lamps(dt)
	if test > 0: _test(dt)
	if shot and Game.hud: Game.hud.visible = false

var shot := OS.get_cmdline_user_args().has("--liberation-shot")    # debug: no HUD, for before/after screenshots

## restores: zones the save says are done (Continue, --story-from, --liberate=)
func _poll() -> void:
	# the lamps only brown out while the panic is on (it is hidden during the quiet intro morning)
	var pv := _panic_on()
	if pv != panic_on:
		panic_on = pv
		for lm in lamps: lm.k = 1.0 if (lib.has(lm.area) or not pv) else BROWN; _apply_lamp(lm)
	for a in AREAS:
		if not lib.has(a) and Game.is_complete(AREAS[a].zone): _liberate(a, false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--liberate="):
			for a in arg.substr(11).split(","):
				for k in AREAS:
					if (a == k or a == "all") and not lib.has(k): _liberate(k, false)

const G780 := preload("res://scripts/level/g780/g780.gd")
var _reread := false
func _panic_on() -> bool:
	var panic: Node = L.get_node_or_null("Panic") if L else null
	return panic != null and (panic as Node3D).visible

func _find_crowd() -> void:
	if L == null or Engine.get_process_frames() % 60 != 0: return
	var panic: Node = L.get_node_or_null("Panic")
	if panic: crowd = panic.get_node_or_null("Crowd")

## lamps that kept their energy since the first look are ours to dim; anything that changed is someone else's
func _settle_lamps() -> void:
	var dim: Array = []
	for c in lamp_probe:
		if not is_instance_valid(c.l) or absf((c.l as Light3D).light_energy - c.base) > 0.001: continue
		c.k = 1.0 if (lib.has(c.area) or not panic_on) else BROWN
		c.ph = randf() * 10.0; c.sput = randf_range(2.0, 9.0)
		lamps.append(c)
		if c.k < 1.0 and F757.resumed(): c.sput = maxf(c.sput, F757.EASE + 1.0); dim.append(c)      # f757: eased down
		else: _apply_lamp(c)
	if not dim.is_empty(): create_tween().tween_method(_dim.bind(dim), 1.0, BROWN, F757.EASE)
	lamp_probe.clear()
	if debug: print("[liberation] %d lamps" % lamps.size())

## f757: after a Continue the browned-out lamps ease down (an area freed meanwhile has its own way back up)
const F757 := preload("res://scripts/level/f757/f757.gd")
func _dim(v: float, dim: Array) -> void:
	for lm in dim: if not lib.has(lm.area): lm.k = v; _apply_lamp(lm)

## lamps near Vesk in areas the bots still hold sputter now and then (15 times a second, only the close ones)
func _lamps(dt: float) -> void:
	lamp_t -= dt
	if lamp_t > 0.0 or Game.player == null or not panic_on: return
	lamp_t = 1.0 / 15.0
	var pp: Vector3 = Game.player.global_position
	var gone := false
	for lm in lamps:
		if lib.has(lm.area): continue
		if not is_instance_valid(lm.l): gone = true; continue
		lm.sput -= 1.0 / 15.0
		if lm.sput > 0.6: continue
		if lm.sput <= 0.0:
			lm.sput = randf_range(3.0, 11.0); lm.k = BROWN; _apply_lamp(lm); continue
		if (lm.l as Node3D).global_position.distance_squared_to(pp) > 45.0 * 45.0 or preload("res://scripts/level/a11y495/a11y495.gd").calm(): continue   # a11y495: reduced flashing, no sputter
		lm.k = BROWN * (0.15 if randf() < 0.5 else 1.15)
		_apply_lamp(lm)
	if gone: lamps = lamps.filter(func(x): return is_instance_valid(x.l))

# ------------------------------------------------------------------ the people
func _layer_for(island: String) -> int:
	if not L.islands.has(island): return -1
	var y: float = L.heights.get(island, 0.0)
	var c: Vector2 = (L.islands[island] as Rect2).get_center()
	for i in crowd.layers.size():
		var ly: Dictionary = crowd.layers[i]
		if absf(float(ly.y) - y) < 0.06 and (ly.rect as Rect2).has_point(c): return i
	return -1

func _flush_pending() -> void:
	var list := pending.duplicate(); pending.clear()
	G710.settle(crowd)
	for e in list:
		if e[0] == "keeper":
			if e[3] and R234.keeper(self, e[1], e[2]): continue
			if e[3]: get_tree().create_timer(3.2, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_keeper.bind(e[1], e[2], true))
			else: _keeper(e[1], e[2], false)
			continue
		var a: String = e[0]; var live: bool = e[1]
		if live and R234.take(self, a): continue
		var n := Device.scale(3)
		for isl in AREAS[a].islands:
			var li := _layer_for(isl)
			if li < 0: continue
			for k in n:
				if live: get_tree().create_timer(1.5 + k * 0.9 + rng.randf() * 0.6, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_returner.bind(a, li, isl, true))
				else: _returner(a, li, isl, false)

## someone who hid from the bots comes back out: a cower, a nervous look round, then a slow sneak back in
func _returner(a: String, li: int, isl: String, live: bool) -> void:
	if crowd == null or not is_instance_valid(crowd): return
	var p: Dictionary = crowd._spawn({ layer = li, rect = (L.islands[isl] as Rect2).grow(-1.5) }, "roam")
	if p.is_empty(): return
	p.lib = true; p.area = a; p.area_home = p.home
	if live:
		p.creep = true
		crowd._react(p, "cower", rng.randf_range(1.2, 2.6))

## a stall's keeper (a mole shopkeeper) back behind the counter, milling about the stall
func _keeper(a: String, at: Vector3, live: bool) -> void:
	var best := -1; var bd := INF
	for i in crowd.layers.size():
		var ly: Dictionary = crowd.layers[i]
		var d := absf(float(ly.y) - at.y)
		if (ly.rect as Rect2).has_point(Vector2(at.x, at.z)) and d < bd: bd = d; best = i
	if best < 0 or bd > 1.0: return
	var p: Dictionary = crowd._spawn({ layer = best, rect = Rect2(at.x - 2.5, at.z - 2.5, 5, 5) }, "roam", "cit_mole")
	if p.is_empty(): return
	p.lib = true; p.area = a; p.area_home = p.home; p.keeper = true
	if live: p.creep = true; crowd._react(p, "look", rng.randf_range(0.8, 1.6))

## who lives in a liberated area (looked at in slices, a few people a frame)
var _tag_i := 0
func _tag_people() -> void:
	var people: Array = crowd.people
	if people.is_empty(): return
	for k in mini(8, people.size()):
		_tag_i = (_tag_i + 1) % people.size()
		var p: Dictionary = people[_tag_i]
		if not p.has("area_home") or p.area_home != p.home:
			p.area_home = p.home
			var ly: Dictionary = crowd.layers[p.layer]
			var c: Vector2 = (p.home as Rect2).get_center()
			p.area = area_at(Vector3(c.x, float(ly.y), c.y))
		var want: bool = lib.has(p.area) and p.role != "evac"
		if want != p.get("lib", false): p.lib = want

func _bots_near(pp: Vector3, r: float) -> bool:
	for b in crowd.bots:
		if (b as Vector3).distance_squared_to(pp) < r * r: return true
	return false

## as Vesk walks through a liberated area, someone now and then stops to wave, hop or cheer at him
func _cheers(dt: float) -> void:
	voice_cd -= dt
	cheer_gap -= dt
	if cheer_gap > 0.0 or Game.player == null or Game.input_locked: return
	if preload("res://scripts/level/afk301/afk301.gd").no_cheers(): return     # afk301: nobody at the controls, nobody stops to cheer
	cheer_gap = 0.25
	var pp: Vector3 = Game.player.global_position
	if not lib.has(area_at(pp)) or _bots_near(pp, 20.0): return
	var cands: Array = []
	for p in crowd.people:
		if not p.get("lib", false) or not p.active or p.get("tipper", false): continue
		if p.state != "react" and p.state != "walk": continue
		if p.get("creep", false) or float(p.get("cheer_at", -1e9)) > t: continue
		var d: float = (p.pos as Vector3).distance_to(pp)
		if d > 2.0 and d < 9.0 and absf(p.pos.y - pp.y) < 2.5: cands.append(p)
	if cands.is_empty(): return
	cands.sort_custom(func(x, y): return (x.pos as Vector3).distance_to(pp) < (y.pos as Vector3).distance_to(pp))
	var p: Dictionary = cands[rng.randi() % mini(3, cands.size())]
	_greet(p, true)
	cheer_gap = preload("res://scripts/level/l1142/l1142.gd").gap(lib_t.get(area_at(pp), 0.0), t, rng.randf_range(1.6, 4.2))      # l1142: rarer once the joy has worn off
	# sometimes a neighbour joins in a moment later
	if cands.size() > 1 and rng.randf() < 0.3:
		var q: Dictionary = cands[0] if cands[0] != p else cands[1]
		get_tree().create_timer(rng.randf_range(0.35, 0.8), not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): _greet(q, false))

func _greet(p: Dictionary, may_speak: bool) -> void:
	if not p.active or (p.state != "react" and p.state != "walk"): return
	p.cheer_at = t + rng.randf_range(25.0, 50.0)
	var anims := ["wave", "hop", "shout", "wave", "hop", "look"]
	anims.erase(last_anim)
	var an: String = anims[rng.randi() % anims.size()]
	if an == "look": an = "wave" if rng.randf() < 0.6 else "look"   # a nod-and-look now and then, not always a big wave
	last_anim = an
	crowd._react(p, an, rng.randf_range(1.1, 2.6))
	if not may_speak or voice_cd > 0.0 or voice.playing or rng.randf() > 0.45: return
	if Snd.get("voice_player") and Snd.voice_player and Snd.voice_player.playing: return
	var cb = crowd.get("bark_player")
	if cb and (cb as AudioStreamPlayer3D).playing: return
	var who: String = BARK.get(p.species, "frog")
	var ids := []
	for i in range(1, 4):
		for pre in ["lib_%s_thanks_%d", "panic_%s_cheer_%d"]:
			var id: String = pre % [who, i]
			if ResourceLoader.exists(Snd.vpath(id)): ids.append(id)
	ids = preload("res://scripts/level/l858/l858.gd").fresh(ids)     # l858: after the boss, no fight cries and nothing twice in 150 s
	if ids.is_empty(): return
	_say(p, preload("res://scripts/level/repeat271/repeat271.gd").pick_line(ids, ids[rng.randi() % ids.size()]), -2.0)   # repeat271: no line twice in 90 s
	voice_cd = rng.randf_range(6.0, 11.0)

func _say(p: Dictionary, id: String, db := 0.0) -> float:
	var path := Snd.vpath(id)
	if not ResourceLoader.exists(path) or not preload("res://scripts/level/bark388/bark388.gd").world_ok(id): return 0.0   # bark388
	voice.stream = load(path); voice.volume_db = db + preload("res://scripts/level/vo282/vo282.gd").db(id); voice.pitch_scale = rng.randf_range(0.97, 1.04)
	voice.global_position = (p.pos as Vector3) + Vector3(0, 1.5, 0)
	voice.play(); preload("res://scripts/level/l978/l978.gd").spoke(voice, id)     # l978: the others know
	var txt: String = preload("res://scripts/level/a11y500/a11y500.gd").words(id, Snd.subtitle(id) if Snd.has_method("subtitle") else "")   # a11y500: the cheers' words too
	if txt != "" and Game.player and preload("res://scripts/level/a11y500/a11y500.gd").heard(voice, (p.pos as Vector3).distance_to(Game.player.global_position), db):   # a11y500: was < 12 m
		Snd.line_started.emit(id, WHO.get(BARK.get(p.species, ""), "citizen"), txt)
	return voice.stream.get_length()

# ------------------------------------------------------------------ the grateful citizen's tip (once per area)
func tipped(a: String) -> bool:
	return Game.is_collected("tip", a)

func _tips(dt: float) -> void:
	if not tipping.is_empty(): _tip_step(dt); return
	tip_check -= dt
	if tip_check > 0.0 or Game.player == null or Game.input_locked: return
	tip_check = 1.0
	var pp: Vector3 = Game.player.global_position
	var a := area_at(pp)
	if a == "" or not lib.has(a) or AREAS[a].who == "" or tipped(a): return
	if t - float(lib_t.get(a, -100.0)) < 8.0 or _bots_near(pp, 25.0): return
	if Snd.get("voice_player") and Snd.voice_player and Snd.voice_player.playing: return
	if _busy(): return
	# the citizen turns up a little way off, on Vesk's floor, and jogs over
	var best := -1; var bd := INF
	for i in crowd.layers.size():
		var ly: Dictionary = crowd.layers[i]
		var d := absf(float(ly.y) - pp.y)
		if (ly.rect as Rect2).has_point(Vector2(pp.x, pp.z)) and d < bd: bd = d; best = i
	if best < 0 or bd > 1.2: return
	var ring := Rect2(pp.x - 12, pp.z - 12, 24, 24)
	var p: Dictionary = {}
	if O742.ON:      # o742: whoever gave up last time tries again, not one more citizen every time
		p = O742.again(crowd, _gave_up, SPECIES[AREAS[a].who], best, ring, pp)
		if p.is_empty() and O742.waiting(_gave_up, SPECIES[AREAS[a].who]) >= O742.MOST: return
	for k in (4 if p.is_empty() else 0):
		p = crowd._spawn({ layer = best, rect = ring }, "roam", SPECIES[AREAS[a].who])
		if p.is_empty(): continue
		if (p.pos as Vector3).distance_to(pp) > 6.0 and preload("res://scripts/level/l949/l949.gd").tip_ok(p.pos): break      # l949: out of sight
		_drop_person(p); p = {}
	if p.is_empty(): return
	p.lib = true; p.area = a; p.area_home = p.home; p.tipper = true
	tipping = { area = a, home = p.home, p = p, t = 0.0, path_t = 0.0, said = false, paid = false }
	if debug: print("[liberation] tip in %s from a %s" % [a, AREAS[a].who])

## a story fight or set piece is on, or a side job is running (the Pop-Up Gallery is in the docks): no tip now
func _busy() -> bool:
	if Game.story and Game.story.get("active") == true: return true
	if preload("res://scripts/level/jobs498/jobs498.gd").city(): return true
	var jobs: Node = Game.main.get_node_or_null("SideJobs") if Game.main else null
	var r = jobs.get("run") if jobs else null
	return r is Dictionary and not r.is_empty()

func _drop_person(p: Dictionary) -> void:
	(crowd.people as Array).erase(p)
	if is_instance_valid(p.node): p.node.queue_free()

func _tip_step(dt: float) -> void:
	var tp: Dictionary = tipping
	var p: Dictionary = tp.p
	tp.t += dt
	if Game.player == null or not is_instance_valid(p.node): tipping = {}; return
	var pp: Vector3 = Game.player.global_position
	var d: float = (p.pos as Vector3).distance_to(pp)
	if not tp.said:
		if d > 34.0 or tp.t > 25.0 or _bots_near(pp, 18.0) or _busy():
			L763.tip_over(p, tp)
			if O742.ON: _gave_up.append(p)      # (still a tipper: the calm-life passes leave him alone until then)
			else: p.tipper = false
			tipping = {}; tip_check = 6.0; return   # Vesk moved on: another time
		if (d < 2.6 or L763.tip_near(crowd, p, d)) and preload("res://scripts/level/voice498/voice498.gd").citizen_ok() and not (Snd.voice_player and Snd.voice_player.playing and not OS.get_cmdline_user_args().has("--no-dodger199-voice")):   # dodger199: not over a cast line
			tp.said = true; tp.t = 0.0
			crowd._react(p, "wave", 4.0)
			var len := _say(p, preload("res://scripts/level/roam496/roam496.gd").tip_line(AREAS[tp.area].who, tp.area), 1.0)   # roam496: a thank-you when the thing is already found
			tp.pay_at = clampf(len * 0.35, 0.8, 2.0)
			return
		if (d < 2.6 or L763.tip_near(crowd, p, d)) and L827.tip_wait(crowd, p): return      # l827: wait for a quiet moment standing
		tp.path_t -= dt
		if (tp.path_t <= 0.0 or p.state != "walk") and p.state != "cower" and tp.t > 0.6:
			tp.path_t = 1.2
			p.home = Rect2(pp.x - 2.0, pp.z - 2.0, 4.0, 4.0); p.area_home = p.home   # if it stops on the way, it heads for Vesk again
			var ly: Dictionary = crowd.layers[p.layer]
			var to: Vector2i = crowd._nearest_walk(ly, pp)
			if to.x < 0: return
			p.dest = to; p.want_path = true; p.state = "walk"; p.speed = 3.8
			crowd._play(p, "run2", 0.2, 0.8)
		return
	# face Vesk while talking, pay out, then wander off as an ordinary citizen
	p.state = "react"; p.t = maxf(p.t, 0.5)
	if not tp.paid and tp.t >= tp.pay_at:
		tp.paid = true
		var n: int = AREAS[tp.area].tip
		if Game.combat and Game.combat.has_method("drop_nuts"): Game.combat.drop_nuts((p.pos as Vector3) + Vector3(0, 1.3, 0), n)
		else: Game.add_nuts(n * 10)
		Game.data.collected["%s:tip:%s" % [Game.data.level, tp.area]] = true
		Game.save()
		Snd.at("coin_burst", p.pos, -6.0)
		if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small("A TIP FROM A GRATEFUL %s" % String(WHO[AREAS[tp.area].who]).to_upper(), Color(1.0, 0.85, 0.4))
		if debug or test > 0: print("[liberation] tip paid in %s: %d sprockets" % [tp.area, n * 10])
	if tp.paid and tp.t > tp.pay_at + 2.5:
		L763.tip_over(p, tp); p.tipper = false; crowd._react(p, "hop", 1.0); tipping = {}

# ------------------------------------------------------------------ headless check (--liberation-test=1|2)
var _ts := 0
var _tt := 0.0
var _fail := 0
var _nuts0 := 0
func _check(ok: bool, what: String) -> void:
	print("[liberation-test] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok: _fail += 1

func _state(a: String) -> Dictionary:
	var fire_on := 0; var fl_on := 0; var lamp_low := 0; var lib_people := 0; var wreck_on := 0
	for f in fires.get(a, []): if (f as GPUParticles3D).emitting: fire_on += 1
	for e in flames.get(a, []): if (e.c.fires as Array).has(e.f): fl_on += 1
	for lm in lamps: if lm.area == a and lm.k < 0.99: lamp_low += 1
	for w in wrecks.get(a, []): if not hidden.has("%d:%d" % [(w[0] as MultiMesh).get_instance_id(), w[1]]): wreck_on += 1
	if crowd: for p in crowd.people: if p.get("area", "") == a and p.get("lib", false): lib_people += 1
	var music: bool = Snd.director != null and (Snd.director.calm_areas as Dictionary).has(a)
	return { fires = fire_on, flames = fl_on, lamps_low = lamp_low, people = lib_people, wrecks = wreck_on, music = music, lib = lib.has(a) }

func _test(dt: float) -> void:
	_tt += dt
	if crowd == null or crowd.get("ready_") != true or lamp_probe.size() > 0 or _tt < 4.0: return
	match _ts:
		0:
			_ts = 1; _tt = 0.0
			for a in AREAS:
				var s := _state(a)
				print("[liberation-test] before %s %s" % [a, s])
				if test == 1:
					_check(not s.lib and (s.fires + s.flames + s.lamps_low + s.wrecks > 0 or a == "yard" or a == "mast"), "%s starts in a panic" % a)
				else:
					_check(s.lib and s.music and s.fires == 0 and s.flames == 0 and s.lamps_low == 0 and s.wrecks == 0, "%s restored from the save" % a)
					if a == "plaza": _check(tipped(a), "plaza tip remembered")
			if test == 1:
				for a in AREAS: Game.complete(AREAS[a].zone)   # as the story does when a zone is cleared
		1:
			if test == 2:
				# a tip never comes twice: stand in the plaza a while
				Game.player.global_position = Vector3(0, 0.2, 36); _nuts0 = Game.nuts()
				_ts = 3; _tt = 0.0; return
			if _tt < 12.0: return
			for a in AREAS:
				var s := _state(a)
				print("[liberation-test] after %s %s" % [a, s])
				_check(s.lib and s.music and s.fires == 0 and s.flames == 0 and s.lamps_low == 0 and s.wrecks == 0, "%s liberated" % a)
				if AREAS[a].islands.size() > 0 and L.islands.has(AREAS[a].islands[0]): _check(s.people > 0, "%s has liberated citizens (%d)" % [a, s.people])
			Game.player.global_position = Vector3(0, 0.2, 36); _nuts0 = Game.nuts()
			_ts = 2; _tt = 0.0
		2:
			if Game.player.global_position.distance_to(Vector3(0, 0.2, 36)) > 3.0: Game.player.global_position = Vector3(0, 0.2, 36)
			if tipped("plaza") and tipping.is_empty():
				_check(true, "plaza tip paid (%d nuts before, %d after pickups)" % [_nuts0, Game.nuts()])
				Game.save(); _finish(); return
			if _tt > 40.0: _check(false, "plaza tip paid in 40 s (tipping %s)" % [not tipping.is_empty()]); _finish()
		3:
			Game.player.global_position = Vector3(0, 0.2, 36)
			if not tipping.is_empty(): _check(false, "no second tip in the plaza"); _finish(); return
			if _tt > 15.0: _check(true, "no second tip in the plaza"); _finish()

func _finish() -> void:
	print("[liberation-test] done: %s (%d failed)" % ["PASS" if _fail == 0 else "FAIL", _fail])
	get_tree().quit(0 if _fail == 0 else 1)
