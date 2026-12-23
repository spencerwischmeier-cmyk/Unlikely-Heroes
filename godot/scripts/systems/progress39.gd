extends Node
## ux39 (2026-12-05): the per-level progress page, the Gripe moment and phone-size callouts. `--no-ux39` turns
## all of it off (no PROGRESS button, the old Gripe toast, the boss callouts back to small 3D labels).
##   - Pause > LEVEL PROGRESS (menus.gd builds the page; rows() and draw_row() here): one row per thing the level
##     holds, from per-level data (LEVELS below, or a level's own `progress39` Dictionary, same shape):
##       pickups  Game.level.pickup_spots of one kind: found / total, a bar; spots behind a gadget lock that is
##                still shut show a padlock and "Behind a lock you can't open yet" (level/gadget_locks.gd)
##       finds    the one-time finds (menus.gd FIND_AREAS): all of them, and the area Vesk is in
##       gripe    a joke skill task (systems/collectibles.gd GRIPES: name, joke, goal; Game.data.gripes counts)
##       nibs     Chrome Nibs in hand (Game.data.chrome_nibs) and how many wait behind the level's locks
##   - a Gripe completed: a postcard card drops in under the top of the screen, a red RETURNED stamp slams onto it
##     (job_stamp), then the side-job gold sting (job_gold); Dodger cheers
##   - callout(): the boss's JUMP! / GRIND! / JIB STUCK! calls. On touch screens they pop as big HUD words where the
##     3D point lands on screen (kept inside the middle of the screen, clear of the thumb buttons); elsewhere the
##     3D float text as before
##   - on touch screens the pause card, settings, moves and progress pages scale up to fill a phone (menus.gd
##     fit()), so their text is readable at 844x390
## `--progress-test` (headless, with --no-title --no-bots --no-cutscenes): checks every row against the level data
##   (pickup spots, FIND_AREAS, GRIPES, lock rewards), that the rows move when something is found, the Gripe moment
##   fires once, the page opens / closes from the pause menu with keys and pad, and every text fits at 844x390;
##   prints PASS/FAIL per check and quits (the save is put back as it was).
## `--ux39-demo=hud|gripe|progress|progress_some` (screenshots): a hint card + a vault quip + JUMP!/GRIND!, the Gripe
##   card, or the page (progress_some: with some washers and finds and the Gripe done, in memory only).

const HD := preload("res://scripts/ui/hud_draw.gd")
const GL := preload("res://scripts/level/gadget_locks.gd")
const Col := preload("res://scripts/systems/collectibles.gd")
const Device := preload("res://scripts/device.gd")
const P40 := preload("res://scripts/perf40.gd")

static var on: bool = not OS.get_cmdline_user_args().has("--no-ux39")
static var inst: Node = null

const LOCKED_LINE := "Behind a lock you can't open yet."
const GREY := Color(0.62, 0.66, 0.74)

## Per level (Game.data.level): what the page lists, in order. A level can carry its own `progress39` instead.
const LEVELS := {
	"skyharbor": { num = 1, name = "SKYHARBOR", rows = [
		{ kind = "pickups", of = "washer", title = "LUCKY WASHERS", icon = "washer", color = Color(1.0, 0.82, 0.3),
			desc = "Gold washers tucked into nooks all over town.", done = "Every washer in Skyharbor. Lucky you!" },
		{ kind = "finds", title = "FINDS", icon = "flag", color = Color(0.55, 1.0, 0.55),
			desc = "One-off oddities to poke, read and bonk.", done = "Seen it all. Skyharbor has no secrets left." },
		{ kind = "gripe", id = "return_to_sender" },
		{ kind = "pickups", of = "page", title = "PINK SLIP PAGE", icon = "page", color = Color(1.0, 0.55, 0.78),
			desc = "One page hides somewhere on every planet.", done = "Found it! One page down." },
		{ kind = "nibs", title = "CHROME NIBS", icon = "nib", color = Color(0.78, 0.9, 1.0),
			desc = "Rare chrome for weapon mods at Gizmart's Tune-Up Bench." },
	] },
}

var t := 0.0
var cards: Array = []          # live gripe cards (Controls on the HUD)
var card_n := 0                # gripe moments shown (for --progress-test)
var calls: Array = []          # { text, col, pos (world), t, size }
var call_layer: Control
var _fails := 0
var _args := OS.get_cmdline_user_args()

func _ready() -> void:
	if not on: set_process(false); return
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Device.touch(): get_tree().create_timer(0.6).timeout.connect(_phone_hud)
	if _args.has("--progress-test"): get_tree().create_timer(2.5).timeout.connect(_test)
	for a in _args:
		if a.begins_with("--ux39-demo="): get_tree().create_timer(2.0).timeout.connect(_demo.bind(a.substr(12)))

func active() -> bool:
	return on

func _exit_tree() -> void:
	if inst == self: inst = null

## touch screens: hint cards / toasts (teach27's cards are toasts) and the in-play subtitles (the vault quips) a size
## up. At 844x390 a toast's line was 7 pt and a subtitle 11 pt; now about 9.5 and 13. Toasts grow leftward from the
## right edge they already keep (left of the pause button, touch_controls.gd), subtitles upward from their bottom.
const TOAST_SCALE := 1.32
const SUBS_SCALE := 1.2
func _phone_hud() -> void:
	var hud = Game.hud
	if hud == null: return
	var tb = hud.get("toast_box")
	if tb is Control:
		# (its right edge 70 px further left, so two tall cards stop short of PING's column below it)
		var w: float = tb.offset_right - tb.offset_left
		tb.offset_right = minf(tb.offset_right, -200.0); tb.offset_left = tb.offset_right - w
		tb.pivot_offset = Vector2(w, 0.0); tb.scale = Vector2.ONE * TOAST_SCALE
	var sb = hud.get("subs")
	if sb is Control:
		sb.pivot_offset = Vector2(sb.size.x * 0.5, sb.size.y); sb.scale = Vector2.ONE * SUBS_SCALE

# ---------------------------------------------------------------- data
static func level_def() -> Dictionary:
	var L = Game.level
	if L and L.get("progress39") is Dictionary: return L.progress39
	return LEVELS.get(str(Game.data.get("level", "skyharbor")), {})

static func gripe_count(id: String) -> int:
	var g = Game.data.get("gripes", {})
	return int(g.get(id, 0)) if g is Dictionary else 0

## The rows for the level in play. ctx: finds = Callable -> Vector2i (all), here = Callable -> [area name, Vector2i].
## Each row: title, icon, color, desc, count (the big text), have, total (0: no bar), state ("todo" / "done" / "locked"),
## locked_n (how many still wait behind a lock).
static func rows(ctx := {}) -> Array:
	var out: Array = []
	var spots = Game.level.get("pickup_spots") if Game.level else null
	if not (spots is Array): spots = []
	for d in level_def().get("rows", []):
		var r := { title = str(d.get("title", "")), icon = str(d.get("icon", "star")), color = d.get("color", Color.WHITE),
			desc = str(d.get("desc", "")), count = "", have = 0, total = 0, state = "todo", locked_n = 0, kind = d.kind }
		match d.kind:
			"pickups":
				for s in spots:
					if s.kind != d.of: continue
					r.total += 1
					if Game.is_collected(s.kind, s.id): r.have += 1
					elif s.has("lock") and GL.on() and not GL.is_open(s.lock): r.locked_n += 1
				if r.total == 0: continue
				r.count = "%d/%d" % [r.have, r.total]
				if r.have >= r.total: r.state = "done"; r.desc = str(d.get("done", r.desc))
				elif r.locked_n >= r.total - r.have: r.state = "locked"; r.desc = LOCKED_LINE
				elif r.locked_n > 0: r.desc += "  (%d behind a lock you can't open yet.)" % r.locked_n
			"finds":
				var f: Vector2i = ctx.finds.call() if ctx.get("finds") is Callable else Vector2i.ZERO
				if f.y == 0: continue
				r.have = f.x; r.total = f.y; r.count = "%d/%d" % [f.x, f.y]
				if f.x >= f.y: r.state = "done"; r.desc = str(d.get("done", r.desc))
				elif ctx.get("here") is Callable:
					var h: Array = ctx.here.call()
					if h.size() == 2 and (h[1] as Vector2i).y > 0: r.desc += "  Here in %s: %d/%d." % [str(h[0]).capitalize(), h[1].x, h[1].y]
			"gripe":
				var g: Dictionary = Col.GRIPES.get(d.id, {})
				if g.is_empty(): continue
				var goal := int(g.get("goal", Col.GRIPE_GOAL))
				r.title = "GRIPE: " + str(g.name); r.icon = "gripe"; r.color = Color(0.6, 1.0, 0.5)
				r.desc = str(g.get("joke", g.get("desc", "")))
				r.total = goal; r.have = mini(goal, gripe_count(d.id))
				if Game.is_collected("gripe", d.id): r.have = goal; r.state = "done"; r.desc = str(g.get("done", "Settled!"))
				r.count = "%d/%d" % [r.have, r.total]
			"nibs":
				r.have = preload("res://scripts/level/prog288/prog288.gd").nibs_have(); r.count = str(r.have)
				if preload("res://scripts/level/prog288/prog288.gd").ON: r.desc = "Rare chrome for weapon mods at Gizmart."     # prog288: what you hold; one line
				if GL.on():
					for lk in GL.list(Game.level):
						if GL.is_open(lk.id): continue
						for rw in lk.get("rewards", []): if rw.kind == "nibs": r.locked_n += int(rw.n)
				if r.locked_n > 0: r.desc += preload("res://scripts/level/text495/text495.gd").v("  %d more in the bank vault.", "  %d glint in the bank vault...") % r.locked_n
				elif r.have > 0: r.desc += preload("res://scripts/level/text495/text495.gd").v("  Ready to spend.", "  Hang on to them.")
			_: continue
		out.append(r)
	return out

# ---------------------------------------------------------------- drawing (the page rows)
const ROW_H := 104.0
const TITLE_FS := 30
const DESC_FS := 24
const DESC_MIN_FS := 21
const RIGHT_W := 230.0

## One row of the progress page, drawn into a Control `size` big. Returns false if any text had to be cut.
static func draw_row(ci: CanvasItem, size: Vector2, r: Dictionary, head: Font, body: Font, t: float) -> bool:
	var fits := true
	var locked: bool = r.state == "locked"
	var done: bool = r.state == "done"
	var col: Color = r.color
	var acc: Color = GREY if locked else col
	HD.panel(ci, Rect2(6, 6, size.x - 12, size.y - 12), acc, 14, 0.0, 0.92 if locked else 1.0)
	var cy := size.y * 0.5
	var bc := Vector2(58, cy)
	HD.badge(ci, bc, 32, acc, 1.0)
	if r.icon == "nib": draw_nib(ci, bc, 22, col)
	else: HD.icon(ci, r.icon, bc, 20, col, 0.55 if locked else 1.0)
	if locked:   # a padlock over the icon
		HD.badge(ci, bc + Vector2(24, 22), 14, GREY)
		HD.icon(ci, "lock", bc + Vector2(24, 22), 9, Color(0.9, 0.92, 0.96))
	var x0 := 108.0
	var tw := size.x - x0 - RIGHT_W - 20.0
	var fs := TITLE_FS
	while fs > 22 and head.get_string_size(r.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tw: fs -= 1
	if head.get_string_size(r.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tw: fits = false
	HD.text(ci, head, Vector2(x0, 42), r.title, fs, acc.lightened(0.2), 0, 6)
	# the line under it: one line if it fits (shrunk a little at most), else two
	var ds := DESC_FS
	while ds > DESC_MIN_FS and body.get_string_size(r.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, ds).x > tw: ds -= 1
	var dcol := Color(0.9, 0.94, 1.0) if not locked else Color(0.82, 0.85, 0.9)
	if body.get_string_size(r.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, ds).x <= tw:
		HD.text(ci, body, Vector2(x0, 76), r.desc, ds, dcol, 0, 4)
	else:
		var h := body.get_multiline_string_size(r.desc, HORIZONTAL_ALIGNMENT_LEFT, tw, DESC_MIN_FS).y
		if h > DESC_MIN_FS * 2.6: fits = false
		ci.draw_multiline_string_outline(body, Vector2(x0, 66), r.desc, HORIZONTAL_ALIGNMENT_LEFT, tw, DESC_MIN_FS, 2, HD.capped_outline(DESC_MIN_FS, 4), HD.INK)
		ci.draw_multiline_string(body, Vector2(x0, 66), r.desc, HORIZONTAL_ALIGNMENT_LEFT, tw, DESC_MIN_FS, 2, dcol)
	# right: the count (or LOCKED), a bar, a DONE stamp
	var rx := size.x - 30.0
	var bx := size.x - RIGHT_W
	if locked and r.kind == "pickups":
		HD.text(ci, head, Vector2(rx, 50), "LOCKED", 32, Color(0.85, 0.88, 0.94), 2, 6)
		HD.text(ci, body, Vector2(rx, 80), "Comes later", 20, Color(0.75, 0.8, 0.88), 2, 4)
	else:
		var cc := Color(1, 0.9, 0.5) if done else Color.WHITE
		HD.text(ci, head, Vector2(rx, 50 if r.total > 0 else 62), r.count, 40, cc, 2, 7)
		if r.total > 0:
			var br := Rect2(bx, 64, rx - bx, 14)
			var f := clampf(float(r.have) / maxf(1.0, r.total), 0.0, 1.0)
			ci.draw_colored_polygon(HD.rrect(br.grow(2), 7), HD.INK)
			ci.draw_colored_polygon(HD.rrect(br, 6), HD.SLOT)
			if f > 0.005: ci.draw_colored_polygon(HD.rrect(Rect2(br.position, Vector2(maxf(12.0, br.size.x * f), br.size.y)), 6), col)
		elif r.locked_n > 0:   # nibs: the ones waiting, as dim chips with a padlock
			var n: int = mini(r.locked_n, 5)
			for i in n:
				var c := Vector2(rx - 14 - i * 30, 80)
				draw_nib(ci, c, 13, Color(0.6, 0.66, 0.76), 0.8)
			HD.icon(ci, "lock", Vector2(rx - 10 - n * 30, 80), 11, Color(0.75, 0.8, 0.88))
		if done:
			var sc := Vector2(bx - 34, cy) if not preload("res://scripts/level/f861/f861.gd").ON else Vector2(bx - 54, cy - 3)      # f861: clear of the bar
			ci.draw_set_transform(sc, -0.22, Vector2.ONE)
			var sr := Rect2(-52, -20, 104, 40)
			ci.draw_rect(sr, Color(0.25, 1.0, 0.45, 0.95), false, 4.0)
			HD.text(ci, head, Vector2(0, 10), "DONE", 26, Color(0.4, 1.0, 0.55), 1, 4)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return fits

## A Chrome Nib: a pen-nib-shaped sliver of chrome with a slit and a breather hole.
static func draw_nib(ci: CanvasItem, c: Vector2, s: float, col: Color, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	for p in [Vector2(0, -1.0), Vector2(0.62, -0.25), Vector2(0.5, 0.55), Vector2(0.22, 0.98), Vector2(-0.22, 0.98), Vector2(-0.5, 0.55), Vector2(-0.62, -0.25)]:
		pts.append(c + p * s)
	var ink := Color(HD.INK, alpha)
	var big := PackedVector2Array()
	for p in pts: big.append(c + (p - c) * 1.18)
	ci.draw_colored_polygon(big, ink)
	var cols := PackedColorArray()
	for p in pts:
		var k := clampf((p.x - c.x) / s * 0.5 + 0.5, 0.0, 1.0)
		cols.append(Color(Color(1, 1, 1).lerp(col.darkened(0.35), k), alpha))
	ci.draw_polygon(pts, cols)
	ci.draw_line(c + Vector2(0, -0.92) * s, c + Vector2(0, 0.05) * s, ink, maxf(1.5, s * 0.1), true)
	ci.draw_circle(c + Vector2(0, 0.32) * s, s * 0.14, ink, true, -1, true)

# ---------------------------------------------------------------- the gripe moment
## A Gripe is done: a postcard drops in, a RETURNED stamp slams onto it, a sting plays.
func gripe_done(id: String) -> void:
	var g: Dictionary = Col.GRIPES.get(id, {})
	var hud = Game.hud
	if hud == null or not ("root" in hud): return
	card_n += 1
	var card := Control.new(); card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 0.5; card.anchor_right = 0.5
	# under the boss bar / wave counter; on a phone (where the toasts sit further left and the objective panel
	# reaches further right) it goes to the very top when no boss bar is up, else just clear of the objective
	var top := 150.0; var dx := 0.0
	if Device.touch():
		var boss_up: bool = str(hud.get("boss_name")) != ""
		top = 150.0 if boss_up else 12.0; dx = 26.0 if boss_up else -60.0
	card.offset_left = -330 + dx; card.offset_right = 330 + dx; card.offset_top = top; card.offset_bottom = top + 180
	card.set_meta("d", { name = str(g.get("name", id.to_upper())), line = str(g.get("done", "Settled!")), born = t, stamped = false })
	card.draw.connect(_draw_gripe_card.bind(card))
	hud.root.add_child(card)
	cards.append(card)
	Snd.play("job_popup" if Snd.has_sound("job_popup") else "checkpoint", -4, 0.0, 0.0)
	if not preload("res://scripts/level/finds497/finds497.gd").ON: Snd.bark("dodger", "washer", 1.0)   # finds497: "A Lucky Washer!" is not what a Gripe is

const CARD_LIFE := 4.6
const STAMP_AT := 0.45

func _process(dt: float) -> void:
	t += dt
	for i in range(cards.size() - 1, -1, -1):
		var c: Control = cards[i]
		if not is_instance_valid(c): cards.remove_at(i); continue
		var d: Dictionary = c.get_meta("d")
		var age: float = t - float(d.born)
		if age >= STAMP_AT and not d.stamped:
			d.stamped = true
			Snd.play("job_stamp" if Snd.has_sound("job_stamp") else "checkpoint", -1, 0.0, 0.0)
			get_tree().create_timer(0.35, true, false, true).timeout.connect(func(): Snd.play("job_gold" if Snd.has_sound("job_gold") else "checkpoint", -3, 0.0, 0.0))
			FX.shake(0.25)
		if age > CARD_LIFE: c.queue_free(); cards.remove_at(i); continue
		c.queue_redraw()
	if call_layer and is_instance_valid(call_layer):
		# (perf40: once the last call has gone the layer is redrawn once, empty, then left alone; it was redrawn
		# every frame for the rest of the session after the first boss callout)
		var had := not calls.is_empty()
		for k in range(calls.size() - 1, -1, -1):
			calls[k].t += dt
			if calls[k].t > CALL_LIFE: calls.remove_at(k)
		if had or not P40.on: call_layer.queue_redraw()

func _draw_gripe_card(c: Control) -> void:
	var d: Dictionary = c.get_meta("d")
	var age: float = t - float(d.born)
	var a := clampf(age / 0.15, 0.0, 1.0) * clampf((CARD_LIFE - age) / 0.5, 0.0, 1.0)
	var drop := maxf(0.0, 1.0 - age / 0.3)
	var oy := -drop * drop * 80.0
	var r := Rect2(Vector2(10, 10 + oy), c.size - Vector2(20, 20))
	var col := Color(0.6, 1.0, 0.5)
	HD.panel(c, r, col, 16, 0.0, a)
	# postcard: a stamp box top right, airmail stripes along the bottom
	for k in 14:
		var x := r.position.x + 16 + k * ((r.size.x - 32) / 14.0)
		var sc := Color(1.0, 0.35, 0.3, 0.6 * a) if k % 2 == 0 else Color(0.4, 0.6, 1.0, 0.6 * a)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y - 14), Vector2(x + 18, r.end.y - 14), Vector2(x + 26, r.end.y - 6), Vector2(x + 8, r.end.y - 6)]), sc)
	var bc := Vector2(r.position.x + 52, r.position.y + 58)
	HD.badge(c, bc, 30, col, a)
	HD.icon(c, "gripe", bc, 19, col, a)
	HD.text(c, HD.head_font(), Vector2(r.position.x + 98, r.position.y + 50), "GRIPE SETTLED!", 40, Color(1, 0.92, 0.55), 0, 8, a)
	HD.text(c, HD.head_font(), Vector2(r.position.x + 98, r.position.y + 84), d.name, 26, col.lightened(0.2), 0, 6, a)
	var body := HD.body_font()
	c.draw_string_outline(body, Vector2(r.position.x + 28, r.position.y + 126), d.line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56, 22, 4, Color(HD.INK, a))
	c.draw_string(body, Vector2(r.position.x + 28, r.position.y + 126), d.line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56, 22, Color(0.92, 0.96, 1.0, a))
	# the stamp: big and see-through as it comes down, then it slams to size with a wobble
	if age >= STAMP_AT - 0.12:
		var k := clampf((age - (STAMP_AT - 0.12)) / 0.12, 0.0, 1.0)
		var s := lerpf(2.2, 1.0, k * k)
		var wob := sin(maxf(0.0, age - STAMP_AT) * 30.0) * exp(-maxf(0.0, age - STAMP_AT) * 8.0) * 0.06
		var sa := a * lerpf(0.3, 1.0, k)
		var sc := Vector2(r.end.x - 120, r.position.y + 62)
		c.draw_set_transform(sc, -0.2 + wob, Vector2(s, s))
		var red := Color(0.95, 0.2, 0.22, 0.92 * sa)
		c.draw_rect(Rect2(-98, -32, 196, 64), red, false, 5.0)
		c.draw_rect(Rect2(-90, -24, 180, 48), Color(red, 0.5 * sa), false, 2.0)
		var f := HD.head_font()
		var w := f.get_string_size("RETURNED", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		c.draw_string(f, Vector2(-w * 0.5, 12), "RETURNED", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, red)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------------------------------------------------------------- boss callouts
const CALL_LIFE := 1.25

## JUMP! / GRIND! and friends: big HUD words on touch screens (ux39), the 3D float text elsewhere / when off.
static func callout(combat: Node, pos: Vector3, text: String, col: Color, size: int) -> void:
	if inst == null or not Device.touch():
		if combat and combat.has_method("float_text"): combat.float_text(pos, text, col, size)
		return
	inst._add_call(pos, text, col, size)

func _add_call(pos: Vector3, text: String, col: Color, size: int) -> void:
	if call_layer == null or not is_instance_valid(call_layer):
		var hud = Game.hud
		if hud == null or not ("root" in hud): return
		call_layer = Control.new(); call_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		call_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		call_layer.draw.connect(_draw_calls)
		hud.root.add_child(call_layer)
	for c in calls: if c.text == text: calls.erase(c); break
	calls.append({ text = text, col = col, pos = pos, t = 0.0, size = int(size * 1.7) })

## where a call sits: the 3D point on screen, kept inside the middle (clear of the stick and the buttons)
func call_spot(pos: Vector3, vs: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var p := vs * Vector2(0.5, 0.36)
	if cam and not cam.is_position_behind(pos):
		p = cam.unproject_position(pos) * (vs / Vector2(get_viewport().get_visible_rect().size))
	return Vector2(clampf(p.x, vs.x * 0.33, vs.x * 0.65), clampf(p.y, vs.y * 0.2, vs.y * 0.55))

func _draw_calls() -> void:
	var vs := call_layer.size
	var f := HD.head_font()
	var used: Array = []
	for i in calls.size():
		var c: Dictionary = calls[i]
		var k: float = c.t
		var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - k / 0.14)
		var a := clampf((CALL_LIFE - k) / 0.35, 0.0, 1.0)
		var p := call_spot(c.pos, vs)
		for q in used:   # two at once (JIB STUCK! + GRIND!): never on top of each other
			if absf(q.x - p.x) < 360.0 and absf(q.y - p.y) < c.size * 1.05: p.y = q.y + c.size * 1.1
		used.append(p)
		p.y -= k * 30.0
		call_layer.draw_set_transform(p, -0.06, Vector2(pop, pop))
		var w := f.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.size).x
		call_layer.draw_string_outline(f, Vector2(-w * 0.5, c.size * 0.35), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.size, 16, Color(HD.INK, a))
		call_layer.draw_string(f, Vector2(-w * 0.5, c.size * 0.35), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.size, Color(c.col, a))
		call_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------------------------------------------------------------- demo (screenshots)
func _demo(what: String) -> void:
	var menus := get_parent().get_node_or_null("Menus")
	match what:
		"hud":
			if Game.hud:
				Game.hud.toast("SEE THAT GLINT?", "A rivet's coming! Dash (DASH) or hop aside.", Color(1.0, 0.62, 0.25), 30.0, "star")
				Game.hud._subtitle("", "dodger", "Something pink in there. And shiny bits! We'll come back with the right gizmo.")
				Game.hud.sub_t = 30.0
			var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
			callout(Game.combat, p + Vector3(0, 2.3, 0), "JUMP!", Color(1, 0.85, 0.3), 56)
			callout(Game.combat, p + Vector3(4, 1.8, 3), "GRIND!", Color(1, 0.75, 0.25), 50)
			calls.map(func(c): c.t = 0.3)
			set_process(false); call_layer.queue_redraw()   # freeze them for the still
		"gripe":
			gripe_done("return_to_sender")
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.2): return
			set_process(false)
		"progress", "progress_some":
			if what == "progress_some":   # in memory only (never saved): some washers and finds, the Gripe done
				var n := 0
				for sp in Game.level.pickup_spots:
					if sp.kind == "washer" and n < 7: Game.data.collected["%s:washer:%s" % [Game.data.level, sp.id]] = true; n += 1
				for k in ["junk:lucky_clank", "junk:tram_roof", "plaza:busker", "docks:scale"]: Game.data.collected[k] = true
				Game.data.collected["%s:gripe:return_to_sender" % Game.data.level] = true
			if menus: menus.open_pause(); menus._open_progress()

# ---------------------------------------------------------------- --progress-test
func _check(name_: String, ok: bool, info := "") -> void:
	print("[progress-test] %s %s%s" % ["PASS" if ok else "FAIL", name_, ("  (" + info + ")") if info != "" else ""])
	if not ok: _fails += 1

func _row(rs: Array, kind: String, of := "") -> Dictionary:
	for r in rs:
		if r.kind != kind: continue
		if of == "" or (of == "page" and r.icon == "page") or (of == "washer" and r.icon == "washer"): return r
	return {}

func _pad_a() -> InputEventJoypadButton:
	var a := InputEventJoypadButton.new(); a.button_index = JOY_BUTTON_A; a.pressed = true
	return a

func _test() -> void:
	var menus := get_parent().get_node_or_null("Menus")
	var col := get_parent().get_node_or_null("Collectibles")
	var saved: Dictionary = Game.data.duplicate(true)
	_check("level has a progress list", not level_def().is_empty(), str(Game.data.get("level")))
	var ctx: Dictionary = menus.progress_ctx() if menus and menus.has_method("progress_ctx") else {}
	var rs := rows(ctx)
	_check("five rows (washers, finds, gripe, page, nibs)", rs.size() == 5, str(rs.map(func(r): return r.title)))
	# against the level data
	var spots: Array = Game.level.pickup_spots
	var nw := 0; var np := 0; var page_lock := ""
	for s in spots:
		if s.kind == "washer": nw += 1
		if s.kind == "page": np += 1; page_lock = str(s.get("lock", ""))
	var w := _row(rs, "pickups", "washer")
	_check("washers = pickup spots", w.get("total", -1) == nw and nw == (18 if preload("res://scripts/systems/side_jobs.gd").enabled("gallery") else 17), "%s of %d spots" % [w.get("count", "?"), nw])
	var fd := _row(rs, "finds")
	var fall: Vector2i = menus._finds(-1) if menus else Vector2i.ZERO
	var keys := 0
	for a in menus.FIND_AREAS:
		keys += (a.keys as Array).size() + (a.get("more", []) as Array).size()
	_check("finds = FIND_AREAS", fd.get("total", -1) == fall.y and fall.y == keys and keys == 18, "%s, %d keys" % [fd.get("count", "?"), keys])
	var gr := _row(rs, "gripe")
	_check("gripe goal = collectibles", gr.get("total", -1) == Col.GRIPE_GOAL and Col.GRIPE_GOAL == 10 and str(gr.get("desc", "")) != "", "%s: %s" % [gr.get("count", "?"), gr.get("desc", "")])
	var pg := _row(rs, "pickups", "page")
	var shut := page_lock != "" and GL.on() and not GL.is_open(page_lock)
	_check("page: one, locked behind the vault", pg.get("total", -1) == np and np == 1 and (pg.get("state", "") == "locked") == shut and shut,
		"%s, lock %s" % [pg.get("state", "?"), page_lock])
	_check("page row says it's locked", pg.get("desc", "") == LOCKED_LINE)
	var nb := _row(rs, "nibs")
	var vault_nibs := 0
	for lk in GL.list(Game.level):
		for rw in lk.get("rewards", []): if rw.kind == "nibs" and not GL.is_open(lk.id): vault_nibs += int(rw.n)
	_check("nibs: in hand and waiting in the vault", nb.get("have", -1) == preload("res://scripts/level/prog288/prog288.gd").nibs_have() and nb.get("locked_n", -1) == vault_nibs and vault_nibs == 3,
		"%s in hand, %d waiting" % [nb.get("count", "?"), nb.get("locked_n", -1)])
	# rows move with the save
	var wid := ""
	for s in spots: if s.kind == "washer" and not Game.is_collected("washer", s.id): wid = s.id; break
	var before: int = w.get("have", 0)
	if wid != "": Game.data.collected["%s:washer:%s" % [Game.data.level, wid]] = true
	_check("a washer found counts", _row(rows(ctx), "pickups", "washer").get("have", -1) == before + (1 if wid != "" else 0))
	GL.set_open(page_lock, true)
	var pg2 := _row(rows(ctx), "pickups", "page")
	_check("vault open: the page is no longer locked", pg2.get("state", "") == "todo", pg2.get("desc", ""))
	GL.set_open(page_lock, false)
	# the gripe: 9 then one more -> done, one card
	Game.data.erase("gripes"); Game.data.collected.erase("%s:gripe:return_to_sender" % Game.data.level)
	var n0 := card_n
	if col and col.has_method("add_gripe"):
		for i in Col.GRIPE_GOAL - 1: col.add_gripe("return_to_sender")
		_check("gripe 9/10 counts, no card yet", _row(rows(ctx), "gripe").get("have", -1) == 9 and card_n == n0)
		col.add_gripe("return_to_sender")
		_check("gripe 10/10: done and the card shows once", _row(rows(ctx), "gripe").get("state", "") == "done" and card_n == n0 + 1)
		col.add_gripe("return_to_sender")
		_check("no second card", card_n == n0 + 1)
		# the card's text fits it
		var c: Control = cards.back() if not cards.is_empty() else null
		var ok := c != null
		if c:
			var d: Dictionary = c.get_meta("d")
			var f := HD.head_font(); var b := HD.body_font()
			ok = 98 + f.get_string_size("GRIPE SETTLED!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x < 660 - 260 + 20 \
				and 98 + f.get_string_size(d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x < 640 \
				and 28 + b.get_string_size(d.line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x < 640 - 28
		_check("gripe card text fits", ok)
	else:
		_check("collectibles has add_gripe", false)
	# the page in the pause menu, by keys / pad
	if menus:
		menus.open_pause()
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_check("pause has a PROGRESS button", menus.progress_btn != null and menus.progress_btn.is_visible_in_tree())
		menus.progress_btn.grab_focus(); menus.progress_btn.pressed.emit()
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_check("PROGRESS opens the page", menus.state == "progress" and menus.progress_root.visible)
		_check("the page lists every row", menus.progress_list.get_child_count() == rows(ctx).size())
		var all_fit := true
		var bad := []
		for rc in menus.progress_list.get_children():
			if not rc.get_meta("fits", false): all_fit = false; bad.append(rc.get_meta("title", "?"))
		_check("every row's text fits", all_fit, ", ".join(bad))
		# fits a phone: the card (scaled as on a touch screen) inside 844x390's virtual size
		var phone := Vector2(900.0 * 844.0 / 390.0, 900.0)
		var sc: float = menus.fit_scale(menus.PROGRESS_SIZE, phone)
		var sz: Vector2 = menus.PROGRESS_SIZE * sc
		_check("the page fits 844x390", sz.x <= phone.x and sz.y <= phone.y and sz.y * 390.0 / 900.0 >= 320.0,
			"x%.2f -> %dx%d of %dx%d (%.0f%% of the height)" % [sc, sz.x, sz.y, phone.x, phone.y, sz.y / phone.y * 100.0])
		var row_px := ROW_H * sc * 390.0 / 900.0
		var desc_px := DESC_MIN_FS * sc * 390.0 / 900.0
		_check("rows readable on a phone", row_px >= 44.0 and desc_px >= 10.0, "row %.0f pt, smallest text %.1f pt" % [row_px, desc_px])
		var ev := InputEventAction.new(); ev.action = "ui_down"; ev.pressed = true
		menus._input(ev)
		_check("down keeps the page open", menus.state == "progress")
		var cancel := InputEventJoypadButton.new(); cancel.button_index = JOY_BUTTON_B; cancel.pressed = true
		_check("pad A / B are ui_accept / ui_cancel", cancel.is_action_pressed("ui_cancel") and _pad_a().is_action_pressed("ui_accept"))
		menus._input(cancel)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_check("pad B goes back to the pause menu", menus.state == "pause" and menus.progress_btn.has_focus(), menus.state)
		menus.close_pause()
	# put the save back as it was
	Game.data.clear(); Game.data.merge(saved, true); Game.save()
	print("[progress-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
