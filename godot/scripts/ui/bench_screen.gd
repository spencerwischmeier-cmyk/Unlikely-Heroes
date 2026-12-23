extends Control
## The Tune-Up Bench screen (2026-12-09, Spencer: weapon upgrades as a tree; pick a path and level it toward one
## of three V5 Evolution finishers). Opened from Gizmart's "TUNE-UP BENCH" row. Drawn in code in the HUD's style
## on a 1600x900 design space scaled to the window: weapon tabs and the nib wallet across the top, the weapon card
## on the left, the tree in the middle (first upgrade at the bottom, three paths growing up to their finishers),
## the picked part's card on the right, legend and controls along the bottom.
## Keys: move to pick a part (up past the finishers reaches the weapon tabs), fire / jump buys (or switches a
## fitted part off and on), melee twice re-tools (switch path: that path's nibs back minus 2), dash / pause /
## interact goes back to the shop. Mouse: click a part to pick it, click again or the BUY button to buy.
## Rules and data: systems/tuneup.gd (Tune.TREE, why_not, buy, retool).

signal closed

const Tune := preload("res://scripts/systems/tuneup.gd")
const U495 := preload("res://scripts/level/ui495/ui495.gd")   # ui495: PC spacing / alignment fixes (--no-ui495)
const HD := preload("res://scripts/ui/hud_draw.gd")
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const F861 := preload("res://scripts/level/f861/f861.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const DW := 1600.0
const DH := 900.0
const GOLD := Color(1.0, 0.82, 0.3)
const CY := Color(0.45, 0.95, 1.0)
const NIB := Color(0.78, 0.9, 1.0)
const INK := Color(0.02, 0.035, 0.08, 0.96)
const DIMC := Color(0.17, 0.2, 0.34)
const COLS := [530.0, 800.0, 1070.0]
const NW := 236.0
const ROW_Y := [700.0, 522.0, 386.0, 214.0]     # top of each row: first upgrade, V3, V4, V5
const ROW_H := [92.0, 92.0, 92.0, 128.0]
const XP_PER_KILL := 10       # weapon XP is shown as points: 10 a bot, 100 a boss (combat.gd counts 1 and 10)
const WEAPONS := ["arc_lancer", "scatter_bloom", "thump_lobber", "seeker_hive"]

const P495 := preload("res://scripts/level/pad495/pad495.gd")   # pad495: the d-pad moves here too
var font: Font
var body: Font
var weapon := "arc_lancer"
var row := 0                  # 0 first upgrade, 1-3 path rows, 4 = the weapon tabs
var col := 1                  # path column 0-2 (row 0 is always the middle)
var t := 0.0
var info := ""
var info_bad := false
var retool_armed := 0.0       # melee pressed once: a second press within 2 s re-tools
var pops := {}                # mod id -> seconds of the buy pop left
var deny := 0.0
var sparks: Array = []        # { p, v, life, col }
var _sc := 1.0
var _off := Vector2.ZERO
var _hits: Array = []         # [Rect2 (design space), kind, value] for the mouse

func _ready() -> void:
	font = HD.head_font(); body = HD.body_font()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func open(w := "") -> void:
	var owned := _owned_weapons()
	weapon = w if w in owned else (owned[0] if not owned.is_empty() else "arc_lancer")
	row = 0; col = 1; t = 0.0; info = ""; retool_armed = 0.0
	_pick_default()
	visible = true
	Snd.play("ui_select", -4)

func _owned_weapons() -> Array:
	return WEAPONS.filter(func(w): return Game.has(w))

## Start on the part to buy next, if there is one.
func _pick_default() -> void:
	var tr: Dictionary = Tune.TREE[weapon]
	if not Tune.owned(tr.root): row = 0; col = 1; return
	var p := Tune.path_of(weapon)
	if p == 0: row = 1; col = 1; return
	col = p - 1; row = 3
	for k in 3:
		if not Tune.owned(tr.paths[p - 1].ids[k]): row = k + 1; return

func _close() -> void:
	visible = false
	Snd.play("ui_back", -4)
	closed.emit()

func sel_id() -> String:
	if row == 0: return Tune.TREE[weapon].root
	if row >= 4: return ""
	return Tune.TREE[weapon].paths[col].ids[row - 1]

# ---------------------------------------------------------------- input
func _process(dt: float) -> void:
	if not visible: return
	t += dt
	retool_armed = maxf(0.0, retool_armed - dt)
	deny = maxf(0.0, deny - dt)
	for k in pops.keys():
		pops[k] = float(pops[k]) - dt
		if pops[k] <= 0.0: pops.erase(k)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.life -= dt; s.p += s.v * dt; s.v.y += 600.0 * dt
		if s.life <= 0.0: sparks.remove_at(i)
	if t > 0.1: _keys()
	queue_redraw()

func _keys() -> void:
	if P496.back(Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("interact")):
		_close(); return
	var moved := false
	if P496.nav("move_forward", "ui_up", P495.nav("move_forward", "ui_up")):
		if row == 0: row = 1; col = 1 if Tune.path_of(weapon) == 0 else Tune.path_of(weapon) - 1
		elif row < 4: row += 1
		moved = true
	elif P496.nav("move_back", "ui_down", P495.nav("move_back", "ui_down")):
		if row == 4: row = 3
		elif row == 1: row = 0
		elif row > 0: row -= 1
		moved = true
	elif P496.nav("move_left", "ui_left", P495.nav("move_left", "ui_left")) or P496.nav("move_right", "ui_right", P495.nav("move_right", "ui_right")):
		var step := -1 if P496.nav("move_left", "ui_left", P495.nav("move_left", "ui_left")) else 1
		if row == 4: _switch_weapon(step)
		elif row > 0: col = clampi(col + step, 0, 2)
		moved = true
	if moved: Snd.play("ui_move", -8); info = ""; retool_armed = 0.0
	if P496.buy(Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("jump")):
		if row == 4: row = 3
		else: _press(sel_id())
	if P496.tool(Input.is_action_just_pressed("melee")): _retool_press()

func _switch_weapon(step: int) -> void:
	var owned := _owned_weapons()
	if owned.is_empty(): return
	var i := owned.find(weapon)
	weapon = owned[wrapi(i + step, 0, owned.size())]
	info = ""

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	var p: Vector2 = (e.position - _off) / _sc
	for h in _hits:
		if not (h[0] as Rect2).has_point(p): continue
		match h[1]:
			"tab":
				weapon = h[2]; row = 4; info = ""; Snd.play("ui_move", -8)
			"node":
				var rc: Vector2i = h[2]
				if row == rc.x and (rc.x == 0 or col == rc.y): _press(sel_id())
				else: row = rc.x; col = rc.y if rc.x > 0 else 1; info = ""; Snd.play("ui_move", -8)
			"buy": _press(sel_id())
			"retool": _retool_press()
			"back": _close()
		accept_event()
		return

func _press(id: String) -> void:
	if id == "": return
	var it: Dictionary = Tune.MODS[id]
	var why := Tune.why_not(id)
	match why:
		"owned":
			var on := Tune.toggle(id)
			Snd.play("ui_select" if on else "ui_back", -4)
			info = "%s switched %s. Switch it back any time, free." % [it.name, "ON" if on else "OFF"]; info_bad = false
		"closed":
			_deny("This path is closed. Re-tool to switch paths: you get your nibs back, minus %d." % Tune.RETOOL_FEE)
		"level":
			_deny("Opens when the %s reaches V%d. Keep using it!" % [_wname(), int(it.lv)])
		"prev":
			_deny("Fit %s first." % Tune.MODS[Tune.prev_of(id)].name)
		_:
			if Tune.buy(id):
				Snd.play("shop_buy", -2)
				Snd.bark("gizmart", "upgrade" if randf() < 0.7 else "buy")
				pops[id] = 0.6
				var c := _node_rect(row, col).get_center()
				for k in 26:
					var a := randf() * TAU
					sparks.append({ p = c, v = Vector2(cos(a), sin(a)) * randf_range(150, 480) + Vector2(0, -200), life = randf_range(0.4, 0.8),
						col = GOLD if bool(it.get("fin", false)) else CY })
				info = ("%s fitted. The %s's Evolution will play differently now." if bool(it.get("fin", false)) and row == 3 else "%s fitted to the %s.") % [it.name, _wname()]
				info_bad = false
				if int(it.path) > 0 and Tune.TREE[weapon].paths[int(it.path) - 1].ids[0] == id:
					info = "%s fitted: you're on the %s path." % [it.name, Tune.TREE[weapon].paths[int(it.path) - 1].name]
			else:
				_deny("You need %s. %s" % [preload("res://scripts/level/text495/text495.gd").more(int(it.price) - Tune.nibs(), "Chrome Nib"), preload("res://scripts/level/text495/text495.gd").nib_tip()])

func _deny(s: String) -> void:
	Snd.play("shop_deny", -4)
	info = s; info_bad = true; deny = 0.35

func _retool_press() -> void:
	var p := Tune.path_of(weapon)
	if p == 0:
		_deny("No path to switch yet. Fitting a V3 part picks one."); return
	var back := _refund()
	if retool_armed <= 0.0:
		retool_armed = 2.0
		Snd.play("ui_move", -6)
		info = "Press %s again to re-tool the %s: %d nibs back, then pick a new path." % [_key("melee"), _wname(), back]; info_bad = false
		return
	retool_armed = 0.0
	var got := Tune.retool(weapon)
	Snd.play("ui_back", -2)
	row = 1; col = p - 1
	info = "Re-tooled. %d nibs back. Pick any path." % got; info_bad = false

func _refund() -> int:
	var n := 0
	var p := Tune.path_of(weapon)
	if p == 0: return 0
	for id in Tune.TREE[weapon].paths[p - 1].ids:
		if Tune.owned(id): n += int(Tune.MODS[id].price)
	return maxi(0, n - Tune.RETOOL_FEE)

func _key(action: String) -> String:
	var dev := HintDev.device()
	if dev == "pad": return HintDev.pick({ pad = "{%s}" % P496.key(action) }, dev)
	if dev == "kb" and P496.P497.bench_key(action) != "": return P496.P497.bench_key(action)   # pad497: the key as bound
	return { "melee": "F" if dev == "kb" else "MELEE", "fire": "CLICK" if dev == "kb" else "FIRE" }.get(action, action.to_upper())

func _wname() -> String:
	return String(Game.combat.WEAPONS[weapon].name) if Game.combat else weapon.to_upper()

# ---------------------------------------------------------------- layout
func _node_rect(r: int, c: int) -> Rect2:
	var x: float = 800.0 if r == 0 else COLS[c]
	return Rect2(x - NW * 0.5, ROW_Y[r], NW, ROW_H[r])

func _state(id: String) -> String:
	var w := Tune.why_not(id)
	if w == "owned": return "own"
	if w == "closed": return "closed"
	if w == "": return "buy"
	return "lock"

# ---------------------------------------------------------------- draw
func _draw() -> void:
	if not visible: return
	_sc = minf(size.x / DW, size.y / DH)
	_off = (size - Vector2(DW, DH) * _sc) * 0.5
	_hits.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.045, 0.11, 1.0))
	draw_set_transform(_off, 0.0, Vector2(_sc, _sc))
	_bg()
	_header()
	_left()
	_tree()
	_right()
	_footer()
	for s in sparks:
		draw_circle(s.p, 3.0 + 3.0 * s.life, Color(s.col, clampf(s.life * 2.0, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)

func _bg() -> void:
	for k in 8:
		var f := 1.0 - k / 8.0
		draw_circle(Vector2(800, 470), 560.0 * f + 60.0, Color(0.13, 0.22, 0.45, 0.07))
	var gc := Color(0.45, 0.95, 1.0, 0.04)
	for x in range(0, int(DW), 40): draw_line(Vector2(x, 108), Vector2(x, 840), gc, 1.0)
	for y in range(108, 840, 40): draw_line(Vector2(0, y), Vector2(DW, y), gc, 1.0)

func _header() -> void:
	draw_rect(Rect2(0, 0, DW, 108), Color(0.08, 0.1, 0.19))
	draw_rect(Rect2(0, 104, DW, 5), INK)
	var w := HD.text(self, font, Vector2(64, 70), "TUNE-UP ", 50, Color.WHITE, 0, 9)
	HD.text(self, font, Vector2(64 + w, 70), "BENCH", 50, GOLD, 0, 9)
	var x := 470.0
	for wid in WEAPONS:
		var has: bool = Game.has(wid)
		var on: bool = wid == weapon
		var wc: Color = Game.combat.WEAPONS[wid].color if Game.combat else Color.WHITE
		var label: String = String(Game.combat.WEAPONS[wid].name) if Game.combat else wid
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 56
		var r := Rect2(x, 30, tw, 44)
		var focus := on and row == 4
		HD.panel(self, r, wc if on else Color(0.3, 0.35, 0.5), 12, 0.0, 1.0 if has else 0.45,
			wc.darkened(0.55) if on else Color(0.1, 0.13, 0.24, 0.95), wc.darkened(0.78) if on else Color(0.05, 0.07, 0.14, 0.95))
		if focus: draw_rect(r.grow(10), Color(GOLD, 0.6 + 0.3 * sin(t * 6.0)), false, 3.0)
		draw_circle(Vector2(r.position.x + 22, r.get_center().y), 8.0, INK)
		draw_circle(Vector2(r.position.x + 22, r.get_center().y), 6.0, wc if has else Color(0.4, 0.4, 0.45))
		HD.text(self, font, Vector2(r.position.x + 38, r.get_center().y + 7), label, 19, Color.WHITE if on else Color(0.78, 0.83, 0.95), 0, 5, 1.0 if has else 0.5)
		if has: _hits.append([r, "tab", wid])
		x += tw + 18
	var nr := Rect2(1330, 28, 206, 50)
	HD.panel(self, nr, NIB, 24, 0.0, 1.0, Color(0.2, 0.28, 0.45, 0.96), Color(0.08, 0.11, 0.2, 0.96))
	var nx := U495.v(nr.get_center().x - (44.0 + font.get_string_size("%d NIBS" % Tune.nibs(), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x) * 0.5, nr.position.x + 22)   # ui495: centred in its pill
	HD.icon(self, "nib", Vector2(nx + 18, nr.get_center().y), 15, NIB)
	HD.text(self, font, Vector2(nx + 44, nr.get_center().y + 9), "%d NIBS" % Tune.nibs(), 25, Color(0.92, 0.97, 1.0), 0, 6)

func _left() -> void:
	var r := Rect2(56, 140, 316, 676)
	HD.panel(self, r, Color(0.35, 0.45, 0.7), 22)
	var wc: Color = Game.combat.WEAPONS[weapon].color if Game.combat else CY
	var lv: int = Game.combat.level(weapon) if Game.combat else 1
	# weapon medallion
	var art := Rect2(r.position.x + 18, r.position.y + 18, r.size.x - 36, 170)
	draw_rect(art, Color(0.03, 0.05, 0.12))
	for k in 6:
		draw_circle(art.get_center(), 80.0 - k * 10.0, Color(wc, 0.05 + k * 0.012))
	for k in 10:
		var a := t * 0.4 + k * TAU / 10.0
		draw_line(art.get_center() + Vector2(cos(a), sin(a)) * 50.0, art.get_center() + Vector2(cos(a), sin(a)) * 82.0, Color(wc, 0.25), 4.0)
	HD.badge(self, art.get_center(), 52, wc)
	HD.icon(self, HD.weapon_icon(weapon), art.get_center(), 32, wc)
	draw_rect(art, INK, false, 3.0)
	var y := art.end.y + 44
	HD.text(self, font, Vector2(r.position.x + 18, y), _wname(), 32, wc, 0, 8)
	# level pips
	y += 22
	var pw := (r.size.x - 36 - 60) / 5.0
	for i in 5:
		var pr := Rect2(r.position.x + 18 + i * pw, y, pw - 8, 18)
		draw_rect(pr.grow(3), INK)
		draw_rect(pr, wc.lightened(0.2) if i < lv else Color(0.05, 0.07, 0.15))
		if i < lv: draw_rect(Rect2(pr.position, Vector2(pr.size.x, 5)), Color(1, 1, 1, 0.45))
	HD.text(self, font, Vector2(r.end.x - 20, y + 19), "V%d" % lv, 26, Color.WHITE, 2, 6)
	y += 50
	if lv < 5 and Game.combat:
		var steps: Array = Game.combat.XP_STEPS
		var xp: int = int(Game.combat.wdata[weapon].xp)
		var lo: int = 0 if lv <= 1 else int(steps[lv - 2])
		var hi: int = int(steps[lv - 1])
		HD.text(self, body, Vector2(r.position.x + 18, y), "Next level", 15, Color(0.72, 0.77, 0.9), 0, 3)
		HD.text(self, body, Vector2(r.end.x - 18, y), "%d / %d XP" % [(xp - lo) * XP_PER_KILL, (hi - lo) * XP_PER_KILL], 15, Color(0.72, 0.77, 0.9), 2, 3)
		var br := Rect2(r.position.x + 18, y + 10, r.size.x - 36, 14)
		draw_rect(br.grow(3), INK); draw_rect(br, Color(0.04, 0.06, 0.14))
		draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(float(xp - lo) / maxf(1, hi - lo), 0, 1), br.size.y)), wc)
		draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(float(xp - lo) / maxf(1, hi - lo), 0, 1), 4)), Color(1, 1, 1, 0.45))
	else:
		HD.text(self, font, Vector2(r.position.x + 18, y + 6), "EVOLVED!", 22, GOLD, 0, 6)
	y += 52
	var evo: String = String(Game.combat.WEAPONS[weapon].v5) if Game.combat else ""
	var eb := Rect2(r.position.x + 18, y, r.size.x - 36, 112)
	HD.panel(self, eb, GOLD, 14, 0.0, 1.0, Color(0.3, 0.23, 0.06, 0.96), Color(0.14, 0.1, 0.02, 0.96))
	HD.text(self, body, Vector2(eb.position.x + 14, eb.position.y + 28), "At V5 it evolves into", 15, Color(1, 0.95, 0.82), 0, 3)
	HD.text(self, font, Vector2(eb.position.x + 14, eb.position.y + 60), evo, 26, GOLD, 0, 7)
	HD.text(self, body, Vector2(eb.position.x + 14, eb.position.y + 90), "Your finisher decides how it plays.", 15, Color(1, 0.95, 0.82), 0, 3)
	y += 132
	var p := Tune.path_of(weapon)
	var pb := Rect2(r.position.x + 18, y, r.size.x - 36, 84)
	if p > 0:
		var pd: Dictionary = Tune.TREE[weapon].paths[p - 1]
		HD.panel(self, pb, CY, 14, 0.0, 1.0, Color(0.06, 0.25, 0.33, 0.96), Color(0.03, 0.12, 0.18, 0.96))
		HD.text(self, font, Vector2(pb.position.x + 14, pb.position.y + 32), "%s PATH" % pd.name, 22, Color.WHITE, 0, 6)
		HD.text(self, body, Vector2(pb.position.x + 14, pb.position.y + 62), String(pd.tag).capitalize(), 15, Color(0.75, 0.93, 1.0), 0, 3)
	else:
		HD.panel(self, pb, Color(0.4, 0.45, 0.6), 14)
		HD.text(self, font, Vector2(pb.position.x + 14, pb.position.y + 32), "NO PATH YET", 22, Color(0.85, 0.88, 0.98), 0, 6)
		HD.text(self, body, Vector2(pb.position.x + 14, pb.position.y + 62), "Fitting a V3 part picks one.", 15, Color(0.7, 0.75, 0.88), 0, 3)

func _pipe(a: Vector2, b: Vector2, lit: bool) -> void:
	draw_line(a, b, INK, 15.0 if lit else 11.0, true)
	draw_line(a, b, CY if lit else DIMC, 6.0 if lit else 5.0, true)
	if lit:
		var k := fmod(t * 0.9, 1.0)
		draw_circle(a.lerp(b, k), 5.0, Color(1, 1, 1, 0.8))

func _tree() -> void:
	var tr: Dictionary = Tune.TREE[weapon]
	var p := Tune.path_of(weapon)
	var root_own := Tune.owned(tr.root)
	# pipes
	for k in 3:
		var x: float = COLS[k]
		var lit := p == k + 1
		var ids: Array = tr.paths[k].ids
		_pipe(Vector2(x, 342), Vector2(x, 386), lit and Tune.owned(ids[1]))
		_pipe(Vector2(x, 478), Vector2(x, 522), lit and Tune.owned(ids[0]))
		_pipe(Vector2(x, 614), Vector2(x, 658), lit)
		_pipe(Vector2(minf(x, 800), 658), Vector2(maxf(x, 800), 658), lit or (p == 0 and root_own and k == 1))
	_pipe(Vector2(800, 658), Vector2(800, 700), root_own)
	# path headers
	for k in 3:
		var pd: Dictionary = tr.paths[k]
		var on := p == k + 1
		var shut := p > 0 and not on
		var hr := Rect2(COLS[k] - 92, 148, 184, 48)
		HD.panel(self, hr, CY if on else Color(0.3, 0.35, 0.5), 24, 0.0, 0.55 if shut else 1.0,
			Color(0.07, 0.3, 0.4, 0.96) if on else Color(0.08, 0.1, 0.2, 0.95), Color(0.03, 0.15, 0.22, 0.96) if on else Color(0.04, 0.06, 0.13, 0.95))
		HD.text(self, font, Vector2(hr.get_center().x, hr.position.y + 23), "%s PATH" % pd.name, 18, Color.WHITE if not shut else Color(0.5, 0.55, 0.7), 1, 5)
		HD.text(self, body, Vector2(hr.get_center().x, hr.position.y + 41), String(pd.tag), 12, Color(0.7, 0.92, 1.0) if not shut else Color(0.4, 0.45, 0.6), 1, 3)
	# nodes
	_node(0, 1, tr.root)
	for k in 3:
		for r in 3: _node(r + 1, k, tr.paths[k].ids[r])

func _node(r: int, c: int, id: String) -> void:
	var it: Dictionary = Tune.MODS[id]
	var st := _state(id)
	var rect := _node_rect(r, c)
	var sel := row == r and (r == 0 or col == c)
	var pop: float = pops.get(id, 0.0)
	var grow := 6.0 * sin(clampf(pop / 0.6, 0, 1) * PI) + (2.0 * sin(t * 5.0) if sel else 0.0)
	if sel and deny > 0.0: rect.position.x += sin(t * 70.0) * 8.0 * deny / 0.35
	var rr := rect.grow(grow)
	var fin := bool(it.get("fin", false))
	var acc: Color = {"own": CY, "buy": GOLD, "lock": Color(0.35, 0.65, 0.8), "closed": Color(0.22, 0.26, 0.4)}[st]
	if fin and st != "closed": acc = GOLD
	var top: Color = {"own": Color(0.08, 0.34, 0.46, 0.97), "buy": Color(0.38, 0.29, 0.06, 0.97), "lock": Color(0.1, 0.16, 0.32, 0.96), "closed": Color(0.07, 0.09, 0.17, 0.95)}[st]
	var bot: Color = {"own": Color(0.03, 0.16, 0.24, 0.97), "buy": Color(0.17, 0.12, 0.02, 0.97), "lock": Color(0.05, 0.08, 0.18, 0.96), "closed": Color(0.04, 0.05, 0.1, 0.95)}[st]
	HD.panel(self, rr, acc, 18, 0.0, 1.0, top, bot)
	if st == "lock":   # dashed look: notches along the rim
		for k in 10:
			var fx := rr.position.x + 16 + k * (rr.size.x - 32) / 9.0
			draw_line(Vector2(fx, rr.position.y - 2), Vector2(fx + 6, rr.position.y - 2), INK, 4.0)
			draw_line(Vector2(fx, rr.end.y + 2), Vector2(fx + 6, rr.end.y + 2), INK, 4.0)
	if sel:
		var a := 0.55 + 0.35 * sin(t * 6.0)
		draw_polyline(HD._closed(HD.rrect(rr.grow(12), 26.0)), Color(GOLD if st == "buy" else Color.WHITE, a), 3.0, true)
	_hits.append([rect, "node", Vector2i(r, c)])
	var bc := Vector2(rr.position.x + 40, rr.get_center().y)
	_hex(bc, 27.0 if not fin else 31.0, st, id)
	var tx := rr.position.x + 78
	var dim := st == "closed"
	var ty := rr.get_center().y + 7
	if fin:
		var tg := Rect2(tx, rr.position.y + 22, 82, 19)
		draw_rect(tg, GOLD if not dim else Color(0.2, 0.24, 0.36))
		HD.text(self, body, Vector2(tg.get_center().x, tg.end.y - 4), "FINISHER", 11, Color(0.17, 0.11, 0.0) if not dim else Color(0.45, 0.5, 0.65), 1, 0)
		ty = rr.position.y + 72
	HD.text(self, font, Vector2(tx, ty - (8 if not fin else 0)), String(it.name), F861.fit(font, String(it.name), 19 if not fin else 21, rr.end.x - tx - 12.0), Color.WHITE if not dim else Color(0.45, 0.5, 0.66), 0, 5)
	var sub := ""
	var sc := Color(0.75, 0.93, 1.0)
	match st:
		"own":
			sub = "V%d · %s" % [int(it.lv), "Fitted" if Tune.on(id) else "Switched off"]; sc = CY if Tune.on(id) else Color(0.6, 0.65, 0.75)
		"buy":
			sub = "BUY · %d NIBS" % int(it.price); sc = GOLD if Tune.nibs() >= int(it.price) else Color(1, 0.55, 0.45)
		"lock":
			sub = "Unlocks at V%d" % int(it.lv) if Tune.why_not(id) == "level" else "Fit the one below"
			sc = Color(0.6, 0.78, 0.88)
		"closed":
			sub = "Path closed"; sc = Color(0.36, 0.4, 0.55)
	HD.text(self, body, Vector2(tx, ty + (16 if not fin else 22)), sub, 13, sc, 0, 3)

func _hex(c: Vector2, r: float, st: String, id: String) -> void:
	var pts := PackedVector2Array()
	for k in 6:
		var a := -PI / 2.0 + k * TAU / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	var inner := PackedVector2Array()
	for p in pts: inner.append(c + (p - c) * 0.8)
	var fill: Color = {"own": CY, "buy": GOLD, "lock": Color(0.15, 0.24, 0.4), "closed": Color(0.12, 0.14, 0.25)}[st]
	var ink2: Color = {"own": Color(0.02, 0.14, 0.2), "buy": Color(0.17, 0.11, 0.0), "lock": Color(0.62, 0.85, 0.93), "closed": Color(0.3, 0.34, 0.47)}[st]
	draw_colored_polygon(pts, INK)
	draw_colored_polygon(inner, fill)
	draw_colored_polygon(PackedVector2Array([inner[5], inner[0], inner[1], c]), Color(1, 1, 1, 0.18))
	_glyph(id, c, r * 0.45, ink2)

## Small line drawings for each part (in a -1..1 box).
func _glyph(id: String, c: Vector2, s: float, k: Color) -> void:
	var w := maxf(2.0, s * 0.22)
	var L := func(pts: Array):
		var pv := PackedVector2Array()
		for p in pts: pv.append(c + (p as Vector2) * s)
		draw_polyline(pv, k, w, true)
	var kind: String = {
		"lancer_cool": "coil", "lancer_bounce": "bounce", "lancer_cling": "zap", "lancer_thunder": "storm", "lancer_cold": "snow", "lancer_lens": "lens",
		"lancer_rail": "rail", "lancer_hot": "flame", "lancer_twin": "twin", "lancer_melt": "nova",
		"bloom_thorn": "thorn", "bloom_wide": "fan", "bloom_pollen": "puff", "bloom_bramble": "thorn3", "bloom_choke": "choke", "bloom_slug": "slug",
		"bloom_sunflower": "sun", "bloom_reach": "fist", "bloom_reload": "loop", "bloom_bouquet": "fan",
		"lobber_long": "arc", "lobber_bounce": "bounce", "lobber_super": "bounce", "lobber_pinball": "pins", "lobber_homing": "target", "lobber_sticky": "drop",
		"lobber_tracker": "target", "lobber_heavy": "bomb", "lobber_mother": "pins", "lobber_mega": "nova",
		"hive_quick": "zap", "hive_brood": "twin", "hive_rehatch": "loop", "hive_endless": "inf", "hive_guard": "shield", "hive_honey": "shield",
		"hive_fort": "shield", "hive_sting": "thorn", "hive_stack": "stack", "hive_mark": "target" }.get(id, "star")
	match kind:
		"coil":
			for y in [-0.6, -0.2, 0.2, 0.6]: L.call([Vector2(-0.8, y), Vector2(0.8, y)])
			L.call([Vector2(-0.8, -0.6), Vector2(-1.0, -0.4), Vector2(-0.8, -0.2)]); L.call([Vector2(0.8, -0.2), Vector2(1.0, 0.0), Vector2(0.8, 0.2)])
		"bounce": L.call([Vector2(-0.9, -0.8), Vector2(0, 0.7), Vector2(0.9, -0.8)]); draw_circle(c + Vector2(0, 0.75) * s, s * 0.22, k)
		"zap": L.call([Vector2(0.2, -1), Vector2(-0.4, 0.05), Vector2(0.3, 0.05), Vector2(-0.2, 1)])
		"storm":
			draw_circle(c + Vector2(-0.35, -0.35) * s, s * 0.4, k); draw_circle(c + Vector2(0.3, -0.4) * s, s * 0.45, k)
			L.call([Vector2(0.05, 0.0), Vector2(-0.25, 0.5), Vector2(0.15, 0.5), Vector2(-0.15, 1.0)])
		"snow":
			for a in [0.0, PI / 3.0, 2.0 * PI / 3.0]: L.call([Vector2(cos(a), sin(a)), Vector2(-cos(a), -sin(a))])
		"lens": draw_arc(c + Vector2(-0.2, -0.2) * s, s * 0.6, 0, TAU, 20, k, w, true); L.call([Vector2(0.25, 0.25), Vector2(0.95, 0.95)])
		"rail":
			L.call([Vector2(-1, 0), Vector2(0.9, 0)]); L.call([Vector2(0.4, -0.5), Vector2(0.95, 0), Vector2(0.4, 0.5)])
			L.call([Vector2(-1, -0.45), Vector2(-0.4, -0.45)]); L.call([Vector2(-1, 0.45), Vector2(-0.4, 0.45)])
		"flame": L.call([Vector2(0, 1), Vector2(-0.6, 0.4), Vector2(-0.3, -0.2), Vector2(0, -1), Vector2(0.4, -0.2), Vector2(0.6, 0.4), Vector2(0, 1)])
		"twin": L.call([Vector2(-0.9, 0.9), Vector2(0, -0.9), Vector2(0.9, 0.9)]); L.call([Vector2(-0.4, 0.2), Vector2(0.4, 0.2)])
		"nova":
			draw_circle(c, s * 0.32, k)
			for i in 8:
				var a := i * TAU / 8.0
				L.call([Vector2(cos(a), sin(a)) * 0.55, Vector2(cos(a), sin(a)) * 1.0])
		"thorn": L.call([Vector2(-0.9, 0.8), Vector2(0.9, -0.8)]); L.call([Vector2(-0.3, 0.25), Vector2(-0.6, -0.2)]); L.call([Vector2(0.3, -0.25), Vector2(0.6, 0.2)])
		"thorn3":
			for x in [-0.6, 0.0, 0.6]: L.call([Vector2(x - 0.25, 0.9), Vector2(x, -0.6 + absf(x) * 0.4), Vector2(x + 0.25, 0.9)])
		"fan":
			for a in [-0.6, -0.3, 0.0, 0.3, 0.6]: L.call([Vector2(0, 0.9), Vector2(sin(a), -cos(a)) * 0.95])
		"puff":
			for q in [Vector2(-0.4, 0.1), Vector2(0.1, -0.3), Vector2(0.45, 0.2)]: draw_arc(c + q * s, s * 0.42, 0, TAU, 16, k, w, true)
		"choke": draw_arc(c, s * 0.85, 0, TAU, 20, k, w, true); draw_circle(c, s * 0.3, k)
		"slug": draw_circle(c + Vector2(0.2, 0) * s, s * 0.45, k); L.call([Vector2(-1, -0.3), Vector2(-0.4, -0.3)]); L.call([Vector2(-1, 0.3), Vector2(-0.4, 0.3)])
		"sun":
			draw_arc(c, s * 0.4, 0, TAU, 16, k, w, true)
			for i in 10:
				var a := i * TAU / 10.0
				L.call([Vector2(cos(a), sin(a)) * 0.6, Vector2(cos(a), sin(a)) * 0.98])
		"fist": draw_rect(Rect2(c + Vector2(-0.6, -0.5) * s, Vector2(0.9, 1.0) * s), k); L.call([Vector2(0.4, 0), Vector2(1.0, 0)]); L.call([Vector2(0.7, -0.3), Vector2(1.0, 0), Vector2(0.7, 0.3)])
		"loop": draw_arc(c, s * 0.75, 0.4, TAU - 0.3, 20, k, w, true); L.call([Vector2(0.75, -0.55), Vector2(0.72, 0.0), Vector2(0.25, -0.15)])
		"arc": draw_arc(c + Vector2(0, 0.6) * s, s * 0.95, PI, TAU, 16, k, w, true); draw_circle(c + Vector2(0.9, 0.6) * s, s * 0.22, k)
		"pins":
			for q in [Vector2(-0.5, 0.4), Vector2(0.5, 0.4), Vector2(0, -0.4)]: draw_circle(c + q * s, s * 0.3, k)
		"target": draw_arc(c, s * 0.85, 0, TAU, 20, k, w, true); draw_arc(c, s * 0.42, 0, TAU, 16, k, w, true); draw_circle(c, s * 0.12, k)
		"drop": L.call([Vector2(0, -1), Vector2(-0.6, 0.2), Vector2(-0.3, 0.8), Vector2(0.3, 0.8), Vector2(0.6, 0.2), Vector2(0, -1)])
		"bomb": draw_circle(c + Vector2(0, 0.2) * s, s * 0.7, k); L.call([Vector2(0.3, -0.45), Vector2(0.6, -0.95)])
		"inf": draw_arc(c + Vector2(-0.45, 0) * s, s * 0.42, 0, TAU, 16, k, w, true); draw_arc(c + Vector2(0.45, 0) * s, s * 0.42, 0, TAU, 16, k, w, true)
		"shield": L.call([Vector2(-0.8, -0.7), Vector2(0, -1), Vector2(0.8, -0.7), Vector2(0.7, 0.2), Vector2(0, 1), Vector2(-0.7, 0.2), Vector2(-0.8, -0.7)])
		"stack":
			for y in [-0.6, 0.0, 0.6]: L.call([Vector2(-0.8, y), Vector2(0, y - 0.3), Vector2(0.8, y)])
		_: HD.icon(self, "star", c, s, k)

func _right() -> void:
	var r := Rect2(1228, 140, 316, 676)
	HD.panel(self, r, Color(0.35, 0.45, 0.7), 22)
	var x := r.position.x + 20
	if row == 4:
		HD.text(self, font, Vector2(x, r.position.y + 50), "PICK A WEAPON", 26, Color.WHITE, 0, 6)
		draw_multiline_string(body, Vector2(x, r.position.y + 90), "Move left and right to switch weapons, then down to its tree.", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 17, -1, Color(0.85, 0.9, 1.0))
		return
	var id := sel_id()
	var it: Dictionary = Tune.MODS[id]
	var st := _state(id)
	_hex(Vector2(x + 34, r.position.y + 54), 34.0, st, id)
	var pth := "FIRST UPGRADE" if int(it.path) == 0 else "%s PATH" % Tune.TREE[weapon].paths[int(it.path) - 1].name
	HD.text(self, body, Vector2(x + 80, r.position.y + 40), ("V%d · " % int(it.lv)) + pth, 13, GOLD, 0, 3)
	var nm: String = it.name
	var ns := 28 if font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x < r.size.x - 120 else 22
	HD.text(self, font, Vector2(x + 80, r.position.y + 74), nm, ns, Color.WHITE, 0, 7)
	if bool(it.get("fin", false)):
		var tg := Rect2(x, r.position.y + 104, 150, 24)
		draw_rect(tg, GOLD)
		HD.text(self, body, Vector2(tg.get_center().x, tg.end.y - 6), "EVOLUTION FINISHER", 12, Color(0.17, 0.11, 0.0), 1, 0)
	var desc: String = String(it.desc).trim_prefix("Evolution finisher. ")
	var dw := r.size.x - 40
	var dy := r.position.y + 162
	draw_multiline_string(body, Vector2(x, dy), desc, HORIZONTAL_ALIGNMENT_LEFT, dw, 18, -1, Color(0.9, 0.94, 1.0))
	dy += body.get_multiline_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, dw, 18).y + 22
	# status line
	var why := Tune.why_not(id)
	var stx := ""
	match why:
		"owned": stx = "Fitted and %s." % ("ON" if Tune.on(id) else "switched OFF")
		"closed": stx = "Path closed. Re-tool to switch."
		"level": stx = "Opens at V%d." % int(it.lv)
		"prev": stx = "Fit %s first." % Tune.MODS[Tune.prev_of(id)].name
		_: stx = "Ready to fit."
	HD.text(self, font, Vector2(x, dy), stx, 19, CY if why == "owned" else (GOLD if why == "" else Color(0.75, 0.8, 0.95)), 0, 5)
	dy += 26
	# the path at a glance: its three parts, ticked when fitted
	var pi := int(it.path)
	if pi == 0 and Tune.path_of(weapon) > 0: pi = Tune.path_of(weapon)
	if pi > 0:
		var pd: Dictionary = Tune.TREE[weapon].paths[pi - 1]
		var box := Rect2(x, dy, dw, 132)
		draw_rect(box, Color(0.02, 0.04, 0.1, 0.7))
		draw_rect(box, Color(0.25, 0.32, 0.5), false, 2.0)
		HD.text(self, body, Vector2(x + 12, dy + 24), "%s PATH" % pd.name, 14, Color(0.7, 0.8, 0.98), 0, 3)
		for k in 3:
			var pid: String = pd.ids[k]
			var yy := dy + 52 + k * 28
			var own := Tune.owned(pid)
			var here := pid == id
			draw_circle(Vector2(x + 22, yy - 6), 9.0, INK)
			draw_circle(Vector2(x + 22, yy - 6), 7.0, (GOLD if k == 2 else CY) if own else Color(0.15, 0.2, 0.33))
			if own: draw_polyline(PackedVector2Array([Vector2(x + 18, yy - 6), Vector2(x + 21, yy - 3), Vector2(x + 27, yy - 10)]), INK, 2.5, true)
			HD.text(self, font if here else body, Vector2(x + 40, yy), "V%d  %s" % [k + 3, Tune.MODS[pid].name], 16, Color.WHITE if here else Color(0.75, 0.8, 0.93), 0, 4)
		dy += 148
	else:
		draw_multiline_string(body, Vector2(x, dy + 6), "Every path starts here. At V3 you pick one of three paths for this weapon.", HORIZONTAL_ALIGNMENT_LEFT, dw, 15, -1, Color(0.7, 0.76, 0.9))
		dy += 60
	# info line (last action)
	if info != "":
		if not P496.draw(self, body, Vector2(x, dy + 4), info, 15, Color(1, 0.6, 0.5) if info_bad else Color(0.75, 0.95, 0.8), 0, INK, dw, 3): draw_multiline_string(body, Vector2(x, dy + 4), info, HORIZONTAL_ALIGNMENT_LEFT, dw, 15, 3, Color(1, 0.6, 0.5) if info_bad else Color(0.75, 0.95, 0.8))
	# buy / toggle button
	var br := Rect2(x, r.end.y - 154, r.size.x - 40, 62)
	var can := why == ""
	var afford := Tune.nibs() >= int(it.price)
	var label := "BUY · %d NIBS" % int(it.price)
	if why == "owned": label = "SWITCH %s" % ("OFF" if Tune.on(id) else "ON")
	elif not can: label = "LOCKED"
	var bc := GOLD if can and afford else (CY if why == "owned" else Color(0.35, 0.38, 0.5))
	HD.panel(self, br, bc, 16, 0.0, 1.0, bc.lightened(0.15) if can and afford else bc.darkened(0.45), bc.darkened(0.25) if can and afford else bc.darkened(0.7))
	HD.text(self, font, Vector2(br.get_center().x, br.get_center().y + 10), label, 26, Color.WHITE, 1, 7)
	_hits.append([br, "buy", ""])
	var rr := Rect2(x, r.end.y - 72, r.size.x - 40, 46)
	var p := Tune.path_of(weapon)
	var armed := retool_armed > 0.0
	HD.panel(self, rr, GOLD if armed else Color(0.3, 0.35, 0.5), 12, 0.0, 1.0 if p > 0 else 0.45)
	HD.text(self, body, Vector2(rr.get_center().x, rr.get_center().y + 6), ("Press again: %d nibs back" % _refund()) if armed else ("Re-tool: switch path (+%d)" % _refund() if p > 0 else "Re-tool: switch path"), 15, Color.WHITE, 1, 3)
	_hits.append([rr, "retool", ""])

func _footer() -> void:
	draw_rect(Rect2(0, 840, DW, 60), Color(0.06, 0.08, 0.16))
	draw_rect(Rect2(0, 836, DW, 5), INK)
	var x := 170.0
	var y := 878.0
	for e in [["Fitted", CY, Color(0.06, 0.28, 0.38)], ["Ready to buy", GOLD, Color(0.3, 0.22, 0.04)], ["Needs a higher level", Color(0.35, 0.65, 0.8), Color(0.08, 0.13, 0.27)], ["Path closed", Color(0.22, 0.26, 0.4), Color(0.06, 0.08, 0.15)]]:
		var sw := Rect2(x, y - 15, 20, 16)
		draw_rect(sw.grow(3), e[1]); draw_rect(sw, e[2])
		x += 30 + HD.text(self, body, Vector2(x + 30, y), e[0], 15, Color(0.85, 0.9, 1.0), 0, 3) + 36
	draw_line(Vector2(x, 852), Vector2(x, 888), Color(0.2, 0.25, 0.4), 3.0)
	x += 36
	var dev := HintDev.device()
	var hints: Array = [["%s · buy" % _key("fire"), ""], ["%s · re-tool" % _key("melee"), ""], [HintDev.pick({ kb = "ESC · back", pad = "{%s} · back" % P496.key("dash"), touch = "BACK" }, dev), "back"]]
	for h in hints:
		var w := HD.text(self, body, Vector2(x, y), h[0], 15, Color(0.85, 0.9, 1.0), 0, 3)
		if h[1] == "back": _hits.append([Rect2(x - 10, 846, w + 20, 46), "back", ""])
		x += w + 36
