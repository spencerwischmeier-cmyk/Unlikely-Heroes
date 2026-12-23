extends CanvasLayer
## a799: subtitles while Gizmart's shop is open (`--no-a799` = off). The shop pauses the game, but voices go on: his greeting, the
## end of what Dodger or a townsperson was saying. The HUD stands still in the pause, so those lines had no subtitle, showed up
## after the shop was shut, when the voice was long over, or stood half hidden behind the shop.
## Now they are written in the free strip under the shop. Leaving puts what is left of the line back in the HUD's own box.
## Check: `--a799-test`.
## f1062 (`--no-f1062` = off): the level-up card stops the game for about 3 s in the same way, mostly right after a kill, when Dodger has
## something to say. Lines under it are written below its headline now (UNDER_TITLE), and end with the voice. Check: `--f1062-test`.
const S322 := preload("res://scripts/level/subs322/subs322.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const FOOT := 7.0          # px from the bottom of the screen
const BENCH := 832.0       # over the Tune-Up Bench: above its row of buttons (in its own 900 px layout)
const WIDE := 1320.0       # the widest a line may run
var shop: Node             # Gizmart, or null: the level-up card (`card`)
var card: Node             # levelup_show.gd
const UNDER_TITLE := 18.0  # px under the card's "WEAPON UPGRADE", which stands at CARD_TITLE of the screen's height
const CARD_TITLE := 0.16
var line := Control.new()
var held := false          # the shop is open and the HUD's box is put away
var drawn := ""            # what was drawn last (for the check)
var _key := ""

static func attach(to: Node) -> void:
	if OS.get_cmdline_user_args().has("--no-a799") or not S322.on or preload("res://scripts/device.gd").touch(): return
	var n: CanvasLayer = new(); n.name = "A799"; n.shop = to; to.add_child(n)

static func attach_card(to: Node) -> void:
	if OS.get_cmdline_user_args().has("--no-f1062") or not S322.on or preload("res://scripts/device.gd").touch(): return
	var n: CanvasLayer = new(); n.name = "F1062"; n.card = to; to.add_child(n)

func _open_now() -> bool:
	return get_tree().paused and (int(shop.open_i) >= 0 if card == null else is_instance_valid(card.cut))

func _bench() -> bool: return card == null and shop.bench.visible

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 42 if card == null else 91             # over the shop (40), over the card (90)
	line.set_anchors_preset(Control.PRESET_FULL_RECT); line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(_draw_line); add_child(line)
	if card == null and OS.get_cmdline_user_args().has("--a799-test"): add_child(load("res://scripts/level/a799/a799_test.gd").new())
	if card != null and OS.get_cmdline_user_args().has("--f1062-test"): add_child(load("res://scripts/level/f1062/f1062_test.gd").new())

## seconds the HUD's line still has: its voice, or the time it takes to read
static func left() -> float:
	if S322.shown_text == "": return 0.0
	return maxf(S322.shown_voice_end + S322.TAIL, S322.shown_at + S322.shown_need) - S322.now()

func _process(_dt: float) -> void:
	var h = Game.hud
	if h == null: return
	var open := _open_now()
	if not open:
		if held: _give_back(h)
		return
	if not held: held = true; h.subs.visible = false
	if left() <= 0.0:
		S322.cleared()
		var p := S322.next_pending()
		if not p.is_empty(): h._subtitle(p.id, p.sp, p.text)
	var key := "" if S322.shown_text == "" or not h.subtitles else "%s|%s|%s|%s" % [h.sub_who, S322.shown_text, h.sub_large, _bench()]
	if key != _key: _key = key; line.queue_redraw()

func _give_back(h) -> void:
	held = false; _key = ""; drawn = ""; line.queue_redraw()
	h.subs.visible = true
	h.sub_t = maxf(0.0, left()); h.sub_a = 1.0 if h.sub_t > 0.0 and h.subtitles else 0.0

## one box: the name in its colour, the words beside it
func _draw_line() -> void:
	drawn = ""
	if _key == "": return
	var h = Game.hud; var f: Font = h.body; var hf: Font = h.head
	var text := S322.shown_text; var who: String = h.sub_who
	var room := minf(WIDE, line.size.x - 40.0)
	var fs := 30 if h.sub_large else 22
	var nw := 0.0
	for k in 2:
		nw = hf.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 5).x + 18.0 if who != "" else 0.0
		if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room - nw - 44.0: break
		if h.sub_large: fs = 25                      # two lines: this size still fits under the shop
	var wrap := S322.balanced_width(f, text, room - nw - 44.0, fs)
	var sz := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wrap, fs)
	var foot: float = float(shop.bench._off.y) + BENCH * float(shop.bench._sc) if _bench() else line.size.y - FOOT
	if card != null: foot = line.size.y * CARD_TITLE + UNDER_TITLE + sz.y + 12.0
	var r := Rect2((line.size.x - sz.x - nw - 44.0) * 0.5, foot - sz.y - 12.0, sz.x + nw + 44.0, sz.y + 12.0)
	line.draw_colored_polygon(HD.rrect(r.grow(2), 14), Color(HD.INK, 0.95))
	line.draw_colored_polygon(HD.rrect(r, 12), Color(0.03, 0.05, 0.11, 0.97))
	var y := r.position.y + 6.0 + f.get_ascent(fs)
	if who != "": HD.text(line, hf, Vector2(r.position.x + 22, y - 1), who, fs - 5, (h.sub_col as Color).lightened(0.35), 0, 4)
	line.draw_multiline_string(f, Vector2(r.position.x + 22 + nw, y), text, HORIZONTAL_ALIGNMENT_LEFT, wrap, fs, -1, Color.WHITE)
	drawn = text
	set_meta(&"box", r)
