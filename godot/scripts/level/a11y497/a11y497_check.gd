extends Node
## a11y497 check (`--a11y497-check[=<png prefix>]`, with --no-title --no-bots --no-cutscenes; quits when done). Fills the real
## HUD with what can be up together (SCENES), at NORMAL and LARGE, in a 1280x720, 1920x1080 and 2560x1440 window, and says:
##   SMALL  text drawn under MIN px in the 1280x720 window (at LARGE)
##   OVER   two parts of the HUD crossing (hud283's logger supplies the rects)
##   OFF    a part past the edge of the screen
##   NORMAL a digest of every text and rect at NORMAL: the same with and without `--no-a11y497`
## With a prefix (xvfb) it saves a picture of each scene instead, in the window it was launched in, 3D off.
const Texts := preload("res://scripts/level/a11y496/a11y496_texts.gd")
const HudLog := "res://scripts/level/hud283/hud283_log.gd"   # mem616: a dev script, loaded only when its flag is given
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")
const WINDOWS := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const SCENES := ["fight", "boss", "quiet", "quiet_wide", "job", "piece", "stamp", "report", "low"]
const MIN := 13.8
var h
var log_node: Node
var shots := ""
var nodes := {}         # name -> the script node that owns a card
var texts := {}         # "surface|text" -> smallest real size this pass
var min_px := {}
var bad := {}
var digest: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 300
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a11y497-check="): shots = a.get_slice("=", 1)
	if shots != "": get_viewport().disable_3d = true
	_run.call_deferred()

## HD.text calls this (its text264 logger hook) for each string it draws
func txt(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int) -> void:
	if s.strip_edges() == "": return
	var k := ci.get_global_transform_with_canvas().get_scale().y
	if nodes.has("chain") and ci == nodes.chain.chip: k *= h.h93.chain_scale()
	elif nodes.has("reward") and ci == nodes.reward.card: k *= A497.v(1.0, A497.STAMP)
	elif (nodes.has("jobs") and ci == nodes.jobs.card) or (nodes.has("pieces") and ci == nodes.pieces.card) or (nodes.has("over") and ci == nodes.over.over): k *= A497.card()
	elif nodes.has("ping") and ci == nodes.ping.ui: k *= A497.v(1.0, A497.PIP)
	texts["%s|%s" % [_owner(ci), s]] = size * k
	var _w := f; var _p := pos

## (the same hook, for panels)
func pan(_ci: CanvasItem, _r: Rect2) -> void: pass

func _owner(ci: CanvasItem) -> String:
	for n in ["vitals", "objective", "wallet", "collect", "boss", "weapon", "wstrip", "lvup", "results", "saved", "prompt", "banner", "subs", "waves", "waypoint", "threats"]:
		if h.get(n) == ci: return n
	if ci.get_parent() == h.toast_box: return "toast"
	for n in nodes:
		if nodes[n].is_ancestor_of(ci): return n
	return str(ci.name)

func _find() -> void:
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() == null: continue
		var p := String(n.get_script().resource_path)
		for e in [["chain", "hit_chain.gd"], ["reward", "fight_reward.gd"], ["jobs", "side_jobs.gd"], ["pieces", "setpieces.gd"], ["ping", "dodger_ping.gd"], ["over", "jobs495.gd"]]:
			if p.ends_with("/" + e[1]): nodes[e[0]] = n

func _run() -> void:
	for k in 60: await get_tree().process_frame
	h = Game.hud
	_find()
	print("[a11y497] cards found: ", nodes.keys())
	log_node = load(HudLog).new(); add_child(log_node); log_node.set_process(false)
	for n in nodes.values(): n.set_process(false); n.set_physics_process(false)
	if Game.story: Game.story.set_process(false); Game.story.set_physics_process(false)
	if Game.story:
		# --no-bots has no zones: one to count waves in
		if Game.story.zones.is_empty(): Game.story.zones.append({ id = "a497", name = "Check", kind = "", waves = [[], [], []], rect = Rect2(0, 0, 10, 10), y = 0.0 })
		if Game.story.index < 0: Game.story.index = 0
	if nodes.has("reward"): nodes.reward.h93_on = true
	for id in h.combat.WEAPONS: Game.data.unlocked[id] = true      # (the whole weapon strip; this run's own save)
	Engine.set_meta("t264", self)
	if shots != "":
		RenderingServer.set_default_clear_color(Color(0.45, 0.55, 0.7))
		for sc in SCENES:
			await _scene(sc)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s_%d.png" % [shots, sc, get_window().size.y])
		print("[a11y497] pictures ", shots); get_tree().quit(); return
	for win: Vector2i in WINDOWS:
		get_window().size = win
		for k in 20: await get_tree().process_frame
		for large in [false, true]:
			h.sub_large = large
			for sc in SCENES:
				await _scene(sc)
				_judge(sc, large, win)
	for k in min_px: print("[a11y497] smallest at LARGE, 720p  %s: %.1f px  \"%s\"" % [k, min_px[k][0], min_px[k][1]])
	for k in bad: print("[a11y497] BAD %s  (%s)" % [k, ", ".join(bad[k])])
	digest.sort()
	var df := FileAccess.open("user://a11y497_%s.txt" % ("on" if A497.ON else "off"), FileAccess.WRITE); df.store_string("\n".join(digest)); df.close()
	print("[a11y497] NORMAL digest %s over %d lines" % ["\n".join(digest).md5_text(), digest.size()])
	print("[a11y497-check] %s, %d problems" % ["PASS" if bad.is_empty() else "FAIL", bad.size()])
	get_tree().quit()

func _clear() -> void:
	for c in h.toast_box.get_children(): h.toast_box.remove_child(c); c.queue_free()
	h.set_boss("", 0.0); h.boss_a = 0.0; h.boss_dead_t = 0.0
	h.banner_t = 0.0; h.save_t = 0.0; h.res_t = 0.0; h.res_wait = 0.0; h.lv_t = 0.0; h.sub_t = 0.0; h.sub_a = 0.0; h.ext_prompt = ""; h.prompt_a = 0.0; h.strip_t = 0.0
	h.wallet_idle = 0.0; h.wallet_slide = 0.0; h.hull = h.hull_max; h.objective.modulate.a = 1.0
	if nodes.has("chain"): nodes.chain.chain = 0; nodes.chain.fade = 0.0; nodes.chain.bonus_t = 0.0; nodes.chain.pop = 0.0
	if nodes.has("reward"): nodes.reward.stamp_t = 0.0
	if nodes.has("jobs"): nodes.jobs.run = {}; nodes.jobs.result = {}
	if nodes.has("pieces"): nodes.pieces.run = {}; nodes.pieces.result = {}
	if nodes.has("ping"): nodes.ping.pip_a = 0.0
	if Game.story: Game.story.active = false

func _hold(sc: String) -> void:
	var c = h.combat
	h.h93.wpn_idle = 0.0; h.h93.vit_idle = 0.0; h.h93.wpn_a = 1.0; h.h93.vit_a = 1.0; h.wallet_idle = 0.0
	h.nut_gain_t = -1.0; h.wpn_pop = 0.0; h.t = 1.0; h.hull_pop = 0.0; h.vig_a = 0.0
	var quiet := sc.begins_with("quiet")
	h.obj_text = (Texts.WIDE_OBJECTIVE if sc == "quiet_wide" else Texts.LONG_OBJECTIVE) if quiet else "Smash the relay clamps (1 of 3 online)"
	if not sc in ["fight", "boss"] and not quiet: h.sub_t = 0.0; h.sub_a = 0.0      # (an idle bark)
	h.obj_t = 4.0 if quiet else 50.0; h.obj_k = 0.0 if quiet else 1.0
	if nodes.has("ping"): nodes.ping.pip_a = 0.0 if quiet else 1.0; nodes.ping.charge = nodes.ping.MAX if sc == "boss" else nodes.ping.MAX * 0.5
	if sc in ["fight", "boss"]:
		h.strip_t = 2.0; c.current = "arc_lancer" if sc == "boss" else "thump_lobber"; h.shown_wpn = c.current
		if nodes.has("chain"): nodes.chain.chain = 24; nodes.chain.shown = 24; nodes.chain.left = 2.0; nodes.chain.bonus = 50; nodes.chain.bonus_t = 1.0
	else: c.current = "arc_lancer"; h.shown_wpn = "arc_lancer"; h.strip_t = 0.0
	match sc:
		"fight":
			if Game.story:
				for i in Game.story.zones.size():
					if str(Game.story.zones[i].get("kind", "")) == "" and not (Game.story.zones[i].get("waves", []) as Array).is_empty(): Game.story.index = i; break
				Game.story.active = true
			h.wave_pop = 0.0
			_sub("dodger", Texts.LONG_LINE)
		"boss":
			h.set_boss("CRANE BOT", 0.2); h.boss_a = 1.0; h.boss_intro = 3.0; h.boss_hit = 0.0; h.banner_t = 0.0; h.boss_shards.clear()
			_sub("SKYHARBOR AUTHORITY", Texts.LONG_LINE)
		"quiet", "quiet_wide":
			h.ext_prompt = "E   SHOP AT GIZMART"; h.prompt_a = 1.0; h.prompt_text = h.ext_prompt
			h.banner_title = "THE CITY IS YOURS"; h.banner_sub = "Skyharbor is free. Explore as long as you like."; h.banner_t = 2.0
			h.save_t = 1.5
			_sub("dodger", Texts.LONG_LINE)
		"job":
			if nodes.has("jobs"):
				var id: String = str(nodes.jobs.JOBS[0].id) if "JOBS" in nodes.jobs else "courier"
				nodes.jobs.run = { id = id, phase = "go", t = 21.3, next = 0, hits = 0, popped = 0, lit = 0, order = [], drone_t = 60.0, count = 0.0, beep = 0 }
		"piece":
			if nodes.has("pieces"): nodes.pieces.run = { id = "gate", stall = true, p = 0.62, intro = 0.0 }; nodes.pieces.beat = {}
		"stamp":
			if nodes.has("reward"): nodes.reward.stamp = { best = 24, nuts = 330, style = 3, title = "FIGHT CLEAR" }; nodes.reward.stamp_len = 2.8; nodes.reward.stamp_t = 1.5; nodes.reward.card.queue_redraw()
			_level("seeker_hive", 5)
		"report":
			h.res = { name = "Roof Gardens Terrace", kills = 14, hits = 0, nuts = 1330, secs = 95.0 }; h.res_len = 9.0; h.res_t = 4.0
			_level("arc_lancer", 3)
		"low": h.hull = 1

func _level(id: String, lv: int) -> void:
	h.lv_id = id; h.lv_level = lv; h.lv_len = 2.4; h.lv_t = 1.0

func _sub(who: String, s: String) -> void:
	h.sub_who = who.to_upper(); h.sub_text = s; h.sub_t = 5.0; h.sub_a = 1.0

func _scene(sc: String) -> void:
	_clear()
	if h.h93: h.h93._layout()
	var tt: Array = { "fight": [["+12 SEEKER HIVE AMMO", ""], ["+25 SPROCKETS", ""]], "boss": [["+12 SEEKER HIVE AMMO", ""], ["+25 SPROCKETS", ""]],
		"quiet": [["RED RING = BOOM", "Step out of the ring, or swing first (F): the wrench bats the Roller back at its friends."], ["LUCKY WASHER  1/3", ""]],
		"report": [["GIZMART RESTOCKED", "SPARK WRENCH, SCRAP MAGNET, RATCHET HANDLE, HULL PLATE MK II"]] }.get("quiet" if sc == "quiet_wide" else sc, [])
	for x in tt: (h.toast_now(x[0], x[1], Color(1, 0.8, 0.3), 90.0).get_meta("d") as Dictionary).born = -10.0      # (slid in)
	for k in 26:
		if k == 20: texts.clear()
		_hold(sc)
		for c in [h.vitals, h.objective, h.wallet, h.collect, h.weapon, h.waves, h.saved, h.prompt]: c.queue_redraw()
		for n in nodes:
			for p in ["card", "chip", "ui", "over"]:
				var c = nodes[n].get(p)
				if c is CanvasItem: c.queue_redraw()
		await get_tree().process_frame
	_hold(sc)

func _bad(k: String, at: String) -> void:
	if not bad.has(k): bad[k] = []
	if not (bad[k] as Array).has(at): bad[k].append(at)

func _judge(sc: String, large: bool, win: Vector2i) -> void:
	var at := "%s %s %dp" % [sc, "LARGE" if large else "NORMAL", win.y]
	var els: Dictionary = log_node._els()
	for e in els.keys(): if not (els[e] as Rect2).has_area(): els.erase(e)
	# hud283's logger takes a few panels' whole boxes: here, what they draw
	var own := { "lvup": Rect2(30, -2, 500, 144), "results": Rect2(24, 18, 370, 236 + A497.v(0, 24)), "wallet": Rect2(17, 5, 256, 66),
		"weapon": Rect2(16, 3, 440, 134), "saved": Rect2(14, 22, A497.v(276, 308), 40), "collect": Rect2(150, 6, 120, 34) }
	for e in own: if els.has(e): els[e] = h.get(e).get_global_transform() * (own[e] as Rect2)
	if els.has("prompt"):
		var lw: float = h.head.get_string_size("SHOP AT GIZMART", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 90.0
		els.prompt = h.prompt.get_global_transform() * Rect2(320 - lw * 0.5, 6, lw, 48)
	if els.has("banner"): els.banner = h.h93.popups().get("banner", els.banner)
	if els.has("wstrip"):
		var jw: float = h.head.get_string_size(str(h.T27.JOB.get(h.combat.current, "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 26.0
		var n := 0
		for id in h.combat.WEAPONS: if id == "arc_lancer" or Game.has(id): n += 1
		var x0 := 392.0 - (n - 1) * 52.0
		els.wstrip = h.wstrip.get_global_transform() * (Rect2(minf(x0 - 20.0, 412.0 - jw), -33, 412.0 - minf(x0 - 20.0, 412.0 - jw), 79) if A497.big() else Rect2(x0 - 34.0 - jw, 1, 412.0 - x0 + 34.0 + jw, 45))
	# what is written on the level-up card fits it
	if large and h.lv_t > 0.0:
		var pk: String = h.combat.PERKS[h.lv_id][h.lv_level - 1]
		els.lvup = h.lvup.get_global_transform() * Rect2(530.0 - maxf(500.0, h.body.get_string_size(pk, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 146.0), -2, maxf(500.0, h.body.get_string_size(pk, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 146.0), 144)
	var vis := get_viewport().get_visible_rect()
	var ks := els.keys()
	for i in ks.size():
		if "Dodger" in str(ks[i]) or "dodger" in str(ks[i]) or ks[i] in ["ping_marker", "boss_shards"]: continue
		var ra: Rect2 = els[ks[i]]
		if not vis.grow(1.0).encloses(ra): _bad("OFF %s" % ks[i], at)
		if not large: digest.append("%s %s %s" % [at, ks[i], ra])
		for j in range(i + 1, ks.size()):
			if "dodger" in str(ks[j]) or ks[j] == "ping_marker": continue
			if str(ks[i]).begins_with("vitals") and str(ks[j]).begins_with("vitals"): continue
			var ix := ra.intersection(els[ks[j]])
			if ix.size.x > 1.5 and ix.size.y > 1.5: _bad("OVER %s / %s by %dx%d" % [ks[i], ks[j], ix.size.x, ix.size.y], at)
	for k: String in texts:
		var px: float = float(texts[k]) * win.y / 900.0
		if not large: digest.append("%s %s %.2f" % [at, k, px]); continue
		if win.y != 720: continue
		var sf := k.get_slice("|", 0)
		if not min_px.has(sf) or px < min_px[sf][0]: min_px[sf] = [px, k.get_slice("|", 1)]
		if px < MIN: _bad("SMALL %s \"%s\" %.1f px" % [sf, k.get_slice("|", 1), px], sc)
