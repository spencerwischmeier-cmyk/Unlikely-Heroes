extends Node
## hud93 (`--no-hud93` restores the old HUD): declutter, so the action stays visible on PC and phone.
## Spencer: "I can hardly see any of what's going on in the game with the menus and HUD screens in the way".
## The beta video showed up to 3 tip cards + objective + subtitle + chain + level-up mid-fight, and AREA CLEAR,
## FIGHT CLEAR and the Area Report all on screen at once. This node sits on the HUD (hud.gd calls a few hooks
## through `Game.hud.h93`) and does five things:
##   1. one tip card at a time: hud.toast() cards with text go through a priority queue (rewards first, then
##      tips; stale ones dropped after 20 s). Mid-combat tips wait unless the teaching director marks them
##      essential (fight_ok); a reward card (washer, page...) shrinks to its one-line title mid-combat. One-line
##      toasts stay, at most 2 at a time (1 on touch).
##   2. end of a fight is one beat after another: a single compact AREA CLEAR stamp at the top (FIGHT CLEAR and
##      the AREA CLEAR banner merged), then the Area Report as a smaller card on the left edge. Never together.
##   3. panels are smaller and tucked into the corners (scale about their corner, smaller again on touch); the
##      centre of the screen holds only the crosshair and the interact prompt.
##   4. idle fade: hull+jet fade to a ghost after a few seconds with nothing changing and no fight, the weapon
##      card likewise; both return on any change, damage or combat. The objective shows in full when it changes,
##      then collapses to a one-line chip. Sprockets/collectibles tuck away sooner.
##   5. combo chain and level-up are small and short (the level-up card 2.4 s, bottom-right above the weapon).
## No enemy health bars exist (bosses keep their bar). `--hud93-test` is a headless check (see _selftest).

const F290 := preload("res://scripts/level/find290/find290.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const Device := preload("res://scripts/device.gd")
const Teach := preload("res://scripts/systems/teach.gd")

static var _args := OS.get_cmdline_user_args()
var off := _args.has("--no-hud93")
var hud: CanvasLayer
var S := 0.78                          # panel scale (PC); 0.7 on touch
var t := 0.0
var _lay_t := 99.0
# tip queue
var queue: Array = []                  # { title, sub, color, seconds, icon, born, essential, reward }
var cur_tip: Control = null
var tip_gap := 0.0
var qt := 0.0                          # queue clock: game time only (the level-up cutaway pauses the game for ~2.7 s; waiting tips must not age then)
# combat / idle tracking
var combat_t := -100.0                 # last time something fought (hit either way, a kill, a bot up)
var vit_idle := 0.0
var wpn_idle := 0.0
var _vit_sig := 0
var _wpn_sig := 0
var vit_a := 1.0
var wpn_a := 1.0
var tips_shown := 0
var tips_dropped := 0

func _ready() -> void:
	if off: return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_attach.call_deferred()

func _attach() -> void:
	hud = Game.hud
	if hud == null or not ("h93" in hud): return
	hud.h93 = self
	hud.toast_max = 8
	hud.wallet_tuck = 3.5
	Game.player_hurt.connect(func(_h): combat_t = t)
	Game.bot_killed.connect(func(_b, _p, _k): combat_t = t)
	Game.bot_hit.connect(func(_b, _a): combat_t = t)
	if hud.combat:
		hud.combat.hull_changed.connect(func(_h, _healed): vit_idle = 0.0)
		hud.combat.weapon_changed.connect(func(_id): wpn_idle = 0.0)
		hud.combat.ammo_changed.connect(func(_id, _a, _m): wpn_idle = 0.0)
		hud.combat.hit_marker.connect(func(_k): wpn_idle = 0.0)
	_layout()
	if _args.has("--hud93-test"): _selftest.call_deferred()

# ---------------------------------------------------------------- layout
func _touch() -> bool:
	return Device.touch()

## scale every panel about its own anchored corner (so each stays tucked into its corner)
func _layout() -> void:
	S = 0.7 if _touch() else 0.78
	S = preload("res://scripts/systems/ui125.gd").hud_scale(S)   # ui125: bigger panels on small touch screens
	S = preload("res://scripts/level/a11y497/a11y497.gd").scale(S)   # a11y497: LARGE text
	var table := {
		"vitals": 1.0, "objective": 1.0, "wallet": 1.0, "collect": 1.0, "boss": 1.1, "weapon": 1.0, "wstrip": 1.0,
		"waves": 1.0, "lvup": 0.82, "results": 0.86, "saved": 0.9, "prompt": 1.05, "banner": 0.62, "subs": 1.12 * preload("res://scripts/systems/ui125.gd").subs_mul(), "toast_box": 1.0,
	}
	for n in table:
		var c: Control = hud.get(n)
		if c == null: continue
		var w: float = c.offset_right - c.offset_left
		var h: float = c.offset_bottom - c.offset_top
		var k: float = S * preload("res://scripts/level/a11y497/a11y497.gd").mul(n, float(table[n]))
		var pv := Vector2(w * c.anchor_left, h * c.anchor_top)
		if not c.scale.is_equal_approx(Vector2(k, k)) or c.pivot_offset != pv: c.queue_redraw()   # (phone: the cached HUD layer redraws)
		c.scale = Vector2(k, k)
		c.pivot_offset = pv
	# the objective hangs under the (smaller) vitals cluster; the area report under the objective chip
	hud.objective.offset_top = 8.0 + 128.0 * S - 14.0 * S
	hud.results.offset_top = hud.objective.offset_top + 60.0 * S + 20.0 + preload("res://scripts/level/a11y497/a11y497.gd").v(0.0, 10.0)
	hud.wallet_tuck = 3.5

## the sprocket gear in screen space (flyers aim for it)
func wallet_gear() -> Vector2:
	var k: float = hud.wallet.scale.x
	var w: float = hud.root.size.x
	return Vector2(w - 18.0 - 232.0 * k, 14.0 + 38.0 * k)

func chain_scale() -> float:
	return S * 0.95

func chain_pos() -> Vector2:
	if preload("res://scripts/level/a11y497/a11y497.gd").big(): return Vector2(410.0, 14.0)      # a11y497: beside the HULL plate, clear of the boss bar
	return Vector2(14.0 + 420.0 * S + 14.0, 8.0 + 6.0 * S)

# ---------------------------------------------------------------- combat state
func in_combat() -> bool:
	if hud.boss_name != "": return true
	if t - combat_t < 4.0: return true
	var st = Game.story
	if st and st.get("active"):
		for b in st.alive:
			if is_instance_valid(b) and not b.get("dead"): return true
	return false

func _fr() -> Node:
	return Game.main.get_node_or_null("FightReward") if Game.main else null

## the end of a fight is playing: the clear stamp is due or up, or the area report is up or waiting
func end_beat() -> bool:
	var fr := _fr()
	if fr and (fr.stamp_t > 0.0 or (fr.count_t > 0.0 and not fr.stamp.is_empty())): return true
	return hud.res_t > 0.0 or hud.res_wait > 0.0

## when the area report may start after a fight clear: once the stamp is done
func report_delay() -> float:
	var fr := _fr()
	if fr and fr.will_stamp(): return 1.3 + 2.8 + 0.35
	return 0.5

func banner_ok(title: String, _sub: String) -> bool:
	# the plain AREA CLEAR banner is merged into the stamp that follows every fight clear
	if title == "AREA CLEAR":
		var fr := _fr()
		if fr and fr.will_stamp(): return false
	return true

# ---------------------------------------------------------------- tips
const REWARD_WORDS := ["WASHER", "PINK SLIP", "SIDE JOB DONE", "CHROME", "RESTOCKED", "PATCHED UP", "GRIPE", "UNVEILED"]

func route_toast(title: String, sub: String, color: Color, seconds: float, icon: String) -> bool:
	if sub == "":
		# one-liners: at most 2 (1 on touch) on screen; the oldest goes, a repeat of one already up is dropped
		var smalls := _smalls()
		for c in smalls: if str(c.get_meta("d").title) == title: return true
		var cap := 1 if _touch() else 2
		while smalls.size() >= cap:
			var old: Control = smalls.pop_front(); hud.toast_box.remove_child(old); old.queue_free()
		return false
	var reward := false
	for w in REWARD_WORDS: if title.to_upper().contains(w): reward = true
	if reward and not in_combat() and F290.repeat_reward(title, sub, color, seconds, icon): return true   # find290: a repeat shows at once, short
	if in_combat() and reward:
		hud.toast_now(title, "", color, minf(seconds, 2.4), icon)      # the pickup, in one line
		return true
	for q in queue:
		if q.title == title: q.sub = sub; return true
	queue.append({ title = title, sub = sub, color = color, seconds = minf(seconds, 6.0), icon = icon, born = qt,
		essential = Teach.showing_essential, reward = reward })
	return true

func _smalls() -> Array:
	var out := []
	for c in hud.toast_box.get_children():
		if c.is_queued_for_deletion(): continue
		var d: Dictionary = c.get_meta("d", {})
		if str(d.get("sub", "x")) == "": out.append(c)
	return out

func _tips_now() -> Array:
	var out := []
	for c in hud.toast_box.get_children():
		if c.is_queued_for_deletion(): continue
		var d: Dictionary = c.get_meta("d", {})
		if str(d.get("sub", "")) != "": out.append(c)
	return out

func _pump_tips(dt: float) -> void:
	var before := queue.size()
	queue = queue.filter(func(q): return qt - float(q.born) < 20.0)
	tips_dropped += before - queue.size()
	if not _tips_now().is_empty():
		tip_gap = 0.9
		return
	tip_gap = maxf(0.0, tip_gap - dt)
	if queue.is_empty() or tip_gap > 0.0: return
	var fight := in_combat()
	var beat := end_beat()
	var best = null
	for q in queue:
		if (fight or beat) and not q.essential: continue
		if best == null or (q.essential and not best.essential) or (q.reward and not best.reward and not best.essential): best = q
	if best == null: return
	queue.erase(best)
	cur_tip = hud.toast_now(best.title, best.sub, best.color, best.seconds, best.icon)
	tips_shown += 1

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if off or hud == null or hud.h93 != self: return
	t += dt
	if not get_tree().paused or _args.has("--no-fix186"): qt += dt
	_lay_t += dt
	if _lay_t > 0.5: _lay_t = 0.0; _layout()
	_pump_tips(dt)
	# objective: open for a few seconds after a change (sooner once a fight starts), then a one-line chip
	var shrink: bool = hud.obj_t > (2.5 if in_combat() else 6.0)
	hud.obj_k = move_toward(hud.obj_k, 1.0 if shrink else 0.0, dt * 3.0)
	# idle fade: hull+jet and the weapon card ghost out when nothing changes
	var pl = hud.player
	var vs: int = hash([hud.hull, pl.get("jumps") if pl else 0, (float(pl.get("dash_cd")) > 0.0) if pl and pl.get("dash_cd") != null else false])
	if vs != _vit_sig: _vit_sig = vs; vit_idle = 0.0
	vit_idle += dt
	var cb = hud.combat
	var ws: int = hash([cb.current, cb.overheated, snappedf(cb.heat, 0.05), cb.ammo(cb.current) if cb.uses_ammo(cb.current) else 0]) if cb else 0
	if ws != _wpn_sig: _wpn_sig = ws; wpn_idle = 0.0
	wpn_idle += dt
	var fight: bool = in_combat()
	var hurt: bool = hud.hull < hud.hull_max
	var vit_on: bool = fight or hurt or vit_idle < 4.0 or hud.hull <= 2
	var wpn_on: bool = fight or wpn_idle < 5.0 or hud.strip_t > 0.0 or (cb != null and bool(cb.overheated))
	vit_a = move_toward(vit_a, 1.0 if vit_on else 0.28, dt * (4.0 if vit_on else 0.9))
	wpn_a = move_toward(wpn_a, 1.0 if wpn_on else 0.28, dt * (4.0 if wpn_on else 0.9))
	_fade(hud.vitals, vit_a)
	_fade(hud.weapon, wpn_a)
	_fade(hud.wstrip, wpn_a)

func _fade(c: Control, a: float) -> void:
	if absf(c.modulate.a - a) < 0.004: return
	c.modulate.a = a
	c.queue_redraw()      # (phone: the HUD cache only re-renders a panel that redraws)

# ---------------------------------------------------------------- geometry (screen space, for the test)
func _xf_rect(c: Control, local: Rect2) -> Rect2:
	return c.get_global_transform_with_canvas() * local

## the popups on screen right now, name -> screen rect
func popups() -> Dictionary:
	var out := {}
	var tips := _tips_now()
	for i in tips.size():
		var c: Control = tips[i]
		out["tip%d" % i] = _xf_rect(c, Rect2(Vector2.ZERO, c.size))
	var sm := _smalls()
	for i in sm.size():
		var c: Control = sm[i]
		out["small%d" % i] = _xf_rect(c, Rect2(Vector2.ZERO, c.size))
	if hud.banner_t > 0.0 and hud.banner_title != "":
		var tw: float = hud.head.get_string_size(hud.banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		var sw: float = hud.body.get_string_size(hud.banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x if hud.banner_sub != "" else 0.0
		var w := maxf(tw, sw) + 120.0
		var h := 116.0 if hud.banner_sub != "" else 84.0
		out["banner"] = _xf_rect(hud.banner, Rect2(640.0 - w * 0.5, 10, w, h))
	var fr := _fr()
	if fr:
		var r: Rect2 = fr.stamp_rect()
		if r.size.x > 0.0: out["stamp"] = r
	if hud.res_t > 0.0 and not hud.res.is_empty(): out["report"] = _xf_rect(hud.results, Rect2(24, 18, 370, 236 + preload("res://scripts/level/a11y497/a11y497.gd").v(0, 24)))
	if hud.lv_t > 0.0 and hud.lv_id != "": out["levelup"] = _xf_rect(hud.lvup, Rect2(30, -2, 500, 144))
	var hc: Node = Game.main.get_node_or_null("HitChain") if Game.main else null
	if hc:
		var r: Rect2 = hc.chip_rect()
		if r.size.x > 0.0: out["chain"] = r
	if hud.sub_a > 0.01: out["subs"] = _xf_rect(hud.subs, Rect2(520.0 - 310.0, 0, 620, 160))
	return out

## the fixed panels (never overlapped by a popup)
func panels() -> Dictionary:
	var big: bool = preload("res://scripts/level/a11y497/a11y497.gd").big()      # a11y497: the chain sits beside the HULL plate, over the longer jet strip
	return {
		"vitals": _xf_rect(hud.vitals, Rect2(8, 7, 382 if big else 410, 125)),
		"jets": _xf_rect(hud.vitals, Rect2(176, 92, 262 if big else 232, 32)),
		"objective": _xf_rect(hud.objective, Rect2(30, 14, 640 if hud.obj_k < 0.5 else 300, 82 if hud.obj_k < 0.5 else 32)),
		"wallet": _xf_rect(hud.wallet, Rect2(10, 0, 268, 76)),
		"weapon": _xf_rect(hud.weapon, Rect2(8, 4, 450, 140)),
	}

func centre_rect() -> Rect2:
	var sz: Vector2 = hud.root.size
	return Rect2(sz.x * 0.35, sz.y * 0.3, sz.x * 0.3, sz.y * 0.4)

# ---------------------------------------------------------------- --hud93-test
## Headless: simulates a busy mid-fight moment and the end-of-fight beats, then asserts
##   - never more than 1 tip card on screen, and none mid-combat (the essential one aside)
##   - no two popups overlap, and none overlaps the vitals / objective / sprocket / weapon panels
##   - the centre region (middle 30% x 40% of the screen) holds no popup
##   - the clear stamp, the (merged) AREA CLEAR banner and the area report never play together
##   - hull+jet and the weapon card fade when idle and snap back on damage
## Run: godot --headless --path . -- --no-title --no-cutscenes --hud93-test --save=hud93   (also fine with --no-bots)
func _selftest() -> void:
	var fails: Array = []
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var cb = hud.combat
	var fr := _fr()
	var st = Game.story
	if cb == null or fr == null or st == null: print("[hud93-test] FAIL missing parts"); get_tree().quit(1); return
	Game.input_locked = false
	hud.sub_text = ""
	var zid := ""
	var zname := ""
	for z in st.zones: if str(z.get("kind", "")) == "": zid = str(z.id); zname = str(z.get("name", "")); break
	# ---- the busy moment: fighting, then everything lands at once
	combat_t = t
	Game.objective_set.emit("t", "Clear the docks of Grudd's bots before the barge leaves")
	for i in 5: hud.toast("TIP %d" % i, "A long hint about something, to read when it is quiet, number %d." % i, Color(0.55, 0.9, 1.0), 4.0, "up")
	hud.toast("LUCKY WASHER  1/3", "Lucky! Trade washers for cosmetics and cheats.", Color(1, 0.82, 0.3))
	for i in 4: hud.toast_small("+%d SEEKER HIVE AMMO" % (i + 1), Color(1, 0.8, 0.25))
	Snd.line_started.emit("x", "vesk", "Nice one, Dodger! That is the last of them, I hope.")
	var seen := {}
	var max_tips := 0
	var tips_in_combat := 0
	var stamp_and_report := 0
	var banner_and_stamp := 0
	var overlaps: Array = []
	var in_centre: Array = []
	var phase_b := false
	var t0 := t
	while t - t0 < 24.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if not phase_b: combat_t = t
		if t - t0 >= 3.0 and not phase_b:
			phase_b = true
			combat_t = -100.0
			# the fight ends: clear stamp + banner + report + a level-up + a chain
			Game.zone_entered.emit(zid)
			if zid == "": fr.begin_fight()      # --no-bots: the story never started, so there are no zones; drive the fight reward directly
			hud.zone_run.kills = 9; hud.zone_run.hits = 1
			var hc: Node = Game.main.get_node_or_null("HitChain")
			if hc: hc.chain = 14; hc.shown = 14; hc.left = 2.5; hc.pop = 1.0
			fr.fight_best = 14; fr.fight_nuts = 330
			Game.zone_cleared.emit(zid)
			if zid == "": fr.finish_fight("FIGHT CLEAR")
			hud.show_banner("AREA CLEAR", zname, Color(0.5, 1, 0.6))
			cb.weapon_level_up.emit("arc_lancer", 2)
			Snd.line_started.emit("x", "dodger", "That was a messy one, boss.")
			hud.toast("SIDE JOB DONE", "Sprint: +120 sprockets", Color(0.6, 1, 0.5), 4.0, "star")
		var pops := popups()
		for k in pops: seen[str(k).rstrip("0123456789")] = true
		var tips := 0
		for k in pops: if str(k).begins_with("tip"): tips += 1
		max_tips = maxi(max_tips, tips)
		if not phase_b and tips > 0: tips_in_combat += 1
		if hud.res_t > 0.0 and fr.stamp_t > 0.0: stamp_and_report += 1
		if pops.has("banner") and pops.has("stamp"): banner_and_stamp += 1
		var keys := pops.keys()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				if (pops[keys[i]] as Rect2).grow(-1.0).intersects((pops[keys[j]] as Rect2).grow(-1.0)):
					var tag := "%s/%s" % [keys[i], keys[j]]
					if not overlaps.has(tag): overlaps.append(tag)
			var pn := panels()
			for p in pn:
				if (pops[keys[i]] as Rect2).grow(-1.0).intersects((pn[p] as Rect2).grow(-1.0)):
					var tag2 := "%s/%s" % [keys[i], p]
					if not overlaps.has(tag2): overlaps.append(tag2)
			if (pops[keys[i]] as Rect2).intersects(centre_rect()) and not in_centre.has(keys[i]): in_centre.append(keys[i])
	if max_tips > 1: fails.append("max tip cards %d" % max_tips)
	if tips_in_combat > 0: fails.append("%d frames with a tip mid-combat" % tips_in_combat)
	if stamp_and_report > 0: fails.append("stamp and report together for %d frames" % stamp_and_report)
	if banner_and_stamp > 0: fails.append("banner and stamp together")
	if not overlaps.is_empty(): fails.append("overlapping: " + ", ".join(overlaps))
	if not in_centre.is_empty(): fails.append("in the centre: " + ", ".join(in_centre))
	for need in ["stamp", "report", "levelup", "tip"]: if not seen.has(need): fails.append("never saw " + need)
	if seen.has("banner"): fails.append("AREA CLEAR banner was not merged away")
	if tips_shown < 2: fails.append("only %d tips came through the queue" % tips_shown)
	# ---- idle fade
	var t1 := t
	while t - t1 < 9.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var idle_v := vit_a
	var idle_w := wpn_a
	if idle_v > 0.5: fails.append("vitals did not fade idle (%.2f)" % idle_v)
	if idle_w > 0.5: fails.append("weapon did not fade idle (%.2f)" % idle_w)
	if hud.obj_k < 0.9: fails.append("objective did not collapse (%.2f)" % hud.obj_k)
	cb.hull_changed.emit(maxi(1, hud.hull - 1), false)
	t1 = t
	while t - t1 < 1.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if vit_a < 0.9: fails.append("vitals did not return on damage (%.2f)" % vit_a)
	print("[hud93-test] tips shown %d dropped %d, max tip cards %d, popups seen %s, idle vitals %.2f weapon %.2f objective %.2f" % [tips_shown, tips_dropped, max_tips, str(seen.keys()), idle_v, idle_w, hud.obj_k])
	print("[hud93-test] %s %s" % ["PASS" if fails.is_empty() else "FAIL", "; ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
