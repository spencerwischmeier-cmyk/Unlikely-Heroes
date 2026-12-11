extends Node
## prog288 (2026-12-11): the level progress page and the other counters tell the truth. Found with the checkpoint
## probe (prog288_probe.gd, `--prog288-probe`); `--no-prog288` puts every fix back as it was.
##  - CHROME NIBS on the progress page read Game.data.chrome_nibs (the bank vault's payout, sealed in level 1), so it
##    said 0 while the HUD showed the nibs from the Gripe, side-job golds and secret stashes (Game.data.nibs, what
##    the Tune-Up Bench spends). The page now counts what you hold (nibs_have()); a save that still carries
##    chrome_nibs gets them folded into nibs on load (save207.mend), so they can be spent too.
##  - The pause card's nib tile read "5/-1" with the label "NIB": a count with no total now reads "5", "CHROME NIBS".
##    With the nib tile the card has four tiles and the numbers / labels ran past their tile (up to 52 px): the
##    text now shrinks to fit and long labels shorten (draw_tile_text()).
##  - After Continue the HUD's washer / page / nib strip (and the pause tiles built from it) still showed the blank
##    game's counts (0/17) until the next pickup: it is refreshed once the save is read (after_continue()).
##  - The one-time finds and the bot file's "met" ticks were only written into the save by the next unrelated save
##    (a checkpoint, a pickup), so closing the game a minute after a find lost the tick. A new find or bot now
##    saves at once (this node; at most once every 2 s).
##  - The CHROME NIBS row's line ran to two lines and was cut on the page: shorter wording (progress39 LEVELS).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-prog288")

static func nibs_have() -> int:
	if not ON: return int(Game.data.get("chrome_nibs", 0))
	return int(Game.data.get("nibs", 0)) + int(Game.data.get("chrome_nibs", 0))

## save207.mend: an older save's vault nibs join the ones the bench spends
static func mend(d: Dictionary) -> void:
	if not ON or not d.has("chrome_nibs"): return
	var c = d.get("chrome_nibs")
	var n := int(c) if (c is int or c is float) else 0
	var have = d.get("nibs", 0)
	d["nibs"] = maxi(0, (int(have) if (have is int or have is float) else 0) + maxi(0, n))
	d.erase("chrome_nibs")

## menus._start(true) (via save207.started): the HUD strip counts the loaded save, not the blank game
static func after_continue() -> void:
	if not ON: return
	if Game.hud and Game.hud.has_method("_refresh_collect"): Game.hud._refresh_collect()

## one pause-card tile from a hud.collect_counts entry: [icon, colour, big text, label]
static func tile(k: Array) -> Array:
	var lbl := "LUCKY WASHERS" if k[0] == "washer" else ("PAGES" if k[0] == "page" else str(k[0]).to_upper())
	if not ON: return [k[0], k[1], "%d/%d" % [k[2], k[3]], lbl]
	if k[0] == "nib": lbl = "CHROME NIBS"
	return [k[0], k[1], str(k[2]) if int(k[3]) < 0 else "%d/%d" % [k[2], k[3]], lbl]

const SHORT := { "LUCKY WASHERS": "WASHERS", "CHROME NIBS": "NIBS", "SPROCKETS": "SPROCKETS" }

## the tile's number size, label and label size, shrunk / shortened to stay inside a tile `w` wide
static func tile_fit(font: Font, body: Font, w: float, tl: Array) -> Array:
	var room := w - 72.0 - 8.0
	var fs := 30
	var ls := 13
	var lbl: String = tl[3]
	if ON:
		while fs > 18 and font.get_string_size(tl[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room: fs -= 1
		if body.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x > room: lbl = SHORT.get(lbl, lbl)
		while ls > 10 and body.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x > room: ls -= 1
	return [fs, lbl, ls]

static func draw_tile_text(ci: CanvasItem, font: Font, body: Font, r: Rect2, tl: Array) -> void:
	const HD := preload("res://scripts/ui/hud_draw.gd")
	var f := tile_fit(font, body, r.size.x, tl)
	HD.text(ci, font, Vector2(r.position.x + 72, r.position.y + 44), tl[2], f[0], Color.WHITE, 0, 6)
	HD.text(ci, body, Vector2(r.position.x + 72, r.position.y + 66), f[1], f[2], Color(0.8, 0.88, 1.0), 0, 4)

# ---------------------------------------------------------------- finds / bot file saved when they happen
var _keys: Dictionary = {}
var _last := -1
var _due := -1.0
var _t := 0.0
var _acc := 0.0
var _last_save := -10.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var M = load("res://scripts/systems/menus.gd")
	for a in M.FIND_AREAS:
		for k in a.keys: _keys[k] = true
		for k in a.get("more", []): _keys[k] = true

func _count() -> int:
	var col = Game.data.get("collected")
	if not (col is Dictionary): return 0
	var n := 0
	for k in col:
		if _keys.has(k) or str(k).begins_with("seen:"): n += 1
	return n

func _process(dt: float) -> void:
	_t += dt; _acc += dt
	if _acc < 0.5: return
	_acc = 0.0
	var n := _count()
	if _last < 0 or n < _last: _last = n; return      # (a fresh / reset game: the new baseline)
	if n > _last:
		_last = n
		if _due < 0.0: _due = maxf(_t, _last_save + 2.0)
	if _due >= 0.0 and _t >= _due:
		_due = -1.0; _last_save = _t
		Game.save()
