extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## Adaptive audio for Skyharbor (installed by main.gd like every system; registers itself as Snd.director).
## - Works out which area the hero is in from Game.level.islands (island name -> area, unknown islands
##   take the area of the nearest known one), with a short hysteresis so borders don't flap.
## - Music: while Snd.music("skyharbor") is asked for, plays the area's theme (audio/music/area_<area>)
##   and crossfades between themes as the hero moves (frantic panic themes while the city is under attack,
##   the calmer area_<a>_calm themes once the Crane Bot is down or with `-- --calm-music`); when live bots are close it swaps to the area's
##   combat track with an alert stinger, and back a few seconds after the fight. The Crew Chief fight gets
##   its own brassy march (audio/music/boss_chief, art/music_chief.py) that lifts when it calls in its
##   reinforcements at half health; `--no-chief-music` keeps the area's combat track.
## - Ambience: one looping bed per area (audio/sfx/amb_<area>), each faded by distance to that area's
##   islands, plus random positional one-shots (birds, gulls, horns, clanks), more wind up high, and
##   per-area reverb on the World bus.
## - Hero feel: jetpack thruster loop from the flames, air rush when falling fast, grind pitch from rail
##   speed, footstep surface per area/island, heavy landing layers.
## - Events: zone clear / unlock / secret stingers, bot death variety.
## Debug: `-- --audio-debug` prints the state every 2 s; `-- --audio-test` runs a quick check and quits.
const S498 := preload("res://scripts/level/spike498/spike498.gd")

const AREAS := {
	"junkyard": {"combat": "combat_b", "surface": "gravel", "amb_db": -7.0, "verb": 0.14,
		"shots": [["os_chime", -4.0], ["os_clank", -8.0], ["gull_call", -12.0], ["os_creak", -10.0], ["os_scrap_fall", -6.0]]},
	"plaza": {"combat": "combat_a", "surface": "stone", "amb_db": -8.0, "verb": 0.09,
		"shots": [["os_pigeons", -6.0], ["os_horn", -8.0], ["gull_call", -8.0], ["os_bell", -12.0], ["os_flock", -6.0], ["os_tram", -8.0], ["os_leaves", -10.0]]},
	"terrace": {"combat": "combat_b", "surface": "stone", "amb_db": -8.0, "verb": 0.1,
		"shots": [["os_bell", -6.0], ["os_pigeons", -8.0], ["os_chime", -10.0], ["os_cart", -5.0], ["os_kettle", -7.0]]},
	"gardens": {"combat": "combat_a", "surface": "grass", "amb_db": -6.0, "verb": 0.05,
		"shots": [["os_bird1", -3.0], ["os_bird2", -3.0], ["os_bird1", -6.0], ["os_pigeons", -10.0], ["os_flock", -4.0], ["os_leaves", -4.0], ["os_bees", -6.0]]},
	"docks": {"combat": "combat_b", "surface": "wood", "amb_db": -7.0, "verb": 0.07,
		"shots": [["gull_call", -4.0], ["os_creak", -4.0], ["os_horn", -6.0], ["os_gust", -8.0], ["os_winch", -5.0]]},
	"mast": {"combat": "combat_a", "surface": "metal", "amb_db": -6.0, "verb": 0.04,
		"shots": [["os_gust", -2.0], ["gull_call", -8.0], ["os_horn", -10.0], ["os_antenna", -6.0], ["os_flagsnap", -5.0]]},
	"yard": {"combat": "combat_c", "surface": "metal", "amb_db": -6.0, "verb": 0.18,
		"shots": [["os_clank", -2.0], ["os_hiss", -3.0], ["os_clank", -6.0], ["os_horn", -12.0], ["os_hammer", -3.0]]},
}
## island name (exact, then prefix, in this order) -> area
const ISLAND_AREA := [["junkyard", "junkyard"], ["junk", "junkyard"], ["causeway_2", "yard"], ["causeway", "plaza"],
	["plaza", "plaza"], ["vault", "plaza"], ["terrace", "terrace"], ["market", "terrace"], ["tier4", "gardens"], ["tier", "terrace"],
	["garden", "gardens"], ["promenade", "gardens"], ["pier", "docks"], ["dock", "docks"], ["cargo", "docks"],
	["hive", "gardens"], ["conservatory", "gardens"], ["grove", "gardens"], ["bazaar", "terrace"], ["tea", "terrace"],
	["lantern", "terrace"], ["chime", "terrace"], ["wash", "terrace"], ["depot", "docks"], ["berth", "docks"],
	["foundry", "yard"], ["gallery", "mast"], ["mast", "mast"], ["dish", "mast"], ["yard", "yard"], ["arena", "yard"], ["crane", "yard"]]
## island name prefix -> footstep surface (beats the area default)
const ISLAND_SURFACE := [["hive", "grass"], ["plaza_park", "grass"], ["park", "grass"], ["tea", "wood"], ["lantern", "wood"], ["berth", "wood"], ["junk_raft", "wood"],
	["junk_hull", "metal"], ["promenade", "wood"], ["pier", "wood"], ["tier4", "grass"], ["gallery", "metal"],
	["dish", "metal"], ["mast", "metal"], ["causeway", "metal"]]

var island_area := {}       # island name -> area
var island_count := -1
var area := ""              # settled area (music follows this)
var cand := ""
var cand_t := 0.0
var combat := false
var combat_t := 0.0         # seconds with / without bots near (towards switching)
var alert_cd := 0.0
var beds := {}              # area -> AudioStreamPlayer
var bed_w := {}
var shot_t := 3.0
var tick := 0.0
var cur_island := ""
var weights := {}
var debug := false
var verb := 0.08
var verb_extra := 0.0       # added on top by audio_space.gd (wetter under roofs and in tunnels)
var cover := 0.0            # 0..1, how covered the hero is (audio_space.gd): less wind under a roof
var prev_swing := false
var prev_hook = null
var emit_t := 1.0
var turbines_done := false
var chat_t := 2.0
const H495 := preload("res://scripts/level/hurt495/hurt495.gd")
var lowpass := 20500.0
var fountain_done := false
var boss_phase2 := false
var calm := false           # the Crane Bot is down: the panic themes give way to the calmer area_<a>_calm ones
var calm_areas := {}        # areas Vesk has liberated (systems/liberation.gd): their calm theme plays already
var cut_id := ""
var listen_pos := Vector3.ZERO
var listen_area := ""
var last_kill_t := -99.0
var last_clear_t := -99.0
var flyby: AudioStreamPlayer3D
var flyby_t := 25.0
var flyby_a := Vector3.ZERO
var flyby_b := Vector3.ZERO
var flyby_k := 0.0

const O803 := preload("res://scripts/level/o803/o803.gd")     # o803: the first look for sound players from a list

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Snd.director = self
	var args := OS.get_cmdline_user_args()
	debug = args.has("--audio-debug")
	calm = args.has("--calm-music")
	Game.zone_cleared.connect(_on_zone_cleared)
	Game.item_unlocked.connect(func(_id): Snd.sting("sting_unlock", -2.0, preload("res://scripts/level/musicint389/musicint389.gd").fight_sting_duck(9.0)))   # musicint389
	Game.collectible_found.connect(_on_found)
	Game.bot_killed.connect(_on_bot_killed)
	Game.zone_entered.connect(_on_zone_entered)
	Game.cutscene_started.connect(func(id): cut_id = id)
	Game.player_respawned.connect(func(_p): Snd.play("area_whoosh", -12.0, 0.05, 0.5))
	Game.boss_started.connect(func(_n): Snd.sting("sting_alert", 0.0, 4.0, 1.0); alert_cd = 30.0; boss_phase2 = false; boss_last = false)
	Game.boss_defeated.connect(func(_n): boss_last = false)
	Game.boss_started.connect(func(n: String): if n == "CREW CHIEF": chief_fight = true)
	Game.boss_defeated.connect(func(n: String): if n == "CREW CHIEF": chief_fight = preload("res://scripts/level/chief423/chief423.gd").hold_march())   # chief423: the march sees the fight out
	Game.boss_health.connect(_on_boss_health)
	Game.boss_defeated.connect(func(n: String): if n == "CRANE BOT": calm = true)
	get_tree().node_added.connect(_on_node_added)
	O803.begin(get_tree())     # o803: the players already there; the rest are noted as they come
	for t in [0.5, 3.0]: get_tree().create_timer(t).timeout.connect(_route_all.bind(t > 1.0))
	if args.has("--audio-test"): _self_test.call_deferred()
	for a in args: if a.begins_with("--audio-mix="): _mix_capture.call_deferred(a.substr(12))
	if preload("res://scripts/systems/mix63_capture.gd").wanted(): _mix63_cap()   # mix63 debug capture
	for a in args: if a.begins_with("--audio-tour="): _tour.call_deferred(a.substr(13))

## Other systems' own players (area sounds, props) default to the Master bus, which skips the volume
## sliders, the reverb and the dialogue duck: route them into the mix.
func _on_node_added(n: Node) -> void:
	if n is AudioStreamPlayer3D or n is AudioStreamPlayer:
		O803.note(n)
		_route.call_deferred(n)
	elif n is CharacterBody3D and n.get_script() and (n.get_script() as Script).resource_path.ends_with("enemy_hornet.gd"):
		_hornet_hum.call_deferred(n)

## a quiet buzzing hover loop on every hornet
func _hornet_hum(n: Node) -> void:
	_attach(n, "drone_hum", -14.0, 2.5, 22.0, Vector3(0, 0.5, 0))
	var p: Node = n.get_node_or_null("SndLoop")
	if p: p.pitch_scale = randf_range(1.5, 1.75)

func _route_all(later := false) -> void:
	if later and preload("res://scripts/level/first506/first506.gd").ON:      # first506: the second look a few ms a frame
		for k in ["AudioStreamPlayer3D", "AudioStreamPlayer"]:
			var got: Variant = await preload("res://scripts/level/load501/load501.gd").all(get_tree().root, k, self)
			if got == null: return
			for n in got: if is_instance_valid(n): _route(n)
		return
	if O803.ON and not later:      # o803: from the list, no search
		for n in O803.take(get_tree()): _route(n)
		return
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _route(n)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false): _route(n)

func _route(n: Node) -> void:
	if not is_instance_valid(n) or Snd.is_ancestor_of(n): return
	if n is AudioStreamPlayer3D:
		var b := (n as AudioStreamPlayer3D).bus
		if b == &"Master" or b == &"SFX": (n as AudioStreamPlayer3D).bus = &"World"   # World feeds SFX: same slider, plus the area reverb
	elif n is AudioStreamPlayer:
		var p := n as AudioStreamPlayer
		if p.bus != &"Master": return
		var path := p.stream.resource_path if p.stream else ""
		p.bus = &"Voice" if path.contains("/voice/") else &"Amb"
	if n is AudioStreamPlayer and (n as AudioStreamPlayer).bus == &"Voice" and not Snd.extra_voices.has(n):
		Snd.extra_voices = Snd.extra_voices.filter(func(v): return is_instance_valid(v))
		Snd.extra_voices.append(n)

func _level_ok() -> bool:
	return Game.level != null and is_instance_valid(Game.level) and "islands" in Game.level \
		and Game.player != null and is_instance_valid(Game.player)

# ------------------------------------------------------------------ areas
func _map_islands() -> void:
	var isl: Dictionary = Game.level.islands
	island_count = isl.size()
	island_area.clear()
	var unknown := []
	for n in isl:
		var a := _area_by_name(n)
		if a == "": unknown.append(n)
		else: island_area[n] = a
	for n in unknown:
		var c: Vector2 = (isl[n] as Rect2).get_center()
		var best := INF; var ba := "plaza"
		for k in island_area:
			var d := c.distance_to((isl[k] as Rect2).get_center())
			if d < best: best = d; ba = island_area[k]
		island_area[n] = ba

static func _area_by_name(n: String) -> String:
	for p in ISLAND_AREA:
		if n == p[0]: return p[1]
	for p in ISLAND_AREA:
		if n.begins_with(p[0]): return p[1]
	return ""

static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()

## the island under (or nearest to) a point, and per-area distance weights
func _locate(pos: Vector3) -> String:
	var isl: Dictionary = Game.level.islands
	var p := Vector2(pos.x, pos.z)
	var hs: Dictionary = Game.level.heights if "heights" in Game.level else {}
	var best := ""; var best_d := INF; var best_k := INF
	var dist := {}
	for n in isl:
		var r: Rect2 = isl[n]
		var d := _rect_dist(r, p)
		var a: String = island_area.get(n, "plaza")
		dist[a] = minf(dist.get(a, INF), d)
		# among islands under the point, the deck closest below the hero wins (stacked decks)
		var h: float = hs.get(n, 0.0)
		var k := absf(pos.y - h) + (6.0 if h > pos.y + 1.0 else 0.0)
		if d < best_d - 0.5 or (d <= 0.0 and best_d <= 0.0 and k < best_k):
			best_d = d; best = n; best_k = k
	for a in AREAS:
		var d: float = dist.get(a, INF)
		weights[a] = pow(clampf(1.0 - d / 22.0, 0.0, 1.0), 1.5)
	if Amb196.on(): Amb196.blend(weights, dist, AREAS)   # amb196: wider, smoother crossfade between the area beds
	cur_island = best if best_d < 3.0 else ""
	if best_d < 14.0: return island_area.get(best, "")
	return ""

## footstep surface under the hero
## node-name keywords of what the hero stands on -> surface (props, walkways, area pieces)
const NAME_SURFACE := [["grass", "grass"], ["lawn", "grass"], ["hedge", "grass"], ["planter", "grass"], ["garden", "grass"],
	["moss", "grass"], ["soil", "grass"], ["plank", "wood"], ["wood", "wood"], ["crate", "wood"], ["bench", "wood"],
	["barrel", "wood"], ["pier", "wood"], ["boardwalk", "wood"], ["scrap", "gravel"], ["junk", "gravel"], ["gravel", "gravel"],
	["sand", "gravel"], ["stone", "stone"], ["brick", "stone"], ["tile", "stone"], ["rock", "stone"], ["fountain", "stone"],
	["stair", "stone"], ["metal", "metal"], ["steel", "metal"], ["grate", "metal"], ["catwalk", "metal"], ["walkway", "metal"],
	["container", "metal"], ["pipe", "metal"], ["crane", "metal"], ["girder", "metal"], ["platform", "metal"]]

## Floor steps: the ground pass (scripts/level/ground/ground.gd) gives every floor its area's material
## (cobbles, terracotta tiles, flagstones, boardwalk, lacquered timber, tread plate, concrete, scrap earth);
## the footstep follows the material under the hero, so the routes between areas sound like what they look
## like (cobbled viaduct, timber Lantern Bridge, steel gantries, concrete causeway). `--no-floor-steps`: off.
## ground.gd style index -> footstep set (DECK, JUNK, COBBLE, TERRA, FLAG, PLANKS, TREAD, CONCRETE, CURB, SAND, TIMBER)
const STYLE_SURFACE := ["metal", "gravel", "stone", "tile", "stone", "wood", "metal", "concrete", "stone", "stone", "wood"]
const F290 := preload("res://scripts/level/find290/find290.gd")
const GroundPass := preload("res://scripts/level/ground/ground.gd")
const Amb196 := preload("res://scripts/level/amb196/amb196.gd")
const Step204 := preload("res://scripts/level/step204/step204.gd")   # step204 (`--no-step204`)
const Surf221 := preload("res://scripts/level/surf221/surf221.gd")   # surf221 (`--no-surf221`)
const A672 := preload("res://scripts/level/a672/a672.gd")   # a672: beds and hum follow the city's outages (`--no-a672`)
const A674 := preload("res://scripts/level/a674/a674.gd")   # a674: the street thins with height and open drops, closes in between walls (`--no-a674`)
const A673 := preload("res://scripts/level/a673/a673.gd")   # a673: Continue starts on the freed area's calm theme (`--no-a673`)
const M518 := preload("res://scripts/level/music518/music518.gd")   # music518 (`--no-music518`)
const M239 := preload("res://scripts/level/music239/music239.gd")   # music239 handoffs (`--no-music239`)
var floor_steps := not OS.get_cmdline_user_args().has("--no-floor-steps")
var ground_mat := {}        # floor material -> footstep set
var ground_mats_t := 0.0

func _ground_mats() -> void:
	if not floor_steps or not ground_mat.is_empty(): return
	var now := Time.get_ticks_msec() / 1000.0
	if now < ground_mats_t: return
	ground_mats_t = now + 2.0
	var g: Node = Game.level.get_node_or_null("Ground")
	if g == null or g.get("mats") == null: return
	for k in g.mats: ground_mat[g.mats[k]] = _step_set(STYLE_SURFACE[k] if k < STYLE_SURFACE.size() else "metal")

## a footstep set that exists (new sets fall back to stone if their files are missing)
static func _step_set(s: String) -> String:
	return s if Snd.has_sound("step_" + s) else ("stone" if s in ["tile", "concrete"] else "metal")

func _surface_by_ray() -> String:
	var pl := Game.player
	var from: Vector3 = pl.global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.6, 0), 1, [pl.get_rid()])
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider == null: return ""
	var n: Node = hit.collider
	if floor_steps:
		_ground_mats()
		var m: Node = n
		for i in 3:
			if m == null or m == Game.level: break
			if m is GeometryInstance3D and (m as GeometryInstance3D).material_override != null \
					and ground_mat.has((m as GeometryInstance3D).material_override):
				return ground_mat[(m as GeometryInstance3D).material_override]
			m = m.get_parent()
	for i in 4:
		if n == null or n == Game.level: break
		var nm := String(n.name).to_lower()
		if not nm.begins_with("@"):
			for k in NAME_SURFACE:
				if nm.contains(k[0]): return k[1]
		n = n.get_parent()
	return ""

func surface() -> String:
	if not _level_ok(): return "metal"
	if Game.player.get("riding"): return "metal"
	var s221 := Surf221.surface_at(Game.player)   # surf221: lawns over decks, looks step204 has no opinion on (`--no-surf221`)
	if s221 != "": return s221
	var s204 := Step204.surface_at(Game.player)   # step204: the floor's own look first (sibling meshes, ground styles)
	if s204 != "": return s204
	var by_ray := _surface_by_ray()
	if by_ray != "": return by_ray
	if cur_island == "": return "metal"
	var h: float = Game.level.heights.get(cur_island, 0.0) if "heights" in Game.level else 0.0
	if absf(Game.player.global_position.y - h) > 2.5: return "metal"
	if floor_steps:
		var st := GroundPass._route_style(cur_island)   # the routes keep one floor end to end
		if st >= 0 and st < STYLE_SURFACE.size(): return _step_set(STYLE_SURFACE[st])
	for p in ISLAND_SURFACE:
		if cur_island.begins_with(p[0]): return p[1]
	var a: String = island_area.get(cur_island, "")
	return AREAS[a].surface if AREAS.has(a) else "metal"

## a landing: a footstep of the surface on top, and a heavy thump for big drops
func landed(db: float) -> void:
	Snd.play("step_" + surface(), db + 3.0, 0.08, 0.0)
	if db > -5.0: Snd.play("land_heavy", db - 1.0, 0.06, 0.1)
	if db > -2.0 and Snd.S497.rubble(surface()): Snd.play("debris", db - 12.0, 0.1, 0.3)

# ------------------------------------------------------------------ music
## the music cue for the cutscene that is starting (Snd.music("cutscene") asks)
func cut_cue() -> String:
	return "cut_" + cut_id if cut_id != "" else ""

func _shop_open() -> bool:
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	return g != null and g.get("open_i") != null and int(g.open_i) >= 0

## the Crew Chief's fight: on from its boss_started until it's beaten (or gone: a reload, a test teardown)
var chief_fight := false
var chief_music := not OS.get_cmdline_user_args().has("--no-chief-music")

func _chief_alive() -> bool:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("dead") != true and b.get_script() and b.get_script().resource_path.ends_with("enemy_chief.gd"): return true
	return false

func _music_for() -> String:
	if _shop_open() and Snd.has_music("shop"): return "shop"
	if chief_fight and chief_music and Snd.has_music("boss_chief"): return "boss_chief"
	var a := area if AREAS.has(area) else "plaza"
	if combat: return preload("res://scripts/level/music495/music495.gd").theme(a, AREAS[a].combat)   # music495: not the last fight's theme again
	if (calm or calm_areas.has(a) or A673.freed(a)) and Snd.has_music("area_%s_calm" % a): return "area_%s_calm" % a
	return "area_" + a

func pick_track(fade := 2.0) -> void:
	if _level_ok():
		if island_count != Game.level.islands.size(): _map_islands()
		var a := _locate(Game.player.global_position)
		if a != "": area = a; cand = a
	Snd.set_track(_music_for(), fade, 0.0)

func _update_music() -> void:
	if not Snd.adaptive: return
	var t := _music_for()
	if t == Snd.track: return
	var fade := 2.5
	if t == "shop" or Snd.track == "shop": fade = 0.8
	elif combat: fade = 0.6
	elif Snd.track.begins_with("combat_"): fade = 3.5
	var m239 := M239.pick(self, t, fade); t = m239[0]; fade = m239[1]; if t == Snd.track: return
	Snd.set_track(t, fade, 1.0 if combat else 0.0)

func _bots_near(pos: Vector3) -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead"): continue
		var d: Vector3 = (b as Node3D).global_position - pos
		if absf(d.y) < 14.0 and Vector2(d.x, d.z).length() < 30.0: n += 1
	return n

func _update_combat(dt: float) -> void:
	var near := 0 if Game.input_locked else _bots_near(Game.player.global_position)
	# a big fight pushes the combat track up a little
	if combat and Snd.tracks.has(Snd.track): Snd.tracks[Snd.track].db = move_toward(Snd.tracks[Snd.track].db, preload("res://scripts/level/musicint389/musicint389.gd").fight_db(near, 2.5 if near >= 4 else 1.0), dt * 2.0)   # musicint389
	if not combat:
		combat_t = combat_t + dt if near > 0 else 0.0
		if near > 0 and combat_t >= preload("res://scripts/level/fightbeat411/fightbeat411.gd").start_wait():   # fightbeat411: a story fight's beat lands as the bots arrive (was 0.35 s later)
			combat = true; combat_t = 0.0
			preload("res://scripts/level/fightbeat411/fightbeat411.gd").start_beat()
			if alert_cd <= 0.0 and Snd.adaptive:
				Snd.sting("sting_alert", -4.0, 4.0, 1.0); alert_cd = 25.0
				Snd.play("zone_alarm", -14.0, 0.0, 1.0)
	else:
		combat_t = combat_t + dt if near == 0 else 0.0
		if combat_t > 5.0 + M239.off_hold(self):
			combat = false; combat_t = 0.0
			var now := preload("res://scripts/level/f939/f939.gd").sec()
			# the fight ended because the bots got scrapped (not a zone clear, not running away): a little "phew"
			if Snd.adaptive and now - last_kill_t < 7.0 and now - last_clear_t > 10.0: Snd.sting("sting_calm", -5.0, preload("res://scripts/level/musicint389/musicint389.gd").end_duck(5.0))   # musicint389

## a secret's cache opening gets its own small discovery sting (sfx/secret_found; `--no-secret-sting`: the old one)
func _on_found(kind: String, _id: String) -> void:
	if debug or OS.get_cmdline_user_args().has("--space-debug"): print("[audio] found ", kind, " ", _id, " secret_found=", Snd.has_sound("secret_found"))
	if kind == "cache": F290.note_cache()
	if kind == "cache" and Snd.has_sound("secret_found"): F290.sting_ok(); Snd.play("secret_found", -3.0, 0.0, 0.0)
	elif F290.sting_ok(): Snd.sting("sting_secret", -3.0, preload("res://scripts/level/musicint389/musicint389.gd").fight_sting_duck(9.0))   # find290: one sting per 2.5 s; musicint389

func _on_zone_cleared(id: String) -> void:
	var kind := ""
	if Game.story and "zones" in Game.story:
		for z in Game.story.zones:
			if z.get("id", "") == id: kind = z.get("kind", "")
	if kind == "boss" or kind == "reach": return
	Snd.sting("sting_clear", 0.0, preload("res://scripts/level/musicint389/musicint389.gd").end_duck(9.0))   # musicint389: the fight theme resolves under it
	last_clear_t = preload("res://scripts/level/f939/f939.gd").sec()
	combat_t = maxf(combat_t, 3.5)   # let the combat music go soon after

## the boss fight's music turns furious at half health
## Music lift: the FINAL WAVE of a long fight (story.gd calls final_wave) and the boss's last stand (under a
## quarter health) push the playing track up a little louder and a touch faster, with a short stinger.
## `--no-music-lift` turns it off.
var lift_on := not OS.get_cmdline_user_args().has("--no-music-lift")
var final_wave_t := 0.0     # > 0 while the final wave's fight is on
var boss_last := false

func final_wave() -> void:
	if not lift_on: return
	final_wave_t = 6.0
	Snd.sting("sting_alert", -3.0, 3.0, 0.8)

func _update_lift(dt: float) -> void:
	var want := 0.0
	if lift_on:
		if final_wave_t > 0.0:
			want = 1.0
			# holds while the fight is on; a few seconds after it ends (or if it never starts) it lets go
			final_wave_t = maxf(final_wave_t, 0.5) if combat else final_wave_t - dt
		if boss_last: want = 1.0
	Snd.music_lift = move_toward(Snd.music_lift, want, dt * (0.8 if want > Snd.music_lift else 0.4))

func _on_boss_health(_n: String, frac: float) -> void:
	# the Crew Chief lifts its march when it calls everybody in (half health), not just for the last quarter
	if lift_on and not boss_last and frac > 0.0 and frac <= (0.5 if _n == "CREW CHIEF" and chief_music else 0.25):
		boss_last = true
		Snd.sting("sting_alert", 0.0, 4.0, 0.8)
	if boss_phase2 or frac > 0.5 or Snd.music_name != "boss" or not Snd.has_music("boss_b"): return
	boss_phase2 = true
	Snd.sting("sting_alert", 2.0, 6.0, 1.2)
	Snd.music("boss_b", 1.2)

func _on_zone_entered(id: String) -> void:
	if Game.story and "zones" in Game.story:
		for z in Game.story.zones:
			if z.get("id", "") == id and z.has("name"): Snd.play("area_whoosh", -8.0, 0.0, 1.0)

func _on_bot_killed(_bot: Node, pos: Vector3, _kind: String) -> void:
	Snd.at("bot_die", pos, -3.0, 0.1, 0.05)
	last_kill_t = preload("res://scripts/level/f939/f939.gd").sec()
	Snd.play("kill_tick", -13.0, 0.04, 0.04)

# ------------------------------------------------------------------ ambience
var _beds_made := false
var _bed_todo: Array = []      # spike498: the areas whose bed is still to be made (one a frame)
func _ensure_beds() -> void:
	if not _bed_todo.is_empty(): _make_bed(_bed_todo.pop_front(), get_node("Beds")); return
	if not beds.is_empty(): return
	# once only: with no ambience streams (a stale import) a fresh holder every frame was a node leak
	if _beds_made and not OS.get_cmdline_user_args().has("--no-phone29"): return
	_beds_made = true
	var holder := Node.new(); holder.name = "Beds"; add_child(holder)
	if S498.ON:
		_bed_todo = AREAS.keys()
		if _bed_todo.has(area): _bed_todo.erase(area); _bed_todo.push_front(area)      # Vesk's area first
		_make_bed(_bed_todo.pop_front(), holder); return
	for a in AREAS: _make_bed(a, holder)

func _make_bed(a: String, holder: Node) -> void:
	var n: String = "amb_" + a
	if not Snd.streams.has(n): return
	var s: AudioStream = Snd.stream(n).duplicate()
	if "loop" in s: s.loop = true
	var p := AudioStreamPlayer.new(); p.stream = s; p.bus = "Amb"; p.volume_db = -60.0
	holder.add_child(p); beds[a] = p; bed_w[a] = 0.0

func _update_beds(dt: float) -> void:
	_ensure_beds()
	var quiet := Amb196.quiet(self, combat, dt)     # beds sit back during fights (amb196: eased in and out)
	for a in beds:
		var p: AudioStreamPlayer = beds[a]
		var w: float = weights.get(a, 0.0)
		bed_w[a] = move_toward(bed_w[a], w, dt * 0.6)
		var lin: float = bed_w[a] * (1.0 - quiet)
		if lin > 0.01:
			if M518.parked(p): M518.go_on(p); randf()     # music518: goes on from its place (and the same random numbers are drawn)
			elif not p.playing: p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0))
			Snd.set_db(p, AREAS[a].amb_db + linear_to_db(lin) - (5.0 if _area_has_own_bed(a) else 0.0) + A672.bed_db(a) + A674.bed_db(a))   # only on a real change (snd.gd)
		elif p.playing and not M518.parked(p):
			if not M518.park(p): p.stop()

## area agents' own ambience loops (audio/sfx/<area>_*): ours sits under them
const OWN_BEDS := {"gardens": ["gardens_ambience"], "docks": ["docks_harbor_amb"], "terrace": ["terrace_market"],
	"plaza": ["plaza_crowd"], "yard": ["yard_smelter", "yard_conveyor"]}
var own_bed := {}
func _area_has_own_bed(a: String) -> bool:
	if not own_bed.has(a):
		own_bed[a] = false
		for n in OWN_BEDS.get(a, []): if Snd.streams.has(n): own_bed[a] = true
	return own_bed[a]

func _update_oneshots(dt: float) -> void:
	shot_t -= dt
	if shot_t > 0.0: return
	shot_t = randf_range(3.5, 8.0) * (2.0 if combat else 1.0)
	var a := listen_area if AREAS.has(listen_area) else (area if AREAS.has(area) else "")
	if a == "": return
	var s: Array = AREAS[a].shots.pick_random()
	var ang := randf() * TAU
	var r := randf_range(10.0, 26.0)
	var pos: Vector3 = listen_pos + Vector3(cos(ang) * r, randf_range(1.0, 9.0), sin(ang) * r)
	pos = preload("res://scripts/level/sound495/sound495.gd").shot_pos(s[0], pos, listen_pos); if pos == Vector3.INF: return   # sound495: off something solid
	Snd.at(s[0], pos, s[1], 0.12, 0.0)

func _update_world(dt: float) -> void:
	var a := area if AREAS.has(area) else "plaza"
	verb = move_toward(verb, AREAS[a].verb, dt * 0.05)
	var rv := Snd.bus_fx("World", "AudioEffectReverb")
	if rv: rv.wet = verb + verb_extra
	# more wind higher up (and less under a roof)
	var y: float = Game.player.global_position.y
	Snd.loop_extra["wind_loop"] = clampf((y - 5.0) / 14.0, 0.0, 1.0) * 6.0 - cover * 8.0
	Snd.loop_extra["city_loop"] = -clampf((y - 8.0) / 12.0, 0.0, 1.0) * 6.0 + A672.hum_db() + A674.hum_db()

func _in_pause_menu() -> bool:
	var m: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if m == null or not ("state" in m): return false
	return m.state == "pause" or (m.state == "settings" and m.get("settings_from") != "title")

## bots mutter to each other during a fight
func _update_chatter(dt: float) -> void:
	chat_t -= dt
	if chat_t > 0.0: return
	chat_t = randf_range(1.6, 3.6)
	if Game.input_locked: return
	var pp: Vector3 = Game.player.global_position
	var near := []
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and not b.get("dead") and (b as Node3D).global_position.distance_to(pp) < 26.0: near.append(b)
	if near.is_empty(): return
	var b: Node3D = near.pick_random()
	Snd.at("bot_chat", b.global_position + Vector3(0, 0.6, 0), -9.0, 0.15, 0.4)

## a distant airship drones across the sky now and then
func _update_flyby(dt: float) -> void:
	if not Snd.streams.has("airship_engine"): return
	if flyby == null:
		flyby = AudioStreamPlayer3D.new(); flyby.name = "Flyby"
		var s: AudioStream = Snd.stream("airship_engine").duplicate()
		if "loop" in s: s.loop = true
		flyby.stream = s; flyby.bus = "World"; flyby.unit_size = 18.0; flyby.max_distance = 160.0
		flyby.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(flyby)
	if flyby.playing:
		flyby_k += dt / 26.0
		flyby.global_position = flyby_a.lerp(flyby_b, flyby_k)
		flyby.volume_db = -10.0 + linear_to_db(maxf(sin(clampf(flyby_k, 0.0, 1.0) * PI), 0.001))
		if flyby_k >= 1.0: flyby.stop()
		return
	flyby_t -= dt
	if flyby_t > 0.0 or combat: return
	flyby_t = randf_range(50.0, 110.0)
	var c: Vector3 = Game.player.global_position
	var ang := randf() * TAU
	var side := Vector3(cos(ang), 0, sin(ang))
	var fwd := Vector3(-side.z, 0, side.x)
	var off := side * randf_range(45.0, 70.0) + Vector3(0, randf_range(22.0, 38.0), 0)
	flyby_a = c + off - fwd * 90.0; flyby_b = c + off + fwd * 90.0; flyby_k = 0.0
	flyby.global_position = flyby_a; flyby.pitch_scale = randf_range(0.85, 1.1); flyby.play(randf() * 3.0)

## looping 3D sounds stuck to things in the level (lifts, turbines, Dodger, Gizmart, the relay)
func _attach(n: Node, sound: String, db: float, unit := 3.0, maxd := 28.0, offset := Vector3.ZERO) -> void:
	if n == null or not is_instance_valid(n) or not (n is Node3D) or n.has_node("SndLoop"): return
	if not Snd.streams.has(sound): return
	if S498.ON and _emit_t0 > 0 and Time.get_ticks_usec() - _emit_t0 > S498.SLICE_US: emit_t = 0.0; return      # spike498: the rest next frame
	var s: AudioStream = Snd.stream(sound).duplicate()
	if "loop" in s: s.loop = true
	var p := AudioStreamPlayer3D.new(); p.name = "SndLoop"; p.stream = s; p.volume_db = db; p.bus = "World"
	p.unit_size = unit; p.max_distance = maxd; p.position = offset
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	n.add_child(p)
	p.play(randf() * maxf(s.get_length() - 0.5, 0.0))

var _turb: S498.Walk = null
func _turbines_more() -> void:
	if not _turb.step(): return
	var found := 0
	for t in _turb.out:
		if found >= 8: break
		if is_instance_valid(t): _attach(t, "turbine_loop", -12.0, 4.0, 34.0, Vector3(0, 6.0, 0)); found += 1
	_turb = null

## spike498: when this pass over the emitters began (0: not in one). Each emitter is attached once (_attach looks for its
## player), so a pass that runs out of time is simply run again next frame.
var _emit_t0 := 0
func _update_emitters() -> void:
	_emit_t0 = Time.get_ticks_usec()
	_emitters_pass()
	_emit_t0 = 0

func _emitters_pass() -> void:
	for m in Game.level.get("movers") if Game.level.get("movers") != null else []:
		if m is Dictionary and m.has("body") and (is_instance_valid(m.body) or not F1167.ON): _attach(m.body, "lift_move", -20.0, 2.5, 18.0)
	if not turbines_done and S498.ON:      # spike498: the search by name a slice a frame (_turbines_more)
		turbines_done = true
		_turb = S498.Walk.new(Game.level, "", "*wind_turbine*")
	if not turbines_done:
		turbines_done = true
		var found := 0
		for t in Game.level.find_children("*wind_turbine*", "", true, false):
			if found >= 8: break
			_attach(t, "turbine_loop", -12.0, 4.0, 34.0, Vector3(0, 6.0, 0)); found += 1
	if S498.ON and Time.get_ticks_usec() - _emit_t0 > S498.SLICE_US: emit_t = 0.0; return      # (before the fountain's one try)
	if not fountain_done and not Snd.streams.has("plaza_fountain") and Game.level.islands.has("plaza") and (Game.level.islands.plaza as Rect2).has_point(Vector2(0, 28)):
		fountain_done = true
		var f := Node3D.new(); f.name = "FountainSnd"; Game.level.add_child(f); f.global_position = Vector3(0, 1.2, 28)
		_attach(f, "fountain", -6.0, 3.0, 26.0)
	# hidden pickups (washers, pages) glint audibly when you're close
	var col: Node = Game.main.get_node_or_null("Collectibles") if Game.main else null
	if col and col.get("items") != null:
		for it in col.items:
			if it is Dictionary and it.has("node") and is_instance_valid(it.node): _attach(it.node, "sparkle_loop", -9.0, 1.5, 11.0)
	if Game.main:
		var dg: Node = Game.main.get_node_or_null("Dodger")
		if dg and dg.get("drone") != null: _attach(dg.drone, "drone_hum", -18.0, 2.0, 16.0)
		if A979_ON and _dodger_hum == null and dg and dg.get("drone") != null: _dodger_hum = dg.drone.get_node_or_null("SndLoop")
		var gz: Node = Game.main.get_node_or_null("Gizmart")
		if gz and "kiosks" in gz:
			for k in gz.kiosks:
				if k is Dictionary and k.has("node"): _attach(k.node, "vending_hum", -14.0, 2.0, 14.0, Vector3(0, 1.0, 0))
		for c in Game.main.get_children():
			if c.get_script() and (c.get_script() as Script).resource_path.ends_with("relay.gd"):
				_attach(c, "relay_hum", -6.0, 5.0, 40.0, Vector3(0, 1.5, 0))

# ------------------------------------------------------------------ hero
static var A979_ON := not OS.get_cmdline_user_args().has("--no-a979")
var _dodger_hum: AudioStreamPlayer3D = null
var _hum_db := INF      # its level while it is hushed; INF: not hushed
static var A951_ON := not OS.get_cmdline_user_args().has("--no-a951")
const SLIDES := ["slide_stone", "slide_metal", "slide_wood", "slide_gravel"]
func _update_hero() -> void:
	var pl := Game.player
	var paused := get_tree().paused or Game.input_locked
	# a979: the flying Dodger is hidden during a cutscene, right by its cameras: his hover hum goes with him
	if _dodger_hum != null and is_instance_valid(_dodger_hum):
		if _dodger_hum.is_visible_in_tree():
			if _hum_db != INF: _dodger_hum.volume_db = _hum_db; _hum_db = INF
		elif _hum_db == INF: _hum_db = _dodger_hum.volume_db; _dodger_hum.volume_db = -80.0
	var grounded: bool = pl.get("grounded") == true
	var riding: bool = pl.get("riding") == true
	var jp: float = pl.get("jet_power") if pl.get("jet_power") != null else 0.0
	if get_tree().paused:      # player.gd holds these two while riding / gliding and stops updating once paused
		Snd.loop("grind_loop", false); Snd.loop("glide", false)
	elif A951_ON and not pl.can_process(): Snd.loop("glide", false)      # a951: nor while a cutscene or a setpiece camera holds Vesk still in the air
	var jet_on := not paused and jp > 0.12 and not grounded
	Snd.loop("jet_loop", jet_on, lerpf(-24.0, -10.0, clampf(jp, 0.0, 1.0)))
	var jl: AudioStreamPlayer = Snd.loops.get("jet_loop")
	if jl: jl.pitch_scale = 0.85 + 0.3 * clampf(jp, 0.0, 1.0)
	var v: Vector3 = pl.velocity
	var spd := v.length()
	var rush_on := not paused and not grounded and not riding and spd > 11.0
	Snd.loop("air_rush", rush_on, lerpf(-28.0, -12.0, clampf((spd - 11.0) / 17.0, 0.0, 1.0)))
	var gl: AudioStreamPlayer = Snd.loops.get("grind_loop")
	if gl and riding:
		var rs: float = absf(pl.get("rail_speed")) if pl.get("rail_speed") != null else 10.0
		gl.pitch_scale = clampf(0.85 + rs / 45.0, 0.85, 1.35)
	Snd.loop("rail_spark", riding and not paused, -17.0)
	var rsp: AudioStreamPlayer = Snd.loops.get("rail_spark")
	if rsp and gl: rsp.pitch_scale = gl.pitch_scale
	# sliding: a scrape loop for the floor under him (slide_stone / metal / wood / gravel)
	var sl: bool = not paused and pl.get("sliding") == true and grounded
	var want_slide := ""
	if sl:
		var sf := surface()
		want_slide = "slide_metal" if sf == "metal" else ("slide_wood" if sf == "wood" else ("slide_gravel" if sf in ["gravel", "grass"] else "slide_stone"))
	for n in SLIDES: Snd.loop(n, n == want_slide, -8.0)
	var gli: AudioStreamPlayer = Snd.loops.get("glide")
	Snd.loop("glide_wind", gli != null and gli.get_meta("on") and not paused, -15.0)
	# low hull: a heartbeat and the music goes muffled
	var hull: int = Game.combat.get("hull") if Game.combat and Game.combat.get("hull") != null else 8
	var low := hull > 0 and hull <= 2 and not paused
	Snd.loop("lowhp_beat", low, H495.beat_db(hull))   # hurt495: louder and faster on the last cell
	var menu := _in_pause_menu()
	var want_lp := 700.0 if menu else (1400.0 if low else H495.music_open(20500.0))   # hurt495: goes under with a knockout
	lowpass = move_toward(lowpass, want_lp, get_process_delta_time() * (40000.0 if want_lp < lowpass else 9000.0))
	Snd.menu_duck = menu
	var lp := Snd.bus_fx("Music", "AudioEffectLowPassFilter")
	if lp: lp.cutoff_hz = lowpass
	var ht = pl.get("hook_target")
	if ht != null and ht != prev_hook and pl.get("swing_hook") == null and not paused: Snd.play("hook_lock", -11.0, 0.0, 0.3)
	prev_hook = ht
	var swinging: bool = pl.get("swing_hook") != null
	if swinging and not prev_swing and not Snd.S497.usable(): Snd.play("rope_swing", -10.0, 0.08, 0.3)
	prev_swing = swinging

# ------------------------------------------------------------------ main loop
func _process(dt: float) -> void:
	dt = preload("res://scripts/level/beat505/beat505.gd").step(4, dt)     # beat505: every other frame above ~100 fps
	if dt < 0.0: return
	if not _level_ok(): return
	alert_cd -= dt
	tick -= dt
	if tick <= 0.0:
		tick = 0.2
		if island_count != Game.level.islands.size(): _map_islands()
		# in cutscenes the camera is the ear for the ambience (the music follows the hero's area)
		listen_area = ""
		var lw := {}
		var cam := get_viewport().get_camera_3d()
		if Game.input_locked and cam and cam.global_position.distance_to(Game.player.global_position) > 15.0:
			listen_pos = cam.global_position
			listen_area = _locate(listen_pos); lw = weights.duplicate()
		else:
			listen_pos = Game.player.global_position
		var a := _locate(Game.player.global_position)
		if not lw.is_empty(): weights = lw
		if a != "" and a != area:
			if a == cand: cand_t += 0.2
			else: cand = a; cand_t = 0.0
			if cand_t >= 0.8 or area == "": area = a
		else: cand = area; cand_t = 0.0
		_update_combat(0.2)
		_update_lift(0.2)
		if chief_fight and not _chief_alive() and not preload("res://scripts/level/chief423/chief423.gd").hold_march(): chief_fight = false; boss_last = false   # chief423
		_update_music()
		if debug and Engine.get_process_frames() % 120 < 12: _print_state()
	_update_beds(dt)
	_update_oneshots(dt)
	_update_chatter(dt)
	_update_flyby(dt)
	emit_t -= dt
	if not Snd.P457.under_menu():     # t787: a machine's hum doesn't start while the pause menu is up (`--no-t787`)
		if emit_t <= 0.0: emit_t = 2.0; _update_emitters()
		if _turb != null: _turbines_more()
	_update_world(dt)
	_update_hero()

func _print_state() -> void:
	var w := {}
	for a in bed_w: if bed_w[a] > 0.01: w[a] = snappedf(bed_w[a], 0.01)
	print("[audio] area=%s island=%s combat=%s track=%s music=%s beds=%s verb=%.2f lp=%d lift=%.2f" % [area, cur_island, combat, Snd.track, Snd.music_name, w, verb, lowpass, Snd.music_lift])

# ------------------------------------------------------------------ self test
func _self_test() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	var ok := true
	if not _level_ok(): print("[audio-test] FAIL no level"); get_tree().quit(1); return
	Snd.music("skyharbor", 0.5)
	_map_islands()
	var by_area := {}
	for n in island_area: (by_area.get_or_add(island_area[n], []) as Array).append(n)
	for a in by_area: print("[audio-test] islands %s: %s" % [a, ", ".join(by_area[a])])
	var spots: Dictionary = Game.level.debug_spots
	var expect := {"start": "junkyard", "plaza": "plaza", "docks": "docks", "pier_c": "docks", "terrace": "terrace",
		"glide": "terrace", "gardens": "gardens", "gallery": "mast", "dish": "mast", "yard": "yard", "arena": "yard"}
	for k in expect:
		if not spots.has(k): continue
		Game.player.global_position = spots[k][0]; Game.player.velocity = Vector3.ZERO
		for i in 30:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.3): return
		var good: bool = area == expect[k]
		ok = ok and good
		print("[audio-test] %s spot=%s area=%s island=%s surface=%s track=%s %s" % ["PASS" if good else "FAIL", k, area, cur_island, surface(), Snd.track, _beds_str()])
	# combat: a real fight next to the hero should bring in the combat track, and its end let it go
	Game.player.global_position = spots.plaza[0]
	Game.input_locked = false   # a headless run can still be inside the opening cutscene's lock
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	var M496 := preload("res://scripts/level/music496/music496.gd")
	var bots: Array = [Game.main.spawn_bot("roller", spots.plaza[0] + Vector3(6, 0, 0), Game.level.islands.plaza)]
	if M496.usable():   # music496: one bot is a skirmish, the area theme stays
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
		var s_ok := combat and Snd.track.begins_with("area_")
		print("[audio-test] %s skirmish keeps the area theme: combat=%s track=%s" % ["PASS" if s_ok else "FAIL", combat, Snd.track])
		ok = ok and s_ok
	for i in 3: bots.append(Game.main.spawn_bot("roller", spots.plaza[0] + Vector3(6, 0, 2.0 * (i + 1)), Game.level.islands.plaza))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	var c_ok := combat and Snd.track.begins_with("combat_")
	print("[audio-test] %s combat on: combat=%s track=%s" % ["PASS" if c_ok else "FAIL", combat, Snd.track])
	ok = ok and c_ok
	for bot in bots:
		if is_instance_valid(bot) and bot.has_method("die"): bot.die(true)
		elif is_instance_valid(bot): bot.queue_free()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.5): return
	var e_ok := not combat and Snd.track == "area_plaza"
	print("[audio-test] %s combat off: combat=%s track=%s" % ["PASS" if e_ok else "FAIL", combat, Snd.track])
	ok = ok and e_ok
	Game.boss_started.emit("TEST"); Snd.music("boss", 0.5)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	Game.boss_health.emit("TEST", 0.45)
	# o1052: far from the story's boss the theme's files are read only now; it starts once they are in
	for k in 50:
		if Snd.track == "boss_b": break
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.1): return
	var b_ok := Snd.track == "boss_b"
	print("[audio-test] %s boss phase two: track=%s" % ["PASS" if b_ok else "FAIL", Snd.track])
	ok = ok and b_ok
	Game.cutscene_started.emit("broadcast"); Snd.music("cutscene", 0.5)
	var cue_ok := Snd.track == "cut_broadcast"
	print("[audio-test] %s cutscene cue: track=%s" % ["PASS" if cue_ok else "FAIL", Snd.track])
	ok = ok and cue_ok
	Game.cutscene_finished.emit("broadcast")
	Snd.music("skyharbor", 0.5)
	var gz: Node = Game.main.get_node_or_null("Gizmart")
	if gz and gz.get("kiosks") != null and gz.kiosks.size() > 0 and gz.has_method("_open"):
		gz._open(0, false)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.6): return
		var s_ok := Snd.track == "shop"
		print("[audio-test] %s shop music: track=%s" % ["PASS" if s_ok else "FAIL", Snd.track])
		ok = ok and s_ok
		if gz.has_method("_close"): gz._close()
		get_tree().paused = false
	var emitters := 0
	for p in get_tree().root.find_children("SndLoop", "AudioStreamPlayer3D", true, false): emitters += 1
	print("[audio-test] emitters=%d" % emitters)
	for n in ["blaster", "step_wood", "step_grass", "bot_die", "bolt_hit", "melee_hit"]:
		var g: Array = Snd.groups.get(n, [n] if Snd.streams.has(n) else [])
		print("[audio-test] %s group %s = %d" % ["PASS" if g.size() > 0 else "FAIL", n, g.size()])
		ok = ok and g.size() > 0
	for t in ["area_junkyard", "area_plaza", "area_terrace", "area_gardens", "area_docks", "area_mast", "area_yard", "combat_a", "combat_b", "combat_c"]:
		var h := Snd.has_music(t)
		ok = ok and h
		if not h: print("[audio-test] FAIL missing music ", t)
	for a in AREAS:
		for sh in AREAS[a].shots:
			if not Snd.has_sound(sh[0]): ok = false; print("[audio-test] FAIL missing one-shot ", sh[0])
		if not Snd.streams.has("amb_" + a): ok = false; print("[audio-test] FAIL missing bed amb_", a)
	for b in ["Music", "SFX", "Voice", "Amb", "World"]:
		if AudioServer.get_bus_index(b) < 0: ok = false; print("[audio-test] FAIL missing bus ", b)
	print("[audio-test] ", "ALL PASS" if ok else "SOME FAILED")
	get_tree().quit(0 if ok else 1)

func _beds_str() -> String:
	var s := ""
	for a in weights: if weights[a] > 0.01: s += "%s:%.2f " % [a, weights[a]]
	return s

func _mix63_cap() -> void:
	var c: Node = preload("res://scripts/systems/mix63_capture.gd").new(); add_child(c); c.start()

## Debug: record the Master mix of a scripted scene (explore, fight, a voice line) to a wav, for level checks.
func _mix_capture(path: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	var spots: Dictionary = Game.level.debug_spots
	Game.player.global_position = spots.plaza[0]
	Snd.music("skyharbor", 0.5)
	rec.set_recording_active(true)
	var t0 := Time.get_ticks_msec()
	var logger := func():
		var tp: AudioStreamPlayer = Snd.tracks[Snd.track].p if Snd.tracks.has(Snd.track) else null
		print("[audio-mix] t=%.1f track=%s vol=%.1f duck=%.2f sting=%.2f voice=%s area=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, Snd.track,
			tp.volume_db if tp else -99.0, Snd.duck, Snd.sting_duck, Snd.voice_player != null and Snd.voice_player.playing, area])
	var tm := Timer.new(); tm.wait_time = 1.0; tm.autostart = true; add_child(tm); tm.timeout.connect(logger)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	var pp: Vector3 = Game.player.global_position
	for i in 3: Game.main.spawn_bot("roller", pp + Vector3(5 + i * 2, 0, 4), Game.level.islands.plaza)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	for i in 24:
		Snd.play("blaster", -9, 0.07, 0.0)
		if i % 6 == 5: Snd.at("explode_small", pp + Vector3(6, 0.5, 4), 0.0)
		if i % 4 == 0: Snd.at("bolt_hit", pp + Vector3(6, 0.5, 4), -6)
		if i % 5 == 0: Snd.play("step_metal", -12, 0.12)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.15): return
	Snd.at("explode_big", pp + Vector3(5, 0.5, 5), -1)
	Snd.play("hurt", -2)
	Game.say("dock_intro_1", true)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 9.0): return
	rec.set_recording_active(false)
	var w := rec.get_recording()
	if w: w.save_to_wav(path); print("[audio-mix] saved ", path, " ", w.get_length())
	else: print("[audio-mix] no recording")
	get_tree().quit()

## Debug: record 8 s of the mix at each debug spot to <dir>/tour_<spot>.wav (level checks per area).
func _tour(dir: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour-mute="):
			for b in a.substr(12).split(","): AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	var spots: Dictionary = Game.level.debug_spots
	for k in ["start", "plaza", "docks", "pier_c", "terrace", "gardens", "gallery", "dish", "yard", "arena"]:
		if not spots.has(k): continue
		Game.player.global_position = spots[k][0]; Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
		rec.set_recording_active(true)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
		rec.set_recording_active(false)
		var w := rec.get_recording()
		if w: w.save_to_wav("%s/tour_%s.wav" % [dir, k])
		print("[audio-tour] ", k, " area=", area, " track=", Snd.track)
	get_tree().quit()
