extends RefCounted
## a11y497: the text size setting grows the whole HUD, not only the subtitles (`--no-a11y497` = subtitles only, as before).
## At LARGE no HUD text is under about 14 px in a 1280x720 window (17.5 px of the 1600x900 layout). At NORMAL every
## number below is the old one, so nothing moves. PC only: a small touch screen has its own scale (ui125, progress39).
##   S      hud93 lays the corner panels out at 0.975 instead of 0.78. What hangs off them (objective, area report, ping
##          meter, combo chain) follows, because it is all placed from that number.
##   mul()  panels with their own size on top of S. The boss bar keeps its size: only its small print grows, so it stays
##          clear of the bigger hull ring and wallet.
##   fs()   small print inside a panel, up to the smallest size that reads at that panel's scale.
##   card() the job, set-piece, clear and result cards, drawn straight on the screen.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y497")
const GROW := 1.25
const CARD := 1.1
const STAMP := 1.25
const PIP := 1.2
## hud93's own share per panel -> the share at LARGE (panels not listed keep theirs, so they grow by GROW)
const SHARE := { "boss": 1.1 / GROW, "toast_box": 1.32 / GROW, "prompt": 1.05 * 1.2 / GROW, "banner": 0.62 * 1.3 / GROW,
	"lvup": 0.82 * 1.4 / GROW, "results": 1.0 }

static func big() -> bool:
	return ON and Game.hud != null and Game.hud.sub_large and not preload("res://scripts/device.gd").touch()

static func scale(s: float) -> float: return s * GROW if big() else s
## `share` at NORMAL. The subtitles already have a LARGE of their own, so they never grow twice.
static func mul(panel: String, share: float) -> float:
	if not big(): return share
	return share / GROW if panel == "subs" else float(SHARE.get(panel, share))

## how wide a LARGE subtitle may run (760 before: the longest one-liners would touch the bigger weapon card)
static func sub_wrap() -> float: return v(760.0, 730.0)
## how far down the screen a job / set-piece result lands: under an open objective card at LARGE
static func result_y(normal: float) -> float: return v(normal, 0.33)

## a value at NORMAL, another at LARGE
static func v(normal: float, large: float) -> float: return large if big() else normal
static func fs(normal: int, least := 18) -> int: return maxi(normal, least) if big() else normal
static func card() -> float: return CARD if big() else 1.0
## a card that grows about the middle of its top edge
static func card_xf(ci: CanvasItem, top: Vector2) -> void:
	if big(): ci.draw_set_transform(top * (1.0 - CARD), 0.0, Vector2(CARD, CARD))
static func card_rect(cx: float, y: float, w: float, h: float) -> Rect2: return Rect2(cx - w * 0.5 * card(), y, w * card(), h * card())
