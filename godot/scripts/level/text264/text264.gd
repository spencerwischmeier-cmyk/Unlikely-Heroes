extends Node
## text264: the one fit fix from the player-text pass (`--no-text264` = off).
## Cutscene subtitles sit in a fixed box on the letterbox bar (cutscenes.gd: 84 px tall, 108 px at SUBTITLE SIZE
## LARGE, menus.gd). A line that wraps to three lines at LARGE (36 px, about 135 px of text; Grudd's file reading
## after the boss, "Skyharbor. Junkyard. One chair... eaten...") stood past the box and the label cut its top and
## bottom lines. Now, while a cutscene line is longer than its box, the box grows upward to fit it (a11y217 backs
## any text that rises above the bar); it goes back to the size the setting gives once the line fits again.
## Dodger's shot-rating line under the score (dodger.gd pop_sub, "MULTI KILL  ·  AIR SHOT  ·  LONG SHOT  45 m") is
## centred 110 px in from the right edge, so anything over 220 px ran off the screen (up to 78 px). Now a long
## line slides left just enough to stay 20 px inside the edge; short ones sit where they always did.

## Toast titles (hud.gd toast cards, 422 px wide, title from x 66 at 22 px) longer than the card ran past its
## right edge, the longest off the screen ("TURBINE 1 SPINNING UP - KEEP BOTS OFF THE BREAKER", 529 px; 10 titles
## in a story run). hud.gd now asks toast_fs() for a size that fits (22 down to 17 px), and a title that still
## won't fit at 17 px moves the part after " - " to the card's second line (toast_parts()).
static var off := OS.get_cmdline_user_args().has("--no-text264")
const TOAST_FS := 22
const TOAST_MIN_FS := 17

static func toast_fs(f: Font, title: String, avail: float) -> int:
	if off: return TOAST_FS
	var fs := TOAST_FS
	while fs > TOAST_MIN_FS and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail: fs -= 1
	return fs

static func toast_parts(f: Font, title: String, sub: String, avail: float) -> Array:
	if off or f == null or f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_MIN_FS).x <= avail: return [title, sub]
	var i := title.find(" - ")
	if i < 0: return preload("res://scripts/level/a11y496/a11y496.gd").split(title, sub)   # a11y496
	var rest := title.substr(i + 3).strip_edges().to_lower()
	rest = rest.left(1).to_upper() + rest.substr(1)
	return [title.left(i).strip_edges(), rest + ("" if sub == "" else ". " + sub)]

var cs: Node
var dg: Node
var _dg_look := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 40       # before a11y217_subs (50), which reads the box to place its backing

func _process(dt: float) -> void:
	_pop(dt)
	_cutscene_box()

func _pop(dt: float) -> void:
	if dg == null:
		_dg_look -= dt
		if _dg_look > 0.0 or Game.main == null: return
		_dg_look = 2.0
		for n in Game.main.get_children():
			if "pop_sub" in n and n.pop_sub != null: dg = n; break
		if dg == null: return
	var l: Label = dg.pop_sub
	if not is_instance_valid(l) or l.text == "": return
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	var c := minf(-110.0, -20.0 - w * 0.5)        # dodger.gd anchors it at the right edge, centre -110 px, 440 wide
	if absf(l.offset_left - (c - 220.0)) > 0.5:
		l.offset_left = c - 220.0; l.offset_right = c + 220.0

func _cutscene_box() -> void:
	if cs == null:
		cs = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if cs == null or not ("sub_rt" in cs) or cs.sub_rt == null: cs = null; return
	var sub: Control = cs.sub
	var rt: RichTextLabel = cs.sub_rt
	if rt.text == "": return
	var fs := rt.get_theme_font_size("normal_font_size")
	var base := -116.0 if fs > 27 else -92.0          # what menus.gd sets for the chosen size
	var need := -(rt.get_content_height() + 8.0 + 6.0)  # the box runs to offset_bottom -8; a little air above
	var want := minf(base, need)
	if absf(sub.offset_top - want) > 0.5: sub.offset_top = want
