extends Node
## HUD preview: draws the real HUD over a still screenshot with stand-in game state, so HUD changes
## can be checked in seconds without loading Skyharbor.
##   godot --path . res://tools/hud_preview.tscn -- --bg=<image.png> --state=explore|boss|lowhull --shot=out.png --frames=40
## Leave out --shot to look at it live.

const Hud := preload("res://scripts/hud.gd")

class MockCombat extends Node3D:
	signal nuts_changed(total: int)
	signal hull_changed(hull: int, healed: bool)
	signal hit_marker(kill: bool)
	signal weapon_changed(id: String)
	signal ammo_changed(id: String, ammo: int, max_ammo: int)
	signal weapon_xp(id: String, level: int, frac: float)
	signal weapon_level_up(id: String, level: int)
	const MAX_HULL := 8
	const ORDER := ["arc_lancer", "scatter_bloom", "thump_lobber", "seeker_hive"]
	const WEAPONS := {
		"arc_lancer": { name = "ARC LANCER", v5 = "ARC STORM", color = Color(0.45, 0.95, 1.0), blurb = "Rapid bolts. Never runs dry, but mind the heat." },
		"scatter_bloom": { name = "SCATTER BLOOM", v5 = "FULL BLOOM", color = Color(1.0, 0.45, 0.65), blurb = "A fan of petal shrapnel. Get close." },
		"thump_lobber": { name = "THUMP LOBBER", v5 = "THUMP CLUSTER", color = Color(0.5, 1.0, 0.45), blurb = "Lobs bouncing thump-bombs over cover." },
		"seeker_hive": { name = "SEEKER HIVE", v5 = "QUEEN HIVE", color = Color(1.0, 0.8, 0.25), blurb = "Homing micro-drones find the bots for you." },
	}
	var wheel_open := false
	func usable(id: String) -> bool: return Game.data.get("unlocked", {}).has(id)
	func owned_weapons() -> Array: return ORDER.filter(func(i): return usable(i))
	func equip(id: String) -> void: current = id; weapon_changed.emit(id)
	func cycle(_d: int) -> void: pass
	var current := "arc_lancer"
	const XP_STEPS := [15, 40, 85, 160]
	var wdata := { arc_lancer = { xp = 102, ammo = 0 }, scatter_bloom = { xp = 20, ammo = 20 }, thump_lobber = { xp = 0, ammo = 10 }, seeker_hive = { xp = 50, ammo = 30 } }
	var hull := 8
	var heat := 0.0
	var overheated := false
	var lv := 2
	var xp := 0.4
	var am := 24
	var mx := 28
	func weapon_name(id: String) -> String: return WEAPONS[id].name
	func weapon_color(id: String) -> Color: return WEAPONS[id].color
	func level(_id: String) -> int: return lv
	func xp_frac(_id: String) -> float: return xp
	func uses_ammo(id: String) -> bool: return id != "arc_lancer"
	func ammo(_id: String) -> int: return am
	func max_ammo(_id: String) -> int: return mx
	# secondaries (combat.gd SECONDARY / PERKS): --sec-ready lights the HUD tag, the seeker shows 2 locks
	const SECONDARY: Dictionary = preload("res://scripts/combat.gd").SECONDARY
	const PERKS: Dictionary = preload("res://scripts/combat.gd").PERKS
	var sec_off := {}
	var sec_ready := OS.get_cmdline_user_args().has("--sec-ready")
	func secondary_state() -> Dictionary:
		var st := { id = current, name = SECONDARY[current].name, how = SECONDARY[current].how, on = true, ready = sec_ready, frac = 1.0 if sec_ready else 0.5, count = 0, max = 0 }
		if current == "seeker_hive": st.max = 4; st.count = 2; st.ready = true
		return st

class MockPlayer extends CharacterBody3D:
	var hook_target: Node3D = null
	var using_pad := false
	var jumps := 0
	var dash_cd := 0.0
	var melee_cd := 0.0          # melee202: --state=wrench shows the wrench cool-down gauge part-filled
	var melee_cd_max := 0.0
	var melee_nope := 0.0

class MockStory extends Node:
	var active := true
	var index := 0
	var wave := 2
	var alive: Array = []
	var zones := [{ id = "row", waves = [{}, {}, {}] }]

class MockLevel extends Node3D:
	var pickup_spots := [
		{ kind = "washer", id = "w1" }, { kind = "washer", id = "w2" }, { kind = "washer", id = "w3" },
		{ kind = "page", id = "p1" }, { kind = "page", id = "p2" }, { kind = "page", id = "p3" }, { kind = "page", id = "p4" }, { kind = "page", id = "p5" },
	]

var hud: CanvasLayer
var combat: MockCombat
var player: MockPlayer
var state := "explore"

func _keep_busy(hc: Node) -> void:
	while is_inside_tree():
		hc.left = 2.0; hc.chain = 18; hc.shown = 18
		hud.lv_t = maxf(hud.lv_t, hud.lv_len - 0.8)
		await get_tree().create_timer(0.1).timeout

func _ready() -> void:
	var bg_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bg="): bg_path = a.substr(5)
		elif a.begins_with("--state="): state = a.substr(8)
	var layer := CanvasLayer.new(); layer.layer = -1; add_child(layer)
	var bg := TextureRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if bg_path != "":
		var img := Image.load_from_file(bg_path)
		if img: bg.texture = ImageTexture.create_from_image(img)
	else:
		var g := GradientTexture2D.new(); g.fill_to = Vector2(0, 1)
		var gr := Gradient.new(); gr.colors = PackedColorArray([Color(0.55, 0.7, 0.95), Color(0.95, 0.75, 0.55)]); g.gradient = gr
		bg.texture = g
	layer.add_child(bg)
	combat = MockCombat.new(); add_child(combat)
	player = MockPlayer.new(); add_child(player)
	var lvl := MockLevel.new(); add_child(lvl)
	Game.level = lvl; Game.combat = combat; Game.player = player
	Game.data.collected = {"skyharbor:washer:w1": true, "skyharbor:page:p1": true, "skyharbor:page:p2": true}
	hud = Hud.new(); hud.combat = combat; hud.player = player; add_child(hud)
	Game.hud = hud
	if OS.get_cmdline_user_args().has("--large"): hud.sub_large = true      # o865: Large text
	await get_tree().process_frame
	combat.nuts_changed.emit(1240)
	match state:
		"wrench", "wrench_nope":   # melee202: the wrench cool-down gauge under the reticle, 40% through (--state=wrench_nope: a swallowed press)
			player.melee_cd = 0.37; player.melee_cd_max = 0.62
			player.melee_nope = 0.2 if state == "wrench_nope" else 0.0
		"boss":
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true}
			combat.current = "scatter_bloom"; combat.lv = 3; combat.xp = 0.65; combat.am = 6; combat.mx = 32
			combat.hull = 5; combat.hull_changed.emit(5, true)
			Game.objective_set.emit("boss", "Scrap the Crane Bot")
			Game.boss_started.emit("CRANE BOT  MK-II")
			await get_tree().create_timer(0.1).timeout
			Game.boss_health.emit("CRANE BOT  MK-II", 0.72)
			await get_tree().create_timer(0.1).timeout
			Game.boss_health.emit("CRANE BOT  MK-II", 0.58)
			player.jumps = 2; player.dash_cd = 0.3
			Snd.line_started.emit("x", "grudd", "You call that a dent? My crane's taken worse from a pigeon!")
			combat.hit_marker.emit(false)
		"bench":   # the Tune-Up Bench tree screen: --bench=<weapon>:<level>:<row>:<col>, --mod=<id> (repeat), --nibs=<n>
			var giz: Node = load("res://scripts/systems/gizmart.gd").new(); add_child(giz)
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true, "seeker_hive": true}
			var spec := ["arc_lancer", "4", "2", "0"]
			Game.data["mods"] = {}; Game.data["nibs"] = 7
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--bench="): spec = a.substr(8).split(":")
				elif a.begins_with("--mod="): Game.data["mods"][a.substr(6)] = true
				elif a.begins_with("--nibs="): Game.data["nibs"] = int(a.substr(7))
			combat.lv = int(spec[1]); combat.current = spec[0]
			giz.kiosks.append({ node = Node3D.new(), spot = { stock = [] }, front = Vector3.ZERO, actor = null })
			giz._open(0, false)
			giz._open_bench()
			giz.bench.weapon = spec[0]
			giz.bench.row = int(spec[2]); giz.bench.col = int(spec[3])
			if spec.size() > 4: giz.bench._press(giz.bench.sel_id())
		"shop", "shop_buy", "shop_deny":
			var giz: Node = load("res://scripts/systems/gizmart.gd").new(); add_child(giz)
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true}
			combat.nuts_changed.emit(700); Game.data.nuts = 700
			giz.kiosks.append({ node = Node3D.new(), spot = { stock = ["scatter_bloom", "thump_lobber", "seeker_hive"] }, front = Vector3.ZERO, actor = null })
			giz._open(0, false)
			await get_tree().create_timer(0.3).timeout
			giz.rows[1].button.grab_focus()
			if state == "shop_buy":
				await get_tree().create_timer(0.2).timeout
				giz._buy("thump_lobber")
			elif state == "shop_deny":
				giz.rows[2].button.grab_focus()
				await get_tree().create_timer(0.2).timeout
				giz._buy("seeker_hive")
		"shop_shelf":   # econ495: a mid-level shelf: --nuts=<n>, --shelf-row=<n>
			var giz: Node = load("res://scripts/systems/gizmart.gd").new(); add_child(giz)
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "spring_coil": true}
			var nuts_in := 700
			var row_in := -1
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--nuts="): nuts_in = int(a.substr(7))
				elif a.begins_with("--shelf-row="): row_in = int(a.substr(12))
			combat.nuts_changed.emit(nuts_in); Game.data.nuts = nuts_in
			giz.kiosks.append({ node = Node3D.new(), spot = { stock = ["scatter_bloom", "thump_lobber", "hull_plate", "spring_coil", "torque_grip", "glide_fins", "ammo_pouch", "heavy_head"] }, front = Vector3.ZERO, actor = null })
			giz._open(0, false)
			await get_tree().create_timer(0.3).timeout
			if row_in >= 0: giz.rows[row_in].button.grab_focus()
		"combat":
			var cam := Camera3D.new(); add_child(cam); cam.current = true
			var st := MockStory.new(); add_child(st); Game.story = st
			for i in 5:
				var b := Node3D.new(); b.set("dead", false); add_child(b); st.alive.append(b)
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true}
			combat.current = "thump_lobber"; combat.lv = 2; combat.xp = 0.3; combat.am = 9; combat.mx = 12
			combat.hull = 4; combat.hull_changed.emit(4, false)
			Game.objective_set.emit("row", "Clear Container Row")
			await get_tree().create_timer(0.25).timeout
			combat.hull = 5; combat.hull_changed.emit(5, true)
			Game.player_hit_from.emit(Vector3(6, 0, -3))
			Game.player_hit_from.emit(Vector3(-4, 0, 5))
			combat.weapon_changed.emit("thump_lobber")
			await get_tree().create_timer(0.15).timeout
			combat.hit_marker.emit(true)
			var hc: Node = load("res://scripts/systems/hit_chain.gd").new(); add_child(hc)
			hc.chain = 12; hc.shown = 12; hc.left = 1.8
		"wheel", "wheel_pad":
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true}
			combat.current = "scatter_bloom"; combat.lv = 3; combat.am = 7; combat.mx = 32
			Game.objective_set.emit("row", "Clear Container Row")
			player.using_pad = state == "wheel_pad"
			var wp: Node = load("res://scripts/systems/weapons.gd").new(); add_child(wp)
			await get_tree().process_frame
			wp.hold_debug = true
			await get_tree().create_timer(0.05).timeout
			wp.point = Vector2(0.75, 0.66).normalized() * 150.0 if state == "wheel" else Vector2(0, 1) * 150.0
		"pause", "settings", "title", "moves", "bots", "jobs", "moves_pad", "progress", "ko":
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true}
			combat.current = "scatter_bloom"; combat.lv = 3; combat.am = 19; combat.mx = 32
			Game.objective_set.emit("row", "Find Dodger on top of the scrap pile (WASD to run, Space to jump, hold it to go higher)")
			Game.data.nuts = 1240
			var mn: Node = load("res://scripts/systems/menus.gd").new(); add_child(mn)
			add_child(load("res://scripts/systems/ui56.gd").new())     # ui56: title / pause polish
			await get_tree().create_timer(0.1).timeout
			if state == "ko": hud.visible = true; return
			if state == "title":
				hud.visible = false; mn.state = "title"; mn.title_root.visible = true; mn.title_buttons.get_child(1).grab_focus()
			else:
				mn.open_pause()
				if state == "settings": mn._open_settings()
				elif state == "progress": mn._open_progress()
				elif state in ["moves", "bots", "jobs", "moves_pad"]:
					# the pause menu's MOVES & BOT FILE page (add --touch=1 for the touch buttons)
					player.using_pad = state == "moves_pad"
					for k in ["roller", "plated", "hornet", "welder"]: Game.data.collected["seen:" + k] = true
					mn._open_moves()
					if state in ["bots", "jobs"]: mn._moves_show(state)
				else: mn.pause_buttons.get_child(1).grab_focus()
		"waypoint", "waypoint_edge":
			var cam := Camera3D.new(); add_child(cam); cam.current = true
			cam.position = Vector3(0, 2, 0)
			var st := MockStory.new(); add_child(st); Game.story = st
			st.active = false
			st.zones = [{ id = "row", rect = Rect2(4, -46, 8, 8) if state == "waypoint" else Rect2(30, 20, 8, 8), y = 0.0 }]
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true, "seeker_hive": true}
			if state == "waypoint":
				combat.current = "seeker_hive"; combat.am = 6; combat.mx = 55
			else:
				combat.current = "arc_lancer"; combat.heat = 1.0; combat.overheated = true
			combat.weapon_changed.emit(combat.current)
			Game.objective_set.emit("row", "Get to Container Row")
		"reports":
			var st := MockStory.new(); add_child(st); Game.story = st
			st.zones = [{ id = "row", name = "CONTAINER ROW", rect = Rect2(0, 0, 4, 4) }]
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true}
			combat.current = "thump_lobber"; combat.lv = 3
			Game.objective_set.emit("yard", "Get through the Holding Pens")
			Game.zone_entered.emit("row")
			for i in 14: Game.bot_killed.emit(null, Vector3.ZERO, "roller")
			Game.player_hurt.emit(7)
			combat.nuts_changed.emit(1580)
			await get_tree().process_frame
			Game.zone_cleared.emit("row")
			hud.res.secs = 104.0
			hud.res_t = hud.RES_TIME - 3.2
			combat.weapon_level_up.emit("thump_lobber", 3)
			hud.lv_t = hud.LV_TIME - 1.3
		"boss2", "scrapped":
			var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.position = Vector3(0, 2, 0)
			var st := MockStory.new(); add_child(st); Game.story = st
			for q in [Vector3(-14, 0, 2), Vector3(12, 0, 6), Vector3(3, 0, 10), Vector3(-30, 0, -6), Vector3(0, 0, -12)]:
				var b := Node3D.new(); b.set("dead", false); add_child(b); b.position = q; st.alive.append(b)
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true}
			Game.objective_set.emit("boss", "Scrap the Crane Bot")
			Game.boss_started.emit("CRANE BOT")
			Game.boss_health.emit("CRANE BOT", 0.6)
			await get_tree().create_timer(0.1).timeout
			Game.boss_health.emit("CRANE BOT", 0.42)
			hud.boss_intro = 2.0
			Game.checkpoint_reached.emit(Vector3.ZERO)
			hud.save_t = 2.0
			if state == "scrapped":
				Game.boss_defeated.emit("CRANE BOT")
				hud.boss_a = 0.0; hud.boss_dead_t = 1.6
		"busy_fight", "busy_end", "busy_end2":
			# a busy moment for the hud93 before/after stills (run with --no-hud93 for the old HUD): a fight with
			# tips, objective, subtitle, chain and level-up all landing; busy_end / busy_end2 = the clear beats
			var mn := Node3D.new(); add_child(mn); Game.main = mn
			var st := MockStory.new(); add_child(st); Game.story = st
			st.zones = [{ id = "row", name = "CONTAINER ROW", rect = Rect2(0, 0, 4, 4) }]
			for q in [Vector3(-14, 0, 2), Vector3(12, 0, 6)]:
				var b := Node3D.new(); b.set("dead", false); add_child(b); st.alive.append(b)
			for f in ["fight_reward", "hit_chain", "hud93"]:
				var nd: Node = load("res://scripts/systems/%s.gd" % f).new(); nd.name = f.capitalize().replace(" ", ""); mn.add_child(nd)
			await get_tree().process_frame
			await get_tree().process_frame
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true, "seeker_hive": true}
			combat.current = "scatter_bloom"; combat.lv = 3; combat.am = 14; combat.mx = 32; combat.heat = 0.4
			combat.hull = 5; combat.hull_changed.emit(5, false)
			combat.weapon_changed.emit(combat.current)
			Game.objective_set.emit("row", "Scrap every bot on Container Row before the barge leaves")
			Game.zone_entered.emit("row")
			Game.player_hurt.emit(5)
			combat.hit_marker.emit(true)
			var hc: Node = mn.get_node("HitChain"); hc.chain = 18; hc.shown = 18; hc.left = 2.0; hc.pop = 0.3
			hud.toast("DODGER PING", "R: Dodger marks bots, stuns flyers and sniffs out secrets.", Color(0.5, 0.9, 1.0), 7.0, "dodger")
			hud.toast("WRENCH, THEN BLAST", "Swing (F) to stagger, then shoot.", Color(1.0, 0.86, 0.35), 4.5)
			hud.toast("HAZARDS", "Fuel cans and steam grates fight for you: wrench or shoot one when bots crowd it.", Color(1.0, 0.7, 0.3), 5.5, "bolt")
			hud.toast_small("+12 SCATTER BLOOM AMMO", Color(1.0, 0.45, 0.65))
			Snd.line_started.emit("x", "vesk", "Come on then, you rusty lot. One at a time, or all at once!")
			combat.weapon_level_up.emit("scatter_bloom", 4)
			if state == "busy_fight":
				# keep the timed bits (chain chip, level-up card) up for the shot: lavapipe frames are slow
				_keep_busy(hc)
			if state != "busy_fight":
				for b in st.alive: b.queue_free()
				st.alive.clear(); st.active = false
				var fr: Node = mn.get_node("FightReward")
				hud.zone_run.kills = 9; hud.zone_run.hits = 2
				fr.fight_best = 18; fr.fight_nuts = 340; fr.fight_style = 2
				Game.zone_cleared.emit("row")
				hud.show_banner("AREA CLEAR", "CONTAINER ROW", Color(0.5, 1, 0.6))
				fr.count_t = 0.0
				fr._show_stamp()
				hud.res.secs = 104.0
				if state == "busy_end2":
					hud.res_wait = 0.01; fr.stamp_t = 0.0; hud.lv_t = 0.0; hud.banner_t = 0.0
		"lowhull":
			Game.data.unlocked = {"arc_lancer": true, "scatter_bloom": true, "thump_lobber": true, "seeker_hive": true}
			combat.current = "seeker_hive"; combat.lv = 5; combat.xp = 1.0; combat.am = 0; combat.mx = 55
			combat.hull = 2; combat.hull_changed.emit(2, false)
			Game.objective_set.emit("yard", "Get through the Holding Pens")
			hud.show_banner("THE YARD", "Clear the holding pens", Color(1, 0.75, 0.3))
			player.using_pad = true
			hud.show_prompt("Y   SHOP AT GIZMART")
		_:
			combat.heat = 0.55
			Game.objective_set.emit("docks", "Find Dodger on top of the scrap pile (WASD to run, Space to jump, hold it to go higher)")
			combat.nuts_changed.emit(1265)
			hud.toast("LUCKY WASHER  1/3", "Lucky! Trade washers for cosmetics and cheats.", Color(1, 0.82, 0.3))
			hud.toast_small("+12 SEEKER HIVE AMMO", Color(1.0, 0.8, 0.25))
			hud.show_prompt("E   SWING")
