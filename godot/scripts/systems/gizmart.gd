extends Node
## Gizmart, the vending-machine shop. Places a kiosk at every Game.level.shop_spots entry (Kit prop
## "gizmart_kiosk"), shows a prompt when Vesk walks up, and opens the shop on "interact" (E / pad Y,
## added at runtime when the project has no such action). Buying spends sprockets (Game.spend_nuts)
## and unlocks the item (Game.unlock). The game pauses while the shop is open.
## Debug: --shop-open opens the first shop right away without pausing (for screenshots; --shop-row=<n> selects
## a row), --rich adds 2000 sprockets.
## Vesk's upgrades (systems/upgrades.gd) are sold here too: a kiosk lists the ones in its stock whose
## story gate is done, and the list scrolls past MAX_ROWS rows. `--no-upgrades` leaves only the weapons.
## Touch: drag the rows to scroll; tap a row to pick it, tap it again to buy (a drag never buys); BACK leaves.
## UX pass (2026-12-04, `--no-ux-pass` turns it off): the Fix-It Fund's donations sit under their own "FIX-IT FUND"
## header (gifts to the city: no power), the info line names the buy key for the device in hand, pressing an item
## you already own says so (it used to do nothing), and a donation's thank-you reads in gold like a purchase.
## Always on: one key press buys once (Space / pad A are both "jump" and "ui_accept": they used to buy twice).

const ITEMS := {
	"scatter_bloom": { name = "SCATTER BLOOM", price = 500, kind = "Weapon",
		desc = "Fires a fan of petal-shaped shrapnel. Close range, big bloom. Point-blank blasts shove bots back." },
	"thump_lobber": { name = "THUMP LOBBER", price = 1000, kind = "Weapon",
		desc = "Lobs bouncing thump-bombs over cover. Arcs, bounces, thumps. {fire} again to pop it in the air." },
	"seeker_hive": { name = "SEEKER HIVE", price = 1500, kind = "Weapon",
		desc = "Releases a swarm of homing micro-drones. Hold {fire} to lock on, let go to send them." },
}
const RANGE := 2.8
const Upg := preload("res://scripts/systems/upgrades.gd")
const E495 := preload("res://scripts/level/econ495/econ495.gd")   # econ495: shelf order, goal, facts (`--no-econ495`)
const Fund := preload("res://scripts/systems/fixit_fund.gd")   # the Fix-It Fund's late donations (`--no-fixit-fund`)
const MAX_ROWS := 4
const GizmartActor := preload("res://scripts/chars/gizmart_actor.gd")
const Device := preload("res://scripts/device.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const P498 := preload("res://scripts/level/pad498/pad498.gd")
const T27 := preload("res://scripts/systems/teach27.gd")   # weapon jobs in the shop line (`--no-teach27`)
## Tune-Up Bench (2026-12-09): weapon mods under their own header after the stock, opened by weapon level and paid in
## Chrome Nibs (systems/tuneup.gd). A fitted mod's row switches it off and on. `--no-tuneup` hides them.
const Tune := preload("res://scripts/systems/tuneup.gd")
const T495 := preload("res://scripts/level/text495/text495.gd")   # the shop lines' wording (`--no-text495`)
const NIB := Color(0.78, 0.9, 1.0)

var kiosks: Array = []        # { node: Node3D, spot: Dictionary, front: Vector3 }
var near := -1
var open_i := -1
var hello_cd := 0.0

var layer: CanvasLayer
var prompt: Label
var hud_prompt := false
var panel: Control
var list: VBoxContainer
var rows: Array = []          # { id, button: Button }
var scroll: ScrollContainer
var shown := {}               # kiosk index -> ids listed last visit (new ones = a restock line)
var font: Font
var prev_mouse := Input.MOUSE_MODE_CAPTURED
var ux := not OS.get_cmdline_user_args().has("--no-ux-pass")
var _buy_frame := -1
var fund_header: Control
var bench_header: Control
var bench: Control             # ui/bench_screen.gd: the upgrade tree
const BenchScreen := preload("res://scripts/ui/bench_screen.gd")
const HEADER_H := 46.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact", 0.5)
		var k := InputEventKey.new(); k.physical_keycode = KEY_E; InputMap.action_add_event("interact", k)
		var j := InputEventJoypadButton.new(); j.button_index = JOY_BUTTON_Y; InputMap.action_add_event("interact", j)
	_build_ui()
	preload("res://scripts/level/a799/a799.gd").attach(self)   # a799: subtitles while the shop is open
	_place_kiosks.call_deferred()
	if OS.get_cmdline_user_args().has("--rich"): Game.add_nuts.call_deferred(2000)
	if OS.get_cmdline_user_args().has("--shop-open"):
		get_tree().create_timer(0.5).timeout.connect(func(): if kiosks.size() > 0: _open(0, false); _debug_row())
	for arg in OS.get_cmdline_user_args():   # --bench-open[=<weapon>[:<row>:<col>]]: the upgrade tree screen (screenshots)
		if arg.begins_with("--bench-open"):
			var spec := arg.substr(13) if arg.length() > 13 else ""
			get_tree().create_timer(0.9).timeout.connect(func():
				if kiosks.is_empty(): return
				_open(0, false)
				var q := spec.split(":")
				_open_bench()
				if q.size() > 0 and q[0] != "": bench.weapon = q[0]; bench._pick_default()
				if q.size() > 2: bench.row = int(q[1]); bench.col = int(q[2]))

func _place_kiosks() -> void:
	if Game.level == null: return
	var spots = Game.level.get("shop_spots")
	if not (spots is Array): return
	for s in spots:
		var yaw: float = s.get("yaw", 0.0)
		var k := Kit.place(Game.level, "gizmart_kiosk", s.pos, yaw, 1.0, true)
		k.name = "Gizmart%d" % kiosks.size()
		# the kiosk keeps its collision; its body is the animated Gizmart (live screen face, bob and lean)
		var actor: Node3D = null
		if ResourceLoader.exists("res://models/chars/gizmart.glb"):
			for c in k.get_children():
				if not (c is StaticBody3D): c.queue_free(); k.remove_child(c)
			actor = GizmartActor.new(); actor.name = "GizmartActor"; k.add_child(actor)
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		Kit.set_glow(k, "grin", Color(0.55, 1, 0.45), 3.0)
		Kit.set_glow(k, "eyes", Color(0.55, 1, 0.45), 3.0)
		_kiosk_sign(k)
		# plaza178: Dodger Ping marks the shop (`--no-plaza178`)
		if not OS.get_cmdline_user_args().has("--no-plaza178"): k.add_to_group("ping_reveal"); k.set_meta("ping_icon", "shop")
		kiosks.append({ node = k, spot = s, front = (s.pos as Vector3) + fwd * 1.5, actor = actor })

func _process(dt: float) -> void:
	hello_cd -= dt
	_tick_ui(dt)
	if open_i >= 0:
		_shop_input()
		return
	near = -1
	if Game.player and not Game.input_locked and not get_tree().paused and not preload("res://scripts/level/f1041/f1041.gd").down():     # f1041: not for a Vesk who is down
		var p: Vector3 = Game.player.global_position
		for i in kiosks.size():
			var f: Vector3 = kiosks[i].front
			if Vector2(p.x - f.x, p.z - f.z).length() < RANGE and absf(p.y - f.y) < 2.0: near = i
		if preload("res://scripts/level/prompt291/prompt291.gd").ON: near = preload("res://scripts/level/prompt291/prompt291.gd").kiosk_near(self, p)     # prompt291: counter side, same floor, in sight, held at the edge
	var pad: bool = Game.player != null and Game.player.get("using_pad") == true
	prompt.text = preload("res://scripts/level/prompt291/prompt291.gd").shop_key(pad) + "   SHOP AT GIZMART"     # prompt291: the button glyph, not its word
	# the HUD draws the prompt (key cap or pad button in a panel); fall back to our own label without it
	var hud_ok: bool = Game.hud != null and Game.hud.has_method("show_prompt")
	prompt.visible = near >= 0 and not hud_ok
	if hud_ok:
		if near >= 0: Game.hud.show_prompt(prompt.text); hud_prompt = true
		elif hud_prompt: Game.hud.hide_prompt(); hud_prompt = false
	if near >= 0:
		var g := sin(Time.get_ticks_msec() / 1000.0 * 4.0) * 0.5 + 0.5
		prompt.modulate.a = 0.75 + 0.25 * g
		if Input.is_action_just_pressed("interact"): _open(near)

## --shop-row=<n>: with --shop-open, select row n (screenshots of the lower, scrolled rows).
func _debug_row() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shop-row=") and rows.size() > 0:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # (after the rows are laid out, so the list scrolls to it)
			rows[clampi(int(a.substr(11)), 0, rows.size() - 1)].button.grab_focus()

# ---------------------------------------------------------------- open / close / buy
func _open(i: int, pause := true) -> void:
	open_i = i
	prompt.visible = false
	if hud_prompt: Game.hud.hide_prompt(); hud_prompt = false
	Game.input_locked = true
	if pause: preload("res://scripts/level/menu500/menu500.gd").pause(get_tree())   # menu500: no freeze
	else: get_tree().paused = false
	prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var stock: Array = kiosks[i].spot.get("stock", [])
	_fill(stock)
	panel.visible = true
	panel.modulate.a = 0.0
	var fit := preload("res://scripts/systems/ui125.gd").panel_fit(Vector2(W, panel.offset_bottom - panel.offset_top))   # ui125: bigger on a small touch screen
	panel.scale = Vector2(0.92, 0.92) * fit
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15); tw.tween_property(panel, "scale", Vector2.ONE * fit, 0.18).set_trans(Tween.TRANS_BACK)
	Snd.play("ui_select", -4)
	Kit.flash(kiosks[i].node, "grin", Color(0.55, 1, 0.45), 9.0, 3.0, 0.5)
	_mood(i, "hello", 1.6)
	Snd.play("gizmart_chime", -6, 0.0, 0.0)
	var now_ids := rows.map(func(r): return r.id)
	var fresh := shown.has(i) and now_ids.any(func(x): return not (shown[i] as Array).has(x))
	shown[i] = now_ids
	if fresh:
		Snd.bark("gizmart", "restock"); hello_cd = 20.0
		info_text = "NEW STOCK! Gizmart restocks as Skyharbor gets less broken."
	elif hello_cd <= 0.0 and not preload("res://scripts/level/l858/l858.gd").citizen_talks(): Snd.bark("gizmart", "hello"); hello_cd = 20.0     # l858: not over a citizen's thank-you
	if rows.size() > 0: rows[0].button.grab_focus()
	E495.opened(self, fresh)

## Gizmart pulls a face on his screen (see scripts/chars/gizmart_actor.gd).
func _mood(i: int, m: String, secs: float) -> void:
	if i < 0 or i >= kiosks.size(): return
	var a = kiosks[i].get("actor")
	if a and is_instance_valid(a): a.mood(m, secs)

func _close() -> void:
	if open_i < 0: return
	if bench and bench.visible: bench.visible = false
	_mood(open_i, "happy", 1.5)
	open_i = -1
	panel.visible = false
	preload("res://scripts/level/flake277/flake277.gd").unpause(get_tree(), func(): return open_i < 0)   # flake277: one tick first, so the closing press can't dash Vesk
	Game.input_locked = false
	Input.mouse_mode = prev_mouse
	Snd.play("ui_back", -4)
	if not (Snd.voice_player and Snd.voice_player.playing) and not preload("res://scripts/level/l858/l858.gd").citizen_talks(): Snd.bark("gizmart", "bye")     # l858

## A blurb with its "{fire}" button worded for the device in hand (hint_devices.gd's rule: touch, pad, keyboard),
## e.g. "Click again" / "Pull RT again" / "Tap FIRE again". The token may start a sentence or sit mid-sentence.
func _desc(d: String) -> String:
	if not d.contains("{fire}"): return d
	var dev := HintDev.device()
	var start := HintDev.pick({ kb = "Click", pad = "Pull {fire}", touch = "Tap FIRE" }, dev)
	var mid := HintDev.pick({ kb = "the mouse button", pad = "{fire}", touch = "FIRE" }, dev)
	var i := d.find("{fire}")
	var sentence_start := i == 0 or d.substr(maxi(0, i - 2), 2) == ". "
	return d.replace("{fire}", start if sentence_start else mid)

## A weapon from ITEMS or an upgrade from systems/upgrades.gd (its price follows the difficulty).
func _item(id: String) -> Dictionary:
	if id == "bench":
		return { name = "TUNE-UP BENCH", kind = "weapon upgrades", price = 0, color = NIB,
			desc = "Pick an upgrade path for each weapon and fit its parts with Chrome Nibs. Every path ends in an Evolution finisher." }
	if Tune.MODS.has(id):
		var m: Dictionary = Tune.MODS[id].duplicate()
		m.kind = "V%d mod" % int(m.lv)
		return m
	if ITEMS.has(id):
		if not Upg.old_prices(): return ITEMS[id]
		var w: Dictionary = ITEMS[id].duplicate(); w.price = Upg.OLD_PRICES[id]   # --old-prices (A/B)
		return w
	if Fund.ITEMS.has(id):
		var f: Dictionary = Fund.ITEMS[id].duplicate(); f.price = Fund.price(id)
		return f
	if not Upg.ITEMS.has(id): return {}
	var it: Dictionary = Upg.ITEMS[id].duplicate()
	it.price = Upg.price(id)
	return it

func _is_upgrade(id: String) -> bool:
	return Upg.ITEMS.has(id)

## one press, one buy: Space / pad A arrive both as "jump" (_shop_input) and as the row button's ui_accept press
func _press_buy(id: String) -> void:
	if _buy_frame == Engine.get_process_frames(): return
	_buy_frame = Engine.get_process_frames()
	_buy(id)

func _buy(id: String) -> void:
	var it: Dictionary = _item(id)
	if it.is_empty(): return
	if id == "bench": _open_bench(); return
	if Tune.MODS.has(id): _buy_mod(id, it); return
	if Game.has(id):
		if ux:
			info_text = P498.keep(_status(id), _status.bind(id))
			Snd.play("ui_move", -6)
			_refresh()
		return
	if Game.spend_nuts(int(it.price)):
		Game.unlock(id)
		preload("res://scripts/level/dodger496/dodger496.gd").bought(_owned_n())     # dodger496: Dodger on the first buy
		Snd.play("shop_buy", -2)
		Snd.voice_queue.clear()
		if Snd.voice_player: Snd.voice_player.stop()
		Snd.bark("gizmart", "upgrade" if _is_upgrade(id) and randf() < 0.7 else "buy")
		_vesk_buy_line()
		Kit.flash(kiosks[open_i].node, "grin", Color(1, 0.9, 0.3), 12.0, 3.0, 0.8)
		_mood(open_i, "excited", 2.0)
		info_text = ("%s fitted to Vesk. Nice and snug." if _is_upgrade(id) else "%s: Skyharbor thanks you. No refunds." if Fund.ITEMS.has(id) else "%s added to your arsenal.") % it.name
		if ux and Fund.ITEMS.has(id): info_text = "%s: Skyharbor thanks you. No refunds, lots of gratitude." % it.name
		_fx_buy(id)
		E495.bought(self, id)
	else:
		Snd.play("shop_deny", -2)
		if not (Snd.voice_player and Snd.voice_player.playing): Snd.bark("gizmart", "poor")
		_mood(open_i, "sad", 1.6)
		info_text = "Not enough sprockets! You need %d more." % (int(it.price) - Game.nuts())
		_fx_deny(id)
	_refresh()

## Tune-Up Bench row: locked (weapon level too low), fitted (switch off/on), or buy with Chrome Nibs.
func _buy_mod(id: String, it: Dictionary) -> void:
	var wname: String = Game.combat.weapon_name(it.weapon) if Game.combat else ""
	if Tune.owned(id):
		var now_on := Tune.toggle(id)
		Snd.play("ui_select" if now_on else "ui_back", -4)
		info_text = "%s switched %s. Switch it back any time, free of charge. Gizmart is generous like that." % [it.name, "ON" if now_on else "OFF"]
	elif not Tune.slot_open(id):
		Snd.play("shop_deny", -4)
		info_text = "This slot opens when the %s reaches V%d. Keep using it!" % [wname, int(it.lv)]
		_fx_deny(id)
	elif Tune.buy(id):
		preload("res://scripts/level/dodger496/dodger496.gd").bought(_owned_n())
		Snd.play("shop_buy", -2)
		Snd.voice_queue.clear()
		if Snd.voice_player: Snd.voice_player.stop()
		Snd.bark("gizmart", "upgrade" if randf() < 0.7 else "buy")
		Kit.flash(kiosks[open_i].node, "grin", Color(0.8, 0.9, 1.0), 12.0, 3.0, 0.8)
		_mood(open_i, "excited", 2.0)
		info_text = "%s fitted to the %s. Tuned up and ready." % [it.name, wname]
		_fx_buy(id)
	else:
		Snd.play("shop_deny", -2)
		if not (Snd.voice_player and Snd.voice_player.playing): Snd.bark("gizmart", "poor")
		_mood(open_i, "sad", 1.6)
		info_text = "You need %s. %s" % [T495.more(int(it.price) - Tune.nibs(), "Chrome Nib"), T495.nib_tip()]
		_fx_deny(id)
	_refresh()

## how many of the shop's things Vesk has
func _owned_n() -> int:
	var all: Array = ITEMS.keys() + Upg.ITEMS.keys() + Fund.ITEMS.keys()
	return all.filter(func(k): return Game.has(k)).size() + Tune.MODS.keys().filter(func(k): return Tune.owned(k)).size()

func _vesk_buy_line() -> void:
	# Vesk grumbles once Gizmart's pitch is done (queued behind it)
	if randf() < 0.6:
		var ids := ["vesk_buy_1", "vesk_buy_2"]
		Snd.voice(ids.pick_random())

func _shop_input() -> void:
	if bench and bench.visible: return   # the bench screen reads its own keys
	if P496.back(Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("interact")):   # pad496: Circle leaves, Cross buys, however they are bound
		_close(); return
	var f := panel.get_viewport().gui_get_focus_owner()
	if P496.steps(Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("move_back")) and not (Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("ui_down")):   # menus206: the stick is both, and the focus already moved
		var idx := -1
		for i in rows.size(): if rows[i].button == f: idx = i
		var step := -1 if Input.is_action_just_pressed("move_forward") else 1
		if rows.size() > 0:
			idx = clampi(idx + step, 0, rows.size() - 1); rows[idx].button.grab_focus(); Snd.play("ui_move", -8)
	if Input.is_action_just_pressed("jump") and not P496.P501.step():     # pad501: JUMP on the d-pad bought on every step
		for r in rows: if r.button == f: _press_buy(r.id)

# ---------------------------------------------------------------- UI
## The shop window is drawn in code in the HUD's style (scripts/ui/hud_draw.gd): an animated
## Gizmart screen face, a scrolling LED ticker, a wallet chip, item rows with emblem medallions,
## a light sweep on the selected row, coin confetti on a purchase and a shake when you're short.
const HD := preload("res://scripts/ui/hud_draw.gd")
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const GREEN := Color(0.55, 1.0, 0.45)
const GOLD := Color(1.0, 0.82, 0.3)
const TICKER := "SKYHARBOR SKY-HIGH EDITION   +++   PRICES SO LOW THEY FLOAT! (PRICES DO NOT FLOAT.)   +++   NO REFUNDS, NO RETURNS, NO QUESTIONS   +++   NOW WITH 12% MORE BLAST   +++   "
const U495 := preload("res://scripts/level/ui495/ui495.gd")   # ui495: PC spacing / alignment fixes (--no-ui495)
const W := 840.0
const ROW_H := 104.0
const ROW_GAP := 12.0
const ROWS_Y := 138.0

var info_text := ""
var marquee: Control
var fx: Control
var open_t := 0.0                # seconds since the shop opened (row stagger)
var face_mood := "hello"
var face_mood_t := 0.0
var confetti: Array = []         # { p, v, rot, spin, col, life }
var shake := {}                  # row id -> seconds left
var wallet_shown := 0.0
var wallet_pop := 0.0
var last_tick := 0.0

static func _anchor(c: Control, a: Vector2, r: Rect2) -> void:
	c.anchor_left = a.x; c.anchor_right = a.x; c.anchor_top = a.y; c.anchor_bottom = a.y
	c.offset_left = r.position.x; c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x; c.offset_bottom = r.position.y + r.size.y

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _build_ui() -> void:
	font = HD.head_font()
	layer = CanvasLayer.new(); layer.layer = 40; add_child(layer)
	prompt = _label(26, GREEN)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.visible = false
	layer.add_child(prompt)
	_anchor(prompt, Vector2(0.5, 0.5), Rect2(-250, 120, 500, 40))
	panel = Control.new()
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(panel)
	_anchor(panel, Vector2(0.5, 0.5), Rect2(-W * 0.5, -280, W, 560))
	panel.draw.connect(_draw_panel)
	marquee = Control.new(); marquee.clip_contents = true; marquee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marquee.position = Vector2(198, 80); marquee.size = Vector2(U495.v(404, 420), 30)
	marquee.draw.connect(_draw_marquee)
	panel.add_child(marquee)
	list = VBoxContainer.new(); list.add_theme_constant_override("separation", int(ROW_GAP))
	# rows scroll past MAX_ROWS (wheel / drag; the pad and keys follow the focused row)
	scroll = ScrollContainer.new(); scroll.position = Vector2(20, ROWS_Y); scroll.size = Vector2(W - 40, ROW_H)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true
	var vb := scroll.get_v_scroll_bar(); vb.custom_minimum_size.x = 12
	var trk := StyleBoxFlat.new(); trk.bg_color = Color(0.03, 0.1, 0.06, 0.8); trk.set_corner_radius_all(6)
	var grb := StyleBoxFlat.new(); grb.bg_color = Color(GREEN, 0.7); grb.set_corner_radius_all(6)
	vb.add_theme_stylebox_override("scroll", trk)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: vb.add_theme_stylebox_override(k, grb)
	scroll.add_child(list)
	panel.add_child(scroll)
	bench = BenchScreen.new()
	layer.add_child(bench)
	bench.closed.connect(_bench_closed)
	fx = Control.new(); fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.draw.connect(_draw_fx)
	fx.z_index = 10
	panel.add_child(fx)

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0.04, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _fill(stock: Array) -> void:
	for c in list.get_children(): list.remove_child(c); c.queue_free()
	rows.clear()
	open_t = 0.0
	_tap_sel = ""
	var empty := StyleBoxEmpty.new()
	fund_header = null
	for id in E495.shelf(self, stock):
		var it: Dictionary = _item(id)
		if it.is_empty(): continue
		if _is_upgrade(id) and not Upg.available(id): continue
		if Fund.ITEMS.has(id) and not Fund.available(id): continue
		if ux and Fund.ITEMS.has(id) and fund_header == null:
			fund_header = Control.new(); fund_header.custom_minimum_size = Vector2(W - 56, HEADER_H)
			fund_header.mouse_filter = Control.MOUSE_FILTER_PASS
			fund_header.draw.connect(_draw_fund_header)
			list.add_child(fund_header)
		var b := Button.new()
		b.custom_minimum_size = Vector2(W - 56, ROW_H)
		b.focus_mode = Control.FOCUS_ALL
		for s in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(s, empty)
		b.draw.connect(_draw_row.bind(b, id))
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # a thumb dragging on a row scrolls the list (touch)
		b.gui_input.connect(_row_input)
		b.pressed.connect(_row_pressed.bind(id))
		b.mouse_entered.connect(func(): if not Device.touch() and not b.has_focus(): b.grab_focus(); Snd.play("ui_move", -10))
		b.focus_entered.connect(func(): info_text = P498.keep(_status(id), _status.bind(id)))
		list.add_child(b)
		rows.append({ id = id, button = b })
	bench_header = null
	if not Tune.is_off() and Tune.TREE.keys().any(func(w): return Game.has(w)):   # one row opens the upgrade tree screen
		var b := Button.new()
		b.custom_minimum_size = Vector2(W - 56, ROW_H)
		b.focus_mode = Control.FOCUS_ALL
		for st in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(st, empty)
		b.draw.connect(_draw_row.bind(b, "bench"))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.gui_input.connect(_row_input)
		b.pressed.connect(_row_pressed.bind("bench"))
		b.mouse_entered.connect(func(): if not Device.touch() and not b.has_focus(): b.grab_focus(); Snd.play("ui_move", -10))
		b.focus_entered.connect(func(): info_text = P498.keep(_status("bench"), _status.bind("bench")))
		list.add_child(b)
		rows.append({ id = "bench", button = b })
	if U495.on() and rows.size() <= MAX_ROWS:   # ui495: no scroll bar, so the rows take its room
		for r in rows: (r.button as Button).custom_minimum_size.x = W - 44
	var vis := mini(rows.size(), MAX_ROWS)
	var list_h := vis * (ROW_H + ROW_GAP) - ROW_GAP
	if fund_header and rows.size() <= MAX_ROWS: list_h += HEADER_H + ROW_GAP   # (all of it fits: no scroll for the header)
	scroll.size = Vector2(W - 40, list_h)
	scroll.scroll_vertical = 0
	var h := ROWS_Y + list_h + ROW_GAP + (92.0 if not ux else 114.0)   # (ux: room for a two-line info line over the key hints)
	_anchor(panel, Vector2(0.5, 0.5), Rect2(-W * 0.5, -h * 0.5, W, h))
	panel.pivot_offset = Vector2(W * 0.5, h * 0.5)
	wallet_shown = Game.nuts()
	info_text = ""
	face_mood = "hello"; face_mood_t = 1.6
	_refresh()

## touch: how far the finger has moved since it went down (a scroll drag is not a buy), and the row the last
## tap picked (the next tap on that row buys it)
var _press_at := Vector2.ZERO
var _press_moved := 0.0
var _tap_sel := ""
func _row_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_press_at = e.global_position; _press_moved = 0.0
	elif e is InputEventMouseMotion:
		_press_moved = maxf(_press_moved, e.global_position.distance_to(_press_at))

## a click buys; on touch the first tap only picks the row and a drag never buys
func _row_pressed(id: String) -> void:
	if Device.touch():
		if _press_moved > 18.0: return
		if _tap_sel != id:
			_tap_sel = id; Snd.play("ui_move", -10)
			var it := _item(id)
			info_text = "%s: tap again to buy it." % it.name if not (Game.has(id) or Tune.owned(id) or (Tune.MODS.has(id) and not Tune.slot_open(id))) else _status(id)
			return
	_press_buy(id)

func _status(id: String) -> String:
	var it: Dictionary = _item(id)
	if id == "bench":
		var k0 := HintDev.pick({ kb = "Press SPACE or ENTER", pad = "Press {jump}", touch = "Tap it again" })
		return "%s to open the bench. You have %d Chrome Nib%s." % [k0, Tune.nibs(), "" if Tune.nibs() == 1 else "s"]
	if Tune.MODS.has(id):
		var wn: String = Game.combat.weapon_name(it.weapon) if Game.combat else ""
		var k := HintDev.pick({ kb = "Press SPACE or ENTER", pad = "Press {jump}", touch = "Tap it again" })
		if Tune.owned(id): return "%s is fitted and %s. %s to switch it %s." % [it.name, "ON" if Tune.on(id) else "OFF", k, "off" if Tune.on(id) else "on"]
		if not Tune.slot_open(id) and T495.on: return "Slot %d opens when the %s reaches V%d. Keep using it!" % [int(it.lv) - 1, wn, int(it.lv)]
		if not Tune.slot_open(id): return "Slot %d of the %s opens at V%d. Use the %s to level it up." % [int(it.lv) - 1, wn, int(it.lv), wn]
		if Tune.nibs() >= int(it.price): return "%s costs %d Chrome Nibs. %s and it's fitted." % [it.name, it.price, k]
		return "You need %s for %s. %s" % [T495.more(int(it.price) - Tune.nibs(), "Chrome Nib"), it.name, T495.nib_tip()]
	if not ux:
		if Game.has(id): return "%s is already yours. Gizmart remembers every customer." % it.name
		if Game.nuts() >= int(it.price): return "%s costs %d sprockets. %s" % [it.name, it.price, "Tap it twice and it's yours." if Device.touch() else "Press buy and it's yours."]
		return "You need %s for the %s." % [T495.more(int(it.price) - Game.nuts(), "sprocket"), it.name]
	var gift := Fund.ITEMS.has(id)
	if Game.has(id):
		if gift: return "You already chipped in for the %s. The city remembers. So does Gizmart." % it.name
		return "%s is already yours. Gizmart remembers every customer." % it.name
	var key := HintDev.pick({ kb = "Press SPACE or ENTER", pad = "Press {jump}", touch = "Tap it again" })
	var fact := E495.status(self, id, key)
	if fact != "": return fact
	if Game.nuts() >= int(it.price):
		if gift: return "%s: %d sprockets to the Fix-It Fund. No power, just something nice for the city. %s to give." % [it.name, it.price, key]
		return "%s costs %d sprockets. %s and it's yours." % [it.name, it.price, key]
	return "You need %s for the %s. Smash crates, beat bots and poke around for finds." % [T495.more(int(it.price) - Game.nuts(), "sprocket"), it.name]

func _refresh() -> void:
	wallet_pop = 1.0
	for r in rows: r.button.queue_redraw()

## Called by _buy: coins burst from the price tag / the row shakes.
func _fx_buy(id: String) -> void:
	var b: Button = _row_button(id)
	if b == null: return
	var o := b.position + scroll.position + Vector2(b.size.x - 90, b.size.y * 0.5 - scroll.scroll_vertical)
	for i in 56:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		var sp := randf_range(220.0, 620.0)
		confetti.append({ p = o, v = Vector2(cos(a), sin(a)) * sp, rot = randf() * TAU, spin = randf_range(-12, 12),
			col = [GOLD, GREEN, Color(1, 0.55, 0.75), Color(0.5, 0.9, 1)][i % 4], life = randf_range(0.8, 1.4), coin = i % 3 == 0 })
	face_mood = "excited"; face_mood_t = 2.0

func _fx_deny(id: String) -> void:
	shake[id] = 0.4
	face_mood = "sad"; face_mood_t = 1.6

func _row_button(id: String) -> Button:
	for r in rows: if r.id == id: return r.button
	return null

func _tick_ui(dt: float) -> void:
	if not panel.visible: return
	open_t += dt
	face_mood_t -= dt
	if face_mood_t <= 0.0: face_mood = "idle"
	wallet_pop = maxf(0.0, wallet_pop - dt * 4.0)
	wallet_shown = move_toward(wallet_shown, Game.nuts(), maxf(1.0, absf(Game.nuts() - wallet_shown) * 8.0) * dt)
	for k in shake.keys():
		shake[k] -= dt
		if shake[k] <= 0.0: shake.erase(k)
	for c in confetti:
		c.v.y += 900.0 * dt; c.v *= 1.0 - 1.2 * dt
		c.p += c.v * dt; c.rot += c.spin * dt; c.life -= dt
	confetti = confetti.filter(func(c): return c.life > 0.0)
	panel.queue_redraw(); marquee.queue_redraw(); fx.queue_redraw()
	preload("res://scripts/level/o1072/o1072.gd").rows(self)     # o1072: the picked row every frame, the others in turn
	if fund_header and is_instance_valid(fund_header) and open_t < 1.0: fund_header.queue_redraw()
	if bench_header and is_instance_valid(bench_header) and open_t < 1.0: bench_header.queue_redraw()

func _draw_panel() -> void:
	var ci := panel
	var t := _now()
	var r := Rect2(Vector2.ZERO, panel.size)
	HD.panel(ci, r, GREEN, 24, 0.0, 1.0, Color(0.09, 0.2, 0.14, 0.96), Color(0.02, 0.07, 0.05, 0.96))
	# corner rivets
	for p in [Vector2(14, 14), Vector2(r.size.x - 14, 14), Vector2(14, r.size.y - 14), Vector2(r.size.x - 14, r.size.y - 14)]:
		ci.draw_circle(p, 4.5, HD.INK, true, -1, true); ci.draw_circle(p, 3, Color(0.5, 0.75, 0.55), true, -1, true)
	_draw_face(ci, Rect2(22, 16, 160, 110), t)
	# title with a little letter bounce
	var x := 198.0
	var title_s := "GIZMART"
	for i in title_s.length():
		var ch := title_s[i]
		var bob := sin(t * 3.0 - i * 0.6) * 3.0
		x += HD.text(ci, font, Vector2(x, 66 + bob), ch, 50, GREEN.lightened(0.1), 0, 9)
	HD.text(ci, HD.body_font(), Vector2(x + 12, 64), "vending + armaments", 16, Color(0.75, 0.95, 0.75), 0, 4)
	# LED strip frame behind the marquee
	var mr := Rect2(marquee.position - Vector2(4, 3), marquee.size + Vector2(8, 6))
	ci.draw_colored_polygon(HD.rrect(mr.grow(2), 8), HD.INK)
	ci.draw_colored_polygon(HD.rrect(mr, 7), Color(0.01, 0.04, 0.02))
	# wallet chip
	var s := 1.0 + 0.12 * sin(wallet_pop * PI)
	var wr := Rect2(r.size.x - 200, 30, 178, 66)
	ci.draw_set_transform(wr.get_center() * (1.0 - s), 0.0, Vector2(s, s))
	HD.panel(ci, wr, GOLD, 14, 0.0)
	HD.text(ci, font, Vector2(wr.end.x - 16, wr.position.y + 26), "YOUR SPROCKETS", 13, GOLD, 2, 4)
	HD.text(ci, font, Vector2(wr.end.x - 16, wr.position.y + 56), U495.num(int(round(wallet_shown))), 30, Color(1, 0.95, 0.8), 2, 6)
	HD.badge(ci, Vector2(wr.position.x + 4, wr.get_center().y), 26, GOLD)
	HD.icon(ci, "sprocket", Vector2(wr.position.x + 4, wr.get_center().y), 17, GOLD, 1.0, t * 0.6)
	ci.draw_set_transform(Vector2.ZERO)
	if not Tune.is_off():
		var nr := Rect2(r.size.x - 200, 102, 178, 30)
		HD.panel(ci, nr, NIB, 10, 0.0, 1.0, Color(0.16, 0.24, 0.3, 0.96), Color(0.06, 0.1, 0.14, 0.96))
		HD.icon(ci, "nib", Vector2(nr.position.x + 18, nr.get_center().y), 11, NIB)
		HD.text(ci, font, Vector2(nr.position.x + 34, nr.position.y + 21), "CHROME NIBS", 13, NIB, 0, 4)
		HD.text(ci, font, Vector2(nr.end.x - 12, nr.position.y + 23), str(Tune.nibs()), 22, Color(0.92, 0.97, 1.0), 2, 5)
	# info line + controls
	var iy := ROWS_Y + scroll.size.y + ROW_GAP + 8.0
	# more rows below / above the fold: a bobbing arrow at the scroll edge
	if rows.size() > MAX_ROWS:
		var bar := scroll.get_v_scroll_bar()
		var bob := sin(t * 5.0) * 3.0
		var ax := r.size.x - 30.0
		if scroll.scroll_vertical < bar.max_value - bar.page - 2:
			var ay := r.size.y - 30.0 + bob
			ci.draw_colored_polygon(PackedVector2Array([Vector2(ax - 11, ay - 6), Vector2(ax + 11, ay - 6), Vector2(ax, ay + 7)]), GREEN)
			HD.text(ci, font, Vector2(ax - 20, ay + 6), "MORE STOCK", 17, GREEN, 2, 4)
		if scroll.scroll_vertical > 2:
			var ay2 := ROWS_Y - 10.0 - bob
			if preload("res://scripts/level/f861/f861.gd").ON and not Tune.is_off(): ax = r.size.x - 222.0      # f861: beside the nib chip, not on its count
			ci.draw_colored_polygon(PackedVector2Array([Vector2(ax - 11, ay2 + 6), Vector2(ax + 11, ay2 + 6), Vector2(ax, ay2 - 7)]), GREEN)
	var info_col := Color(0.88, 1, 0.88)
	if info_text.begins_with("You need") or info_text.begins_with("Not enough"): info_col = Color(1, 0.6, 0.5)
	elif info_text.ends_with("arsenal.") or info_text.ends_with("snug.") or info_text.ends_with("gratitude."): info_col = GOLD
	ci.draw_multiline_string(HD.body_font(), Vector2(34, iy + 20), info_text, HORIZONTAL_ALIGNMENT_LEFT, preload("res://scripts/level/a11y496/a11y496.gd").tidy(HD.body_font(), info_text, r.size.x - 68, 17), 17, 2, info_col)   # a11y496
	var pad: bool = Game.player != null and Game.player.get("using_pad") == true
	var hx := 34.0
	var hy := r.size.y - 26.0
	var hints := [["L", "CHOOSE"], ["A", "BUY"], ["B", "LEAVE"]] if pad else [[P496.P497.choose_key("W/S"), "CHOOSE"], [P496.P497.buy_key(), "BUY"], [P496.P497.leave_key(preload("res://scripts/pc_settings.gd").label("interact", "E")), "LEAVE"]]   # menus206, a11y495: the keys as bound
	if Device.touch() and not pad: hints = [["TAP", "CHOOSE"], ["TAP AGAIN", "BUY"]] + ([["DRAG", "SCROLL"]] if rows.size() > MAX_ROWS else []) + [["BACK", "LEAVE"]]
	for h in hints:
		var key: String = h[0]
		var kw := maxf(34.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18.0)
		HD.keycap(ci, Vector2(hx + kw * 0.5, hy), key, pad and key != "L")
		hx += kw + 10.0
		hx += HD.text(ci, font, Vector2(hx, hy + 7), h[1], 17, Color(0.8, 0.95, 0.8), 0, 4) + 26.0

## Gizmart's screen face: blinks, glances around and pulls a face for buys and empty wallets.
func _draw_face(ci: CanvasItem, r: Rect2, t: float) -> void:
	ci.draw_colored_polygon(HD.rrect(Rect2(r.position + Vector2(2, 5), r.size), 16), Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(HD.rrect(r.grow(3), 18), HD.INK)
	ci.draw_colored_polygon(HD.rrect(r, 16), Color(0.2, 0.55, 0.3))
	var sr := r.grow(-10)
	ci.draw_colored_polygon(HD.rrect(sr, 10), Color(0.02, 0.07, 0.04))
	# scanlines
	for y in range(int(sr.position.y) + 3, int(sr.end.y) - 2, 4):
		ci.draw_line(Vector2(sr.position.x + 4, y), Vector2(sr.end.x - 4, y), Color(0.3, 1, 0.4, 0.05), 1.0)
	var g := GREEN * Color(1, 1, 1, 0.85 + 0.15 * sin(t * 9.0))
	var c := sr.get_center()
	var look := Vector2(sin(t * 0.7) * 6.0, 0)
	var blink := fmod(t, 3.3) < 0.12
	var el := c + Vector2(-22, -10) + look
	var er := c + Vector2(22, -10) + look
	match face_mood:
		"excited":
			HD.icon(ci, "star", el, 13, GOLD, 1.0, t * 3.0); HD.icon(ci, "star", er, 13, GOLD, 1.0, -t * 3.0)
			ci.draw_arc(c + Vector2(0, 6), 24, 0.15, PI - 0.15, 18, g, 6, true)
			ci.draw_line(c + Vector2(-23, 9), c + Vector2(23, 9), g, 4, true)
		"sad":
			ci.draw_line(el + Vector2(-9, -2), el + Vector2(9, 3), g, 5, true)
			ci.draw_line(er + Vector2(-9, 3), er + Vector2(9, -2), g, 5, true)
			ci.draw_arc(c + Vector2(0, 30), 16, PI + 0.4, TAU - 0.4, 14, g, 5, true)
			ci.draw_circle(er + Vector2(8, 12 + fmod(t * 30.0, 18.0)), 3, Color(0.5, 0.9, 1), true, -1, true)
		_:
			for e in [el, er]:
				if blink: ci.draw_line(e + Vector2(-8, 0), e + Vector2(8, 0), g, 4, true)
				else: ci.draw_circle(e, 8, g, true, -1, true)
			ci.draw_arc(c + Vector2(0, 8), 20, 0.3, PI - 0.3, 16, g, 5, true)

func _draw_marquee() -> void:
	var f := HD.head_font()
	var size := 18
	var w := f.get_string_size(TICKER, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var off := fmod(_now() * 70.0, w)
	for k in 2:
		var x := -off + k * w
		marquee.draw_string(f, Vector2(x, 22), TICKER, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.55, 1, 0.45, 0.95))
	# LED dot mask
	for y in range(0, int(marquee.size.y), 3):
		marquee.draw_line(Vector2(0, y), Vector2(marquee.size.x, y), Color(0.01, 0.04, 0.02, 0.45), 1.0)

func _draw_row(b: Button, id: String) -> void:
	if id == "bench": _draw_bench_row(b); return
	var it: Dictionary = _item(id)
	var t := _now()
	var idx := 0
	for i in rows.size(): if rows[i].id == id: idx = i
	var appear := clampf((open_t - 0.05 - idx * 0.07) / 0.22, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - appear, 3.0)
	var sel := b.has_focus()
	var mod := Tune.MODS.has(id)
	var owned: bool = Tune.owned(id) if mod else Game.has(id)
	var afford: bool = Tune.nibs() >= int(it.price) if mod else Game.nuts() >= int(it.price)
	var locked := mod and not Tune.slot_open(id)
	var gift := Fund.ITEMS.has(id)
	var up := _is_upgrade(id) or gift
	var wid: String = it.weapon if mod else id
	var wc: Color = it.color if up else (Game.combat.weapon_color(wid) if Game.combat and Game.combat.has_method("weapon_color") else GREEN)
	if locked: wc = Color(0.55, 0.62, 0.6)
	var sh: float = shake.get(id, 0.0)
	var ox := (1.0 - ease) * 60.0 + (10.0 if sel else 0.0) + U495.v(5.0, 0.0) + sin(t * 60.0) * 10.0 * sh
	var a := ease
	var r := Rect2(ox, 4, b.size.x - U495.v(18, 24), b.size.y - 8)
	var acc := wc if sel else Color(0.35, 0.6, 0.4)
	if sel: acc = acc.lerp(Color.WHITE, 0.25 + 0.15 * sin(t * 5.0))
	HD.panel(b, r, acc, 16, 0.0, a, Color(0.16, 0.3, 0.22, 0.96) if sel else Color(0.1, 0.2, 0.15, 0.93), Color(0.03, 0.1, 0.06, 0.96))
	if sel:
		# a light sweep across the selected row
		var sx := fmod(t * 520.0, r.size.x + 400.0) - 200.0
		var band := PackedVector2Array([Vector2(r.position.x + sx, r.position.y + 3), Vector2(r.position.x + sx + 60, r.position.y + 3),
			Vector2(r.position.x + sx + 20, r.end.y - 3), Vector2(r.position.x + sx - 40, r.end.y - 3)])
		var keep := PackedVector2Array()
		for p in band: keep.append(Vector2(clampf(p.x, r.position.x + 14, r.end.x - 14), p.y))
		b.draw_colored_polygon(keep, Color(1, 1, 1, 0.07 * a))
	# emblem
	var ec := Vector2(r.position.x + 52, r.get_center().y)
	var es := 1.0 + (0.06 * sin(t * 4.0) if sel else 0.0)
	HD.badge(b, ec, 38 * es, wc, a)
	if up: Upg.draw_icon(b, it.icon, ec, 22 * es, wc, a)
	else: HD.icon(b, HD.weapon_icon(wid), ec, 22 * es, wc, a)
	if mod: HD.text(b, font, ec + Vector2(0, 33), "V%d" % int(it.lv), 15, wc.lightened(0.3), 1, 4, a)
	# name + kind + blurb
	var bf := HD.body_font()
	var nx := r.position.x + 106
	var nw := HD.text(b, font, Vector2(nx, r.position.y + 38), it.name, 28, wc.lightened(0.2) if sel else Color(0.92, 1, 0.92), 0, 6, a)
	var tag: String = String(it.kind).to_upper()
	var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
	var tr := Rect2(nx + nw + 12, r.position.y + 20, tw, 22)
	b.draw_colored_polygon(HD.rrect(tr, 8), Color(wc.darkened(0.55), 0.9 * a))
	HD.text(b, font, Vector2(tr.get_center().x, tr.position.y + 16), tag, 13, wc.lightened(0.3), 1, 0, a)
	b.draw_multiline_string(bf, Vector2(nx, r.position.y + 62), _desc(T27.shop_desc(id, String(it.desc))), HORIZONTAL_ALIGNMENT_LEFT, preload("res://scripts/level/a11y496/a11y496.gd").tidy(bf, _desc(T27.shop_desc(id, String(it.desc))), 470, 16), 16, 2, Color(0.78, 0.92, 0.82, a))
	# price tag / owned stamp
	var pc := Vector2(r.end.x - 92, r.get_center().y)
	if mod and owned:
		var on := Tune.on(id)
		b.draw_set_transform(pc, -0.12, Vector2.ONE)
		var st := Rect2(-70, -22, 140, 44)
		var sc := Color(0.55, 1, 0.5) if on else Color(0.6, 0.65, 0.62)
		b.draw_polyline(PackedVector2Array([st.position, Vector2(st.end.x, st.position.y), st.end, Vector2(st.position.x, st.end.y), st.position]), Color(sc, 0.9 * a), 3.5, true)
		HD.text(b, font, Vector2(0, 11), "FITTED" if on else "OFF", 28, sc, 1, 6, a)
		b.draw_set_transform(Vector2.ZERO)
	elif locked:
		var lr := Rect2(pc.x - 74, pc.y - 26, 148, 52)
		HD.panel(b, lr, Color(0.5, 0.56, 0.54), 14, 0.0, a, Color(0.2, 0.24, 0.23, 0.96), Color(0.1, 0.12, 0.12, 0.96))
		HD.icon(b, "lock", Vector2(lr.position.x + 24, lr.get_center().y), 13, Color(0.75, 0.8, 0.78), a)
		HD.text(b, font, Vector2(lr.end.x - 14, lr.get_center().y + 10), "REACH V%d" % int(it.lv), 21, Color(0.82, 0.88, 0.85), 2, 5, a)
	elif mod:
		var bob2 := sin(t * 3.0 + idx) * 2.0 if sel else 0.0
		var col2 := NIB if afford else Color(1, 0.42, 0.35)
		if sh > 0.0: col2 = col2.lerp(Color(1, 0.2, 0.15), 0.6)
		var pr2 := Rect2(pc.x - 74, pc.y - 26 + bob2 - (U495.v(8, 0) if sel and not afford else 0.0), 148, 52)
		HD.panel(b, pr2, col2, 14, 0.0, a, Color(0.22, 0.3, 0.38, 0.96) if afford else Color(0.38, 0.1, 0.08, 0.96), Color(0.08, 0.12, 0.17, 0.96) if afford else Color(0.18, 0.04, 0.03, 0.96))
		HD.icon(b, "nib", Vector2(pr2.position.x + 26, pr2.get_center().y), 15, NIB, a, 0.0)
		HD.text(b, font, Vector2(pr2.end.x - 14, pr2.get_center().y + 11), U495.num(int(it.price)), 30, col2.lightened(0.3), 2, 6, a)
		if sel and not afford:
			HD.text(b, HD.body_font(), Vector2(pr2.get_center().x, pr2.end.y + U495.v(18, 14)), "NEED %s MORE" % U495.num(int(it.price) - Tune.nibs()), 12, Color(1, 0.6, 0.5), 1, 4, a)
	elif owned:
		b.draw_set_transform(pc, -0.12, Vector2.ONE)
		var stamp := Rect2(-70, -22, 140, 44)
		b.draw_polyline(PackedVector2Array([stamp.position, Vector2(stamp.end.x, stamp.position.y), stamp.end, Vector2(stamp.position.x, stamp.end.y), stamp.position]), Color(0.55, 1, 0.5, 0.9 * a), 3.5, true)
		HD.text(b, font, Vector2(0, 11), "DONATED" if gift else "FITTED" if up else "OWNED", 28, Color(0.6, 1, 0.55), 1, 6, a)
		b.draw_set_transform(Vector2.ZERO)
	else:
		var bob := sin(t * 3.0 + idx) * 2.0 if sel else 0.0
		var col := GOLD if afford else Color(1, 0.42, 0.35)
		if sh > 0.0: col = col.lerp(Color(1, 0.2, 0.15), 0.6)
		var pr := Rect2(pc.x - 74, pc.y - 26 + bob - (U495.v(8, 0) if sel and not afford else 0.0), 148, 52)
		HD.panel(b, pr, col, 14, 0.0, a, Color(0.45, 0.32, 0.08, 0.96) if afford else Color(0.38, 0.1, 0.08, 0.96), Color(0.2, 0.13, 0.03, 0.96) if afford else Color(0.18, 0.04, 0.03, 0.96))
		if not afford: E495.bar(self, b, id, pr, sel, a)
		HD.icon(b, "sprocket", Vector2(pr.position.x + 26, pr.get_center().y), 14, GOLD, a, t * (1.5 if sel else 0.3))
		HD.text(b, font, Vector2(pr.end.x - 14, pr.get_center().y + 11), U495.num(int(it.price)), 30, col.lightened(0.3), 2, 6, a)
		if sel and not afford:
			HD.text(b, HD.body_font(), Vector2(pr.get_center().x, pr.end.y + U495.v(18, 14)), "NEED %s MORE" % U495.num(int(it.price) - Game.nuts()), 12, Color(1, 0.6, 0.5), 1, 4, a)

## the Fix-It Fund's header over its rows (UX pass): what these are, so nobody expects a weapon
func _draw_fund_header() -> void:
	var c := fund_header
	var col := Color(1.0, 0.62, 0.8)
	var a := clampf((open_t - 0.15) / 0.25, 0.0, 1.0)
	var y := c.size.y * 0.5 + 8.0
	var w := HD.text(c, font, Vector2(14, y), "FIX-IT FUND", 22, col, 0, 6, a)
	var w2 := HD.text(c, HD.body_font(), Vector2(30 + w, y - 1), "gifts to the city: no power, all heart", 16, Color(0.95, 0.85, 0.92), 0, 4, a)
	c.draw_line(Vector2(46 + w + w2, y - 7), Vector2(c.size.x - 24, y - 7), Color(col, 0.45 * a), 2.0)

## the Tune-Up Bench header over the mod rows
func _draw_bench_header() -> void:
	var c := bench_header
	var a := clampf((open_t - 0.15) / 0.25, 0.0, 1.0)
	var y := c.size.y * 0.5 + 8.0
	var w := HD.text(c, font, Vector2(14, y), "TUNE-UP BENCH", 22, NIB, 0, 6, a)
	var w2 := HD.text(c, HD.body_font(), Vector2(30 + w, y - 1), "weapon mods: level a gun up to open a slot, pay in Chrome Nibs", 16, Color(0.85, 0.92, 1.0), 0, 4, a)
	c.draw_line(Vector2(46 + w + w2, y - 7), Vector2(c.size.x - 24, y - 7), Color(NIB, 0.45 * a), 2.0)

func _draw_fx() -> void:
	for c in confetti:
		var al := clampf(c.life / 0.4, 0.0, 1.0)
		if c.coin:
			HD.icon(fx, "sprocket", c.p, 12, GOLD, al, c.rot)
		else:
			fx.draw_set_transform(c.p, c.rot, Vector2.ONE)
			fx.draw_rect(Rect2(-7, -4, 14, 8), Color(c.col, al))
			fx.draw_set_transform(Vector2.ZERO)

## the stall's name on a rounded, brass-framed board on a pole over the kiosk, lit green both sides (it used to
## be loose lettering turning to face the camera). `--old-gizmart-tag` keeps that.
func _kiosk_sign(k: Node3D) -> void:
	if OS.get_cmdline_user_args().has("--old-gizmart-tag") or OS.get_cmdline_user_args().has("--no-sign-dress"):
		var tag := Label3D.new(); tag.text = "GIZMART"; tag.font_size = 96; tag.pixel_size = 0.006
		tag.modulate = Color(0.6, 1, 0.5); tag.outline_size = 12; tag.position = Vector3(0, 3.5, 0.2)
		tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		k.add_child(tag)
		return
	var Signs = load("res://scripts/level/areas/zz_signs.gd")
	var Dress = load("res://scripts/level/sign_dress.gd")
	var sg := Node3D.new(); sg.name = "GizmartSign"; sg.position = Vector3(0, 3.45, 0.0)
	k.add_child(sg)
	var f: Font = Signs.font("righteous")
	var px := 0.005
	var tw := f.get_string_size("GIZMART", HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * px
	var W := tw + 0.35; var H := 0.62
	var P: Array = []
	var board_m: Material = Dress.mat("disc_1a2a2e")
	P.append([Dress._boxm(Vector3(W, H, 0.12)), Transform3D(), board_m])
	Dress._frame(P, Vector2.ZERO, W, H, 0.06, 0.04, "brass", 0.05)
	var back: Array = []
	Dress._frame(back, Vector2.ZERO, W, H, 0.06, 0.04, "brass", 0.05)
	for p in back: P.append([p[0], Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * p[1], p[2]])
	for s in [-1, 1]:
		P.append([Dress._cylm(H / 2.0, 0.12, 20), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * W / 2.0, 0, 0)), board_m])
		P.append([Dress._cylm(H / 2.0 + 0.04, 0.1, 20), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * W / 2.0, 0, 0)), "brass"])
	# the pole down into the kiosk's roof, and a collar where the board sits on it
	P.append([Dress._cylm(0.045, 1.1, 10), Transform3D(Basis(), Vector3(0, -H / 2.0 - 0.55, 0)), "dark"])
	P.append([Dress._boxm(Vector3(0.3, 0.06, 0.16)), Transform3D(Basis(), Vector3(0, -H / 2.0 - 0.03, 0)), "brass"])
	Dress._merge(sg, P)
	for yaw in [0.0, PI]:
		var t := Label3D.new(); t.text = "GIZMART"; t.font = f; t.font_size = 96; t.pixel_size = px
		t.modulate = Color(0.75, 1.0, 0.62); t.outline_size = 10; t.outline_modulate = Color(0.2, 0.5, 0.18, 0.9)
		t.shaded = false; t.double_sided = false
		t.rotation.y = yaw; t.position = Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.075)
		t.set_meta("sign_skip", true)
		sg.add_child(t)


# ---------------------------------------------------------------- Tune-Up Bench screen
func _open_bench() -> void:
	panel.visible = false
	bench.open(Game.combat.current if Game.combat else "")
	_mood(open_i, "excited", 1.5)

func _bench_closed() -> void:
	if open_i < 0: return
	panel.visible = true
	_refresh()
	for r in rows: if r.id == "bench": r.button.grab_focus()
	info_text = P498.keep(_status("bench"), _status.bind("bench"))

## The shop's row for the bench: a nib medallion, what it is, how many nibs you hold, and an OPEN tag.
func _draw_bench_row(b: Button) -> void:
	var it: Dictionary = _item("bench")
	var t := _now()
	var idx := rows.size() - 1
	var appear := clampf((open_t - 0.05 - idx * 0.07) / 0.22, 0.0, 1.0)
	var a := 1.0 - pow(1.0 - appear, 3.0)
	var sel := b.has_focus()
	var r := Rect2((1.0 - a) * 60.0 + (10.0 if sel else 0.0) + U495.v(5.0, 0.0), 4, b.size.x - U495.v(18, 24), b.size.y - 8)
	var acc := NIB if sel else Color(0.4, 0.5, 0.65)
	if sel: acc = acc.lerp(Color.WHITE, 0.2 + 0.15 * sin(t * 5.0))
	HD.panel(b, r, acc, 16, 0.0, a, Color(0.16, 0.22, 0.36, 0.96) if sel else Color(0.1, 0.14, 0.25, 0.93), Color(0.04, 0.06, 0.13, 0.96))
	var ec := Vector2(r.position.x + 52, r.get_center().y)
	HD.badge(b, ec, 38, NIB, a)
	HD.icon(b, "nib", ec, 22 * (1.0 + (0.06 * sin(t * 4.0) if sel else 0.0)), NIB, a)
	var nx := r.position.x + 106
	var nw := HD.text(b, font, Vector2(nx, r.position.y + 38), it.name, 28, NIB if sel else Color(0.92, 0.96, 1.0), 0, 6, a)
	var tag := "WEAPON UPGRADES"
	var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
	var tr := Rect2(nx + nw + 12, r.position.y + 20, tw, 22)
	b.draw_colored_polygon(HD.rrect(tr, 8), Color(0.15, 0.22, 0.35, 0.9 * a))
	HD.text(b, font, Vector2(tr.get_center().x, tr.position.y + 16), tag, 13, NIB, 1, 0, a)
	b.draw_multiline_string(HD.body_font(), Vector2(nx, r.position.y + 62), it.desc, HORIZONTAL_ALIGNMENT_LEFT, preload("res://scripts/level/a11y496/a11y496.gd").tidy(HD.body_font(), it.desc, 470, 16), 16, 2, Color(0.8, 0.88, 1.0, a))
	var pc := Vector2(r.end.x - 92, r.get_center().y)
	var pr := Rect2(pc.x - 74, pc.y - 26 + (sin(t * 3.0) * 2.0 if sel else 0.0), 148, 52)
	HD.panel(b, pr, NIB, 14, 0.0, a, Color(0.22, 0.3, 0.45, 0.96), Color(0.08, 0.12, 0.2, 0.96))
	HD.text(b, font, Vector2(pr.get_center().x, pr.get_center().y + 10), "OPEN", 28, Color(0.92, 0.97, 1.0), 1, 6, a)
